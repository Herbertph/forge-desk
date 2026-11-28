# Forge Desk — team guide

Forge Desk is a self-hosted web app that reads the **open issues** of GitHub,
GitHub Enterprise Server or Gitea repositories, builds a **dependency graph**
from declared relations (native issue dependencies and `Depends on #12` lines in
issue bodies), and turns it into a **deterministic execution order**: waves of
parallel work, a critical path, and cycle / dangling-reference detection. It has
a web UI (Vite + vanilla TypeScript, SVG), a REST API (Fastify 5) and a CLI
(`commander`). Version 4.2.1, MIT licensed.

## Golden rules for this repository

- Planning is **read-only** against the tracker: only `GET` requests. Release
  publication (opt-in, Gitea only) writes only an explicitly approved tag and
  release.
- Output is **deterministic**: same issues ⇒ same plan JSON, same order, same
  layout, same content hash. No wall-clock time, randomness or locale in output.
  Every sort uses an explicit comparator with a total order.
- Tests never touch the network: providers take an injectable `fetch`.
- Tests sit next to the code as `*.test.ts` (Vitest).

## Commands

Requires Node.js ≥ 22 (see `package.json` `engines`). Windows and Linux both work.

```sh
npm ci                 # install exactly what package-lock.json pins
npm run typecheck      # tsc --noEmit for server and web tsconfigs
npm test               # vitest run (whole suite, no watch)
npm run format:check   # prettier --check .
npm run build          # server → dist/, web UI → dist/web/
npm run format         # prettier --write . (only when asked)
```

Run the app locally (demo fixture, no network, no token):

```sh
npm run build
FD_CONFIG=config.demo.yaml npm start     # http://localhost:8080
npm run dev                              # tsx watch variant, same config env var
```

The demo config uses the `fixture` provider with `test/fixtures/demo.json`
("Acme demo roadmap": 23 open issues, one cycle, one dangling reference — those
problems are intentional). Health check: `GET /healthz` → `{"status":"ok"}`.

Docker (alternative): `docker-compose.yml` (env-only mode, needs a token) or
`docker run --rm -p 8080:8080 -e FD_CONFIG=/app/config.demo.yaml
ghcr.io/brunoorsolon/forge-desk:3` for the demo. The image is `node:22-alpine`,
multi-stage.

## Configuration

Two modes, never mixed:

- **Env-only**: `FD_PROVIDER` (`github`|`gitea`), `FD_REPOS=owner/repo,...`,
  `GITHUB_TOKEN` / `GITEA_TOKEN`, optional `FD_PRIORITY_LABELS`,
  `FD_BASIC_AUTH=user:password`, `FD_REFRESH_MINUTES`, `FD_ORDERING_MODE`.
- **Config file**: `FD_CONFIG=<path>` (default lookup `./config.yaml`). Sources
  and views are declared in YAML; tokens are never in the file — `tokenEnv`
  names the environment variable that holds them. See `config.example.yaml`.

## Repository layout

```
src/
  cli/        # commander CLI: serve, views, plan, check, releases
  config/     # YAML + zod schema and loader
  core/       # types, keys, hash, parser (body relations), plan engine, layout
  export/     # JSON, Markdown, Mermaid, DOT exporters
  providers/  # github, gitea, fixture providers + shared http helpers
  server/     # Fastify app, routes (views, scope, sweep, preferences, webhooks,
              #   release), auth, request protection, shutdown
  service/    # PlanService, scope reads, refresh/sweep pacing, preference store
web/          # Vite + vanilla TypeScript SPA (SVG graph), its own tsconfig
test/fixtures/  # shared JSON fixtures (demo.json)
docs/         # user + contributor documentation
```

## HTTP API (summary)

All paths at the root. Key endpoints:

- `GET /healthz` — liveness, no auth.
- `GET /api/views`, `GET /api/views/:id/snapshot` (ETag / `If-None-Match` →
  `304`), `POST /api/views/:id/refresh`, `GET /api/views/:id/export.:format`
  (`json`|`md`|`mmd`|`dot`).
- Project catalog and scope reads: `GET /api/projects`,
  `GET /api/projects/:source/:owner/:repo/snapshot`,
  `GET /api/sources/:source/snapshot`, protected refresh POSTs, scope exports.
- `POST /api/refresh` (all-source sweep), `GET /api/refresh`.
- `GET /api/preferences` and favorite / remembered-project routes.
- `GET /api/settings`, webhook receivers (`/api/webhooks/github|gitea`, only
  with a secret), session/login routes (only with a login configured), and the
  opt-in `/api/releases/*` routes.

All `/api/` responses carry `Cache-Control: no-store`. Full reference:
`docs/API.md`.

## CLI

`node dist/cli/index.js` (bin `forge-desk`): `serve`, `views [--json]`,
`plan <viewId> [-f md|json|mermaid|mmd|dot]`, `check [viewId...] [--json]`,
`releases ...`. `check` exit codes: `0` ok, `1` config / token / fetch problem,
`2` cycles or dangling references found.

## Documentation map

| Document | Contents |
| --- | --- |
| `README.md` | Features, quickstart, compose setup, CLI, releasing |
| `docs/PREREQUISITES.md` | Dependency syntax, tokens, warnings, checklist |
| `docs/CONFIGURATION.md` | Every config option and env variable |
| `docs/DEPLOYMENT.md` | Docker, bare Node, systemd, reverse proxy, upgrading |
| `docs/RELEASES.md` | Opt-in release publication runtime (Gitea only) |
| `docs/DETERMINISM.md` | Determinism guarantees and ordering rules |
| `docs/API.md` | HTTP endpoints, headers, snapshot schema |
| `docs/ARCHITECTURE.md` | Implementation contract, data flow, known deviations |
| `docs/SWEEP_SCHEDULER.md` | Sweep / refresh pacing internals |

## QA team conventions (Unflaky)

- Test plans and specs live in `docs/test-*.md` on `feature/*` or `fix/*`
  branches (never commit to `main`).
- Test reports are delivered as `docs/test-reports/<slug>.md` plus
  `docs/test-reports/<slug>.results.json` (schema v1) in the same commit.
  Working data: `docs/test-reports/progress/` (live progress JSON) and
  `docs/test-reports/raw/` (per-member machine-readable results).
- How the app was started (commands, ports, URLs) is recorded in
  `docs/test-environment.md` so the next member can reuse or restart it.
- Real defects become GitHub issues on this repository; nothing is "fixed" by
  the QA team.

## CI

`.github/workflows/ci.yml` runs on every PR: typecheck, full Vitest suite,
Prettier check, plus a `browser` job that builds and runs headless browser
regressions from `scripts/check-*.mjs`. Releases build and push the
multi-arch image to `ghcr.io/brunoorsolon/forge-desk` (`.github/workflows/release.yml`).
