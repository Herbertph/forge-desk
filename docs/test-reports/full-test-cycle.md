# Forge Desk 4.2.1 — full test cycle report

- **Date:** 2026-11-28
- **Build tested:** `main` at `e8d5f4f` (v4.2.1), demo image `forge-desk:local`
- **Environment:** local Docker demo (`config.demo.yaml`, fixture "Acme demo roadmap"),
  Chromium 141 headless, Linux container `node:22-alpine` + `git` + `openssh-client` +
  `util-linux` for the Vitest suite. Setup and commands: `docs/test-environment.md`.
- **Team:** qa-manager (planning, environment, this report), functional-qa (F-01…F-12),
  api-qa (A-01…A-14), mobile-qa (U-01…U-08), automation-qa (T-1…T-4). Regression QA was
  waived this cycle by orchestration (first cycle: nothing earlier to compare; retests of
  the open issues move to the next cycle).

## Verdict

**GO.** All planned areas were exercised against the running app; every case that failed
uncovered a real but **minor** defect with an available workaround. No critical or major
defect, no security finding, no data-integrity or determinism problem. The core promise of
the product — deterministic planning — held everywhere it was probed.

| Result of executed cases (38) | Passed | Failed | Blocked | Out of scope |
| --- | --- | --- | --- | --- |
| Functional (F-01…F-12) — 12 | 11 | 1 | 0 | 0 |
| API (A-01…A-14) — 14 | 12 | 2 | 0 | 0 |
| Mobile & UI (U-01…U-08) — 8 | 4 | 3 | 0 | 1 |
| Automation (T-1…T-4) — 4 | 4 | 0 | 0 | 0 |
| **Total** | **31** | **6** | **0** | **1** |

Case-level detail lives with each team (`docs/test-reports/*-full-test-cycle.md`,
`docs/test-cases/*-full-test-cycle.md`, raw data in `docs/test-reports/raw/`). The six
regression cases (R-1…R-6) from the plan were not executed — waived as unnecessary for a
first cycle; R-1's purpose (a stable suite baseline) was covered by automation-qa (T-2).

## What was verified and held

- **Determinism (R1).** Two independent app instances produce the identical content hash
  `1181a20e…2d21` for the same fixture; the hash survives a refresh (F-10), a server
  restart (A-13) and re-fetches. Markdown exports are byte-identical apart from timestamps.
- **Planning correctness.** Graph, execution order and Problems tab match the plan data
  exactly: 7 waves + red unschedulable column, unique linear order 1…18, critical path
  markers, blocked-by lists, cycle loop drawn on real edges, dangling reference explained,
  badge counts consistent. 29 filter queries checked with exact result sets; sort modes
  never change wave membership; URL state round-trips; status labels follow the documented
  precedence (verified on a supplementary fixture that provides them).
- **API contract.** Snapshot schema vs `docs/API.md`, ETag/`If-None-Match` → 304,
  `Cache-Control: no-store`, exports (JSON/MD/Mermaid/DOT — DOT parsed with Graphviz 9,
  Mermaid rendered with mermaid-cli), project catalog + freshness shape, protected refresh
  admission (20 concurrent POSTs coalesce), sweep pacing, webhook signatures, 1 MiB limit,
  request protection, error containment, CLI (`views`, `plan`, `check` exit codes 0/1/2).
- **Security posture.** Login/session/CSRF/origin controls (A-09), credential-leakage
  probes (A-11, A-08), webhook HMAC verification, preference storage safety — all passed.
  No secrets in any response or log.
- **Suite baseline.** 2944 Vitest tests in a correct Linux container: **2940 pass**; the 4
  failures are the new by-design regression tests for open issues #2, #3, #6 and #8
  (verified independently by qa-manager). Host-side parallelism (not product logic) causes
  timeout flakes: 12–31 per run at default workers, **0 at `--maxWorkers=2`** across
  repeated runs. The four CI browser regressions pass (103 checks).

## Defects (9 open, all minor)

| # | Title | Severity | Found by | Regression test |
| --- | --- | --- | --- | --- |
| #2 | Webhooks accept `Content-Type: text/plain` instead of 415 | minor | A-08 | yes (fails by design) |
| #3 | 400 for a malformed `/api/` URL lacks `Cache-Control: no-store` | minor | A-03 | yes (fails by design) |
| #4 | Touch pinch does not zoom the graph (pans instead) | minor | F-12/U-05 | browser-check candidate |
| #5 | One Ctrl+wheel notch jumps to the 300 % zoom cap | minor | F-12 | browser-check candidate |
| #6 | Cycle warning text lists members sorted, not in real loop order | minor | F-04 | yes (fails by design) |
| #7 | Duplicate of #4 (same root cause, touch) | minor | U-05 | dup of #4 |
| #8 | Filter from a shared link / cleared with Esc not shown in the field | minor | U-06 | yes (fails by design) |
| #9 | At ≤430 px the tab strip clips Problems / hides Releases | minor | U-02 | browser-check candidate |
| #10 | README screenshots show the pre-4.2.1 layout | minor (docs) | U-01/U-07 | n/a (docs) |

Note for CI: the four by-design failing tests live on this QA branch. If the branch is
merged before the corresponding issues are fixed, `npm test` (and CI) will be red — land
them together with the fixes, or keep them unmerged until then. That is the client's call.

## Observations (not defects)

- Every page load logs a 404 for `/api/session` when no login is configured — expected per
  the documented behaviour, slightly noisy in logs.
- At 430 px the 20 % minimum zoom leaves 9 of 23 graph cards outside the stage (pan/zoom
  still works; limitation noted by mobile-qa, not filed).
- The demo fixture exercises 3 documented UI behaviours only via a supplementary local
  fixture (external issue, missing `updatedAt`, status labels); a future demo fixture
  covering those would widen what a tokenless demo can show.

## Out of scope (with reasons)

- **Real GitHub / GHES / Gitea / Forgejo integration** — needs forge credentials only the
  client can provide; the Gitea provider is CI-tested against live instances upstream.
- **Release publication against a real Gitea 1.26.1 (R23)** — needs a real instance,
  dedicated credentials and SSH trust; HTTP-level behaviour is covered by mocked unit tests.
- **Native mobile app (U-08)** — none exists; the responsive web UI was tested instead.
- No hardware was required; nothing was blocked by the environment.

## Recommendation

**GO.** Ship 4.2.1 as-is from a quality standpoint. Suggested order for the follow-ups:
fix #2/#3/#6/#8 and land their regression tests in the same commits (suite returns to
green), then #4/#5/#9 as small UI fixes, and refresh the README screenshots (#10). A
retest cycle of the nine issues is ready to schedule when fixes land.
