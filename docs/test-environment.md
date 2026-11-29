# Test environment

How the Unflaky team runs Forge Desk for testing. Keep this up to date: the
next member reuses it and restarts it if it is down.

**Last verified: 2026-11-28 by qa-manager, on `main` at `e8d5f4f` (v4.2.1).**

## Quick facts

- Host: Windows (win32), Docker Desktop running (engine 29.0.1), Node.js 22.
- **Git Bash on Windows rewrites `/...` arguments in `docker` commands. Always
  prefix docker commands with `MSYS_NO_PATHCONV=1`.**
- Host port `8080` is occupied by an unrelated process (PID 5052). **Do not
  stop it** — the demo app runs on port **8081**.

## 1. The demo app (running)

```sh
MSYS_NO_PATHCONV=1 docker run -d --name forge-desk-demo -p 8081:8080 \
  -e FD_CONFIG=/app/config.demo.yaml forge-desk:local
```

- Image `forge-desk:local` is built from current `main` (`docker build -t
forge-desk:local .`); rebuild it after pulling new commits.
- URL: <http://localhost:8081> — verified: `/healthz` → `{"status":"ok"}`,
  `/api/views` → demo view, `/` → 200 HTML, `/api/views/demo/snapshot` → plan
  with content hash, `/api/views/demo/export.md` → Markdown export.
- Demo data: view `demo` ("Acme demo roadmap"), repos `acme/api` + `acme/web`,
  23 open issues, 34 dependencies, 7 waves — including an intentional cycle
  (`acme/api#11 → #12 → #13`) and a dangling reference (`acme/api#10 → #99`).
- Restart: `docker rm -f forge-desk-demo` then the run command above.
- The container maps host 8081 → container 8080; inside the container the app
  listens on 8080 (default).

## 2. The Vitest suite — run it in a Linux container, not on Windows

The suite has POSIX-permission tests (chmod, uid, symlink, flock) that
**cannot pass on Windows** (measured on this host: 2593 passed / 333 failed /
14 skipped — every failure is a POSIX-semantics test; CI runs on
ubuntu-latest). Run the suite in a Linux container:

```sh
# one-time setup
docker rm -f fd-test 2>/dev/null
docker create --init --name fd-test node:22-alpine sleep infinity
docker start fd-test
tar -czf "$TEMP/fd-src.tgz" --exclude=node_modules --exclude=.git --exclude=dist .
docker cp "$TEMP/fd-src.tgz" fd-test:/tmp/src.tgz

# every run
docker exec fd-test sh -c "apk add --no-cache git openssh-client util-linux >/dev/null 2>&1 \
  && mkdir -p /workspace && cd /workspace && tar xzf /tmp/src.tgz \
  && npm ci --no-audit --no-fund && npm test"
```

Two container requirements discovered the hard way (both match the project's
own Dockerfile and CI):

1. **`util-linux` must be installed.** Alpine's BusyBox `flock` does not
   support `--no-fork` / `--conflict-exit-code`, so every preference-lock test
   fails with `unreadable` storage.
2. **`--init` (or any zombie-reaping PID 1) is required.** Without it, the
   release-checkout test that kills a hanging `ssh` sees the killed process as
   an unreaped zombie and fails.

Baseline with a correct container (2026-11-28): **2938–2939 of 2940 passing;
0–2 load flakes per full run, each passing in isolation** (`preparation.test.ts`
retry test and one `preferenceRoutes.test.ts` logging test were the flakes).

### One-command suite run (automation-qa, 2026-11-28)

`bash scripts/qa-container-test.sh [--runs N] [--workers N] [--log-dir DIR]`
wraps the recipe above: it reuses or creates `fd-test`, installs
git/openssh-client/util-linux, streams the working tree into the container (no
Git Bash path rewriting), runs `npm ci` + `npm test`, and writes one log per
run (default `%TEMP%/forge-desk-qa`). Verified on `feature/full-test-cycle` at
`cfcf31d`.

**Worker cap matters on this host.** With Vitest's default worker count (one
per CPU, 11 here) three full runs produced 26, 31 and 12 timeout failures
(52 distinct tests, 9 files each time; every test that failed more than once
passed when re-run alone). With `--maxWorkers=2` the same tree passes
**2940/2940 in 87–125 s**, twice measured. The script therefore defaults to
`--workers 2`; use `--workers auto` only to reproduce the old behaviour.

After automation-qa's T-3 commit the suite is 2944 tests: 2940 pass and four
regression tests fail **by design** against open issues #2, #3, #6 and #8. R-1
should expect exactly those four failures and no others.

### Browser regressions in the container

The `scripts/check-*.mjs` browser jobs need Chromium plus a built `dist/`:

```sh
docker exec fd-test sh -c 'apk add --no-cache chromium'
docker exec fd-test sh -c 'cd /workspace && npm run build'
MSYS_NO_PATHCONV=1 docker exec -e CHROME_BIN=/usr/bin/chromium-browser \
  -e BROWSER_EVIDENCE_DIR=/tmp/evidence fd-test \
  sh -c 'cd /workspace && node scripts/check-navigation-browser.mjs'
```

`MSYS_NO_PATHCONV=1` is required, otherwise Git Bash rewrites the
`CHROME_BIN=/usr/bin/...` value to a Windows path. All four checks passed on
2026-11-28 (scope heading 18/18, navigation, preferences, refresh).

## 3. Host-side commands (Windows, `npm ci` done)

- `npm run typecheck` — verified, exit 0.
- `npm run build` — for building `dist/` locally when needed.
- `npm test` — **do not trust on Windows**: see §2 (POSIX failures are
  environmental, not defects).
- `npm run format:check` — **do not trust on Windows either**: this machine
  has `core.autocrlf=true`, so files check out with CRLF and Prettier's
  default `endOfLine: "lf"` flags every file (234 files). Run format check
  inside the Linux container (§2), where the checkout is LF (verified
  equivalent to CI there).
- Restore host `node_modules` after any bind-mounted container run:
  `npm ci` (a container `npm ci` through a Windows bind mount installs Linux
  binaries that break host runs).

## 4. Supplementary fixture instance on :8091 (added by functional-qa)

The demo fixture in `test/fixtures/demo.json` has no external issue, no issue
without `updatedAt` and none of the `agent:*` / `spec:*` / `wayfinder:*`
labels, so three plan checks (F-01 external node, F-05 unknown update time,
F-08 status labels) cannot run on :8081. functional-qa runs a **second
instance of the same image** with a local, untracked fixture instead:

```sh
# fixture + config live outside the repo (test data only, never committed)
#   C:/Users/herbe/AppData/Local/Temp/opencode/fqa4/supp/fixture.json
#   C:/Users/herbe/AppData/Local/Temp/opencode/fqa4/supp/config.yaml
MSYS_NO_PATHCONV=1 docker run -d --name fd-fqa-supp -p 8091:8080 \
  -v "C:/Users/herbe/AppData/Local/Temp/opencode/fqa4/supp:/cfg:ro" \
  -e FD_CONFIG=/cfg/config.yaml forge-desk:local
```

- URL <http://localhost:8091>, view `#/view/supp/graph` (13 issues, repo
  `acme/app`, one external prerequisite from `acme/other#1`).
- The fixture provider caches the file per process: after editing the fixture
  run `docker restart fd-fqa-supp`, a page refresh is not enough.
- Restart/stop only if you started it; remove with
  `docker rm -f fd-fqa-supp`. It is functional-qa's instance, not the demo.

## Notes

- No database, no data volume for planning: snapshots are in-memory and
  refetched after a restart.
- `.env` files, compose overrides and port changes stay local and untracked.
- Real GitHub/Gitea tokens are **not available** in this cycle; planning is
  tested against the bundled fixture. Record any deviation from the commands
  above here before handing off.
