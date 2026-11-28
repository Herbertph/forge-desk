# Test plan — Forge Desk 4.2.1 full test cycle

Owner: qa-manager (Unflaky). Workflow after planning: functional-qa → api-qa →
mobile-qa → automation-qa → regression-qa → qa-manager (report).

## Objective

Exercise the whole application that can be run today — web UI, REST API,
exports, CLI, determinism and problem detection — against the bundled demo
fixture, and confirm the Vitest suite baseline in a Linux container. Real
defects become GitHub issues; nothing is fixed by the QA team.

## Environment

See `docs/test-environment.md` (authoritative, verified 2026-11-28):

- Demo app: **http://localhost:8081** (container `forge-desk-demo`, image
  `forge-desk:local` built from current `main`, config `config.demo.yaml`).
- Vitest suite: run inside container `fd-test` (`node:22-alpine` + `git` +
  `openssh-client` + `util-linux`, `--init`). **Never trust `npm test` on the
  Windows host** — 333 POSIX-semantics failures are environmental.
- Baseline measured by qa-manager: `npm run typecheck` exit 0 on host; suite
  in container 2938–2939/2940 passing with 0–2 load flakes that pass in
  isolation.

## Scope

In scope: everything runnable against the fixture demo (planning, UI, API,
exports, CLI, webhooks with a local secret, login + preferences with a local
storage dir, determinism, problem detection), plus suite baseline, flake
quantification and retests of filed issues.

Out of scope (with reasons):

- **Real GitHub / GHES / Gitea / Forgejo integration** — needs forge
  credentials only Herbert can provide; if he supplies a read-only token
  mid-cycle, api-qa may add a small live read-only pass.
- **Release publication against a real Gitea 1.26.1** (R23) — needs a real
  instance, dedicated credentials and SSH trust; HTTP level is already covered
  by mocked unit tests.
- **Native mobile app** — none exists; mobile-qa covers responsive web UI and
  records mobile-native as out of scope.
- **Image publishing / CI infrastructure** — the Release workflow is the
  client's; we test the app, not their pipelines.

## Risk areas (highest first)

1. Determinism promise (R1) — the product's core claim.
2. Filter/status-label/URL-state logic (R9–R12) — dense rules, easy to drift.
3. Scope/catalog/sweep pipeline (R15–R16) — newer "project-first" flow.
4. Auth, CSRF, request protection, credential leakage (R18–R20, R24).
5. Preference storage safety (R21) — Linux-only by design.
6. Export fidelity (R6) — user-visible contract.

## Case catalog

IDs are stable; use them in results, progress files and issues. A case may
produce multiple checks; it passes only if all pass.

### Functional QA — F (demo app at :8081)

- F-01 Graph tab renders the demo: wave columns, red unschedulable column,
  critical path highlight, external dashed nodes, pinned wave headers.
- F-02 Issue selection highlights prerequisites/dependents and the details
  panel shows wave, position, waits-on counts, priority, milestone, labels.
- F-03 Execution order tab: rows grouped by wave, linear order numbers,
  critical-path markers, blocked-by column.
- F-04 Problems tab: cycle `acme/api#11 → #12 → #13` drawn as a loop, waiting
  issues listed, dangling `#99` warning, badge count matches content.
- F-05 Sort menu: all five modes reorder rows inside waves without changing
  wave membership/numbers; no-update-time issue sorts last.
- F-06 Filter: text, `#12`, `owner/repo#12`, `status:*`, `priority:P0`,
  `label:*`, `@bob`, `milestone:`, `repo:`, `parent:#71`, `is:critical`,
  `no:*`; same-field alternatives; `-` exclusion; hidden-dependency dashed
  links; waves without matches disappear; filter menu parity.
- F-07 URL state: deep links restore view/tab/query/sort; bare visit opens
  the first view; hash edits apply.
- F-08 Status labels: `agent:claimed`, `agent:blocked`, `spec:decomposed`,
  `wayfinder:map` precedence and exclusion rules; label removal + refresh
  restores Ready (fixture permitting).
- F-09 Keyboard: `/`, `Esc`, `F`, tab navigation; theme menu light/dark/system.
- F-10 Refresh button forces a refetch; fetched-at and hash update visibly.
- F-11 Export menu from the UI downloads all four formats with sensible names.
- F-12 Pan/zoom: drag, Ctrl/Cmd+scroll, pinch, `F` fit; LOD compact cards
  when zoomed out.

### API QA — A (base http://localhost:8081)

- A-01 `/healthz` no-auth 200 `{"status":"ok"}`; `/api/settings` shape.
- A-02 `/api/views` and `/api/views/demo/snapshot` schema vs `docs/API.md`.
- A-03 ETag: `ETag` == `contentHash`; `If-None-Match` → `304`; refresh POST
  busts cache; all `/api/` responses `Cache-Control: no-store`.
- A-04 Exports json/md/mmd/dot: Content-Disposition, wave numbering (1-based
  md/dot, 0-based json), valid Mermaid/DOT syntax for the demo.
- A-05 `/api/projects` catalog: union, order, distinct sorted repos, policy
  shape; project + source snapshot `freshness` shape; `viewId` conventions.
- A-06 Refresh POSTs: protected admission (no unbounded queue), cache-first
  GETs ignore `refresh=1`, scope exports honour `?refresh=1`.
- A-07 Sweeps: `POST /api/refresh` start/join; `GET /api/refresh` reports
  without starting; pacing respected.
- A-08 Webhooks: 404 without secret… (needs a second app instance with
  `FD_WEBHOOK_SECRET` — start one on port 8082); signature verification
  (valid, invalid, missing), JSON-only, 1 MiB limit, `202` invalidated views,
  cache invalidation observable in a subsequent snapshot.
- A-09 Auth: instance with `FD_BASIC_AUTH=user:pass` (port 8082): login page,
  form login 303 + cookie, `/api/session` CSRF, logout 303, protected routes
  401 before login; wrong-origin POST rejected; CSRF from another session
  rejected.
- A-10 Preferences: full CRUD against the 8082 instance (favorites add/remove
  incl. outside-catalog remembered project, revision increments, cap 200,
  unavailable before login, `DELETE` body rules, malformed input 4xx without
  leakage).
- A-11 Request protection: >1 MiB JSON, malformed JSON, odd content types,
  invalid encoded paths — safe 4xx, no stack traces, credentials never
  logged (check response bodies and server logs).
- A-12 Error containment: unknown view 404, unknown export format 4xx,
  webhook to unknown repo handled; server stays healthy.
- A-13 Determinism at the API: two servers (8081 + fresh 8082 fixture) return
  identical `contentHash` for the same fixture; restart of 8081 keeps the
  hash.
- A-14 CLI: `views --json`, `plan -f md|json|mermaid|dot`, `check` exit 2 on
  demo with matching warnings; `check --json` shape; exit 1 on bad config.

### Mobile & UI QA — U (demo app at :8081)

- U-01 1024 px layout vs `docs/screenshots/graph-1024.png`.
- U-02 Narrow viewport (≤430 px): tabs, header and details panel remain
  usable; no horizontal data loss; graph remains navigable.
- U-03 Dark theme: graph, order, problems, details panel colors; system
  preference respected.
- U-04 Focus states and keyboard traps; `/`/`Esc`/`F` on a narrow viewport.
- U-05 Zoom/pinch and pan with touch emulation; Fit button restores.
- U-06 Filter + sort + deep-link combined state round-trip.
- U-07 Visual defects vs screenshots (spacing, truncation, icon integrity).
- U-08 Mobile-native app: **out of scope** (none exists) — record it.

### Automation QA — T (test code and fixtures only)

- T-1 Codify the Linux suite recipe from `docs/test-environment.md` into a
  small local script (e.g. `scripts/qa-container-test.sh`) so any member can
  run the suite in the container in one command. Test infra only; no product
  code changes.
- T-2 Quantify flakiness: 3 full suite runs in the container, list any test
  that fails more than once, with failure output (feeds regression-qa).
- T-3 Add regression test code (new `*.test.ts` cases, never product changes)
  for defects found by F/A/U cases, filed as issues first.
- T-4 Verify the repo's browser regression scripts (`scripts/check-*.mjs`)
  run locally per CI's `browser` job and record results.

### Regression QA — R

- R-1 Full suite re-run in a fresh container (recipe from
  `docs/test-environment.md`), numbers vs the 2938–2939 baseline.
- R-2 Retest every filed issue at its fix commit (retest limit applies; if
  the limit is reached, stop and report).
- R-3 Determinism soak: repeated snapshot fetches + one server restart, hash
  invariance (pairs with A-13).
- R-4 Flake list from T-2: re-run flagged tests 5× in isolation; classify
  stable-fail vs load-flake.
- R-5 `npm run format:check` and `typecheck` on the final tree.
- R-6 Re-verify the demo app container still healthy before the report.

## Definition of done

- Every F/A/U/T/R case executed once (retests included for issues), results
  recorded with real counts in each member's `docs/test-reports/raw/<member>-<slug>.json`
  and progress in `docs/test-reports/progress/<member>.json`.
- Real defects filed as GitHub issues (labels: `bug`, severity, case ID).
- Final report `docs/test-reports/<slug>.md` + `<slug>.results.json` delivered
  by qa-manager with a release recommendation.

## Rules for everyone

- Never change product code, tests or fixtures to make a case pass; a defect
  is an issue, not a patch.
- Never commit to `main`; work on this branch (`feature/full-test-cycle`).
- Keep containers/ports from `docs/test-environment.md`; never stop processes
  the team did not start; never use Unflaky's port 4646.
- No secrets in commits, issues or reports (there are none in this setup).
