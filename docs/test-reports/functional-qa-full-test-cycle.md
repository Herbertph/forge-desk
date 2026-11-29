# Functional QA report — Forge Desk 4.2.1 (F-01…F-12)

Member: functional-qa · Branch `feature/full-test-cycle` · 2026-11-28
Cases: `docs/test-cases/functional-qa-full-test-cycle.md`
Raw results: `docs/test-reports/raw/functional-qa-full-test-cycle.json`

Target: demo app `forge-desk:local` (v4.2.1) in container `forge-desk-demo`,
<http://localhost:8081>, view `#/view/demo/graph`, content hash
`1181a20e…2d21`. Browser: Chromium 141 headless (Playwright 1.65.1),
viewport 1440×900, fresh profile per case.

## Result

**11 of 12 cases pass, 1 fails (F-12).** 96 of 98 checks pass, 3 defects filed.

| Case | Result | Checks | Notes |
| --- | --- | --- | --- |
| F-01 Graph tab | **pass** | 11/11 | 8 columns, pinned headers, red unschedulable column, 7 critical-path cards/6 critical edges, status classes. External node covered on the supplementary fixture. |
| F-02 Selection + details | **pass** | 12/12 | `.hl-up`/`.hl-down` match the computed closures exactly (2 up / 9 down for api#5); panel facts, counts, blocked-by list, panel navigation, Esc. |
| F-03 Execution order | **pass** | 9/9 | 7 wave groups + Unschedulable, unique linear numbers 1…18, `–` for unschedulable, critical markers, blocked-by column, cycle explanations, Show-in-graph. |
| F-04 Problems | **pass** | 8/8 | Badge 3 = 3 sections, loop `api#11 → api#13 → api#12 → api#11` (real edges), waiting issues, dangling `#99`, pill navigation. Warning **text** from `plan.warnings` is wrong → issue #6. |
| F-05 Sort | **pass** | 9/9 | 5 modes; membership and headers never change; four distinct Wave-1 orders verified; order tab follows; `sort=` in URL. Unknown update time covered on the supplementary fixture. |
| F-06 Filter | **pass** | 11/11 | 29 queries with exact result sets and counters, hidden waves disappear, dashed hidden-dependency links (5 under `priority:P0`), no-match state, facet parity (Blocked 14 writes `status:blocked`). |
| F-07 URL state | **pass** | 8/8 | Deep link restores tab/query/sort (and survives reload), bare visit → `#/view/demo/graph`, live hash edits, invalid sort falls back, typing replaces without history entries. |
| F-08 Status labels | **pass** | 2/2 | Demo fixture has no status labels: executed on the supplementary fixture (13/13): `agent:claimed`, `agent/claimed`, `agent:blocked`, `spec:decomposed`, `wayfinder:map`; dependency/cycle precedence; `status:ready` exclusion; assignees alone stay Ready; removal restores Ready. |
| F-09 Keyboard + theme | **pass** | 10/10 | `/` focuses the filter, Esc blurs/closes, `F` = Fit and is graph-only, real Tab walk over the cards with a focus ring, dark/system theme persisted and honoured, version shown. |
| F-10 Refresh | **pass** | 5/5 | `POST /api/views/demo/refresh`, "Refreshing" state, fetched-at updates, **content hash unchanged** (determinism), no error banner. |
| F-11 Export menu | **pass** | 5/5 | Four entries resolve to `/api/views/demo/export.{json,md,mmd,dot}`, each 200 with `filename="demo.*"`; project route exports `/api/projects/demo/acme/api/export.*`. |
| F-12 Pan/zoom/LOD | **fail** | 6/8 | Drag pan, Fit/F, compact LOD < 70 %, 100 % detail cards and pinned headers work. **Fails:** touch pinch does not zoom (#4), one Ctrl+wheel notch jumps to the 300 % cap (#5). |

## Defects filed

| Issue | Severity | Case | What |
| --- | --- | --- | --- |
| #4 | medium | F-12 | Two-finger pinch on a touch screen pans instead of zooming (`touch-action: none` + no touch/gesture handling; only `wheel`+ctrl zooms). |
| #5 | low | F-12 | `Ctrl`+wheel zoom factor `e^(0.01·Δy)`: one 100 px notch = 100 % → 272 %, one 120 px notch (Windows) = 300 % cap; zoom buttons step 20 %. |
| #6 | low | F-04 | `plan.warnings` cycle text joins the SCC in sorted key order (`#11 → #12 → #13`) although the real loop is `#11 → #13 → #12 → #11`, which the Problems tab draws. API/CLI text only. |

## Supplementary fixture (documented in `docs/test-environment.md` §4)

Second instance of the same image on **:8091** (`fd-fqa-supp`) with a local,
untracked fixture (`acme/app`, one external prerequisite from `acme/other#1`,
one issue without `updatedAt`, all four status labels, a claimed issue inside a
2-cycle). 13/13 checks pass: external card dashed with an `External` badge,
`updatedAt = null` sorts last, all label→status mappings, precedence,
`status:` filters and label removal → Ready (fixture edited + instance
restarted, because the fixture provider caches the file per process).

## Observations (not defects)

- Every load logs a 404 for `/api/session` when login is disabled (R18). The
  failed fetch shows up as a console error only.
- Exports are served `Content-Disposition: inline`, so a menu click opens a
  named tab (`demo.json`) rather than starting a download. R6 only requires
  the header; recorded because F-11 says "downloads".
- At the fitted zoom (44 % here) the cards are already in compact LOD form;
  that is the documented rule (compact below 70 %), not a bug.
- The Execution order table sorts its rows by the current sort mode (default:
  issue number), so the `#` column is not monotonic down the page.

## Not exercised

- Real forge integration (GitHub/GHES/Gitea/Forgejo), release publication and
  the native mobile app: out of scope in the plan.
- "Remove the label and refresh" against a live forge: needs a mutable source;
  approximated with a fixture edit + restart.

## How it was run

Playwright scripts outside the repository
(`C:/Users/herbe/AppData/Local/Temp/opencode/fqa4/run.js` and `supp.js`,
`results.json`, `supp-results.json`); nothing was added to the repo except this
report, the case file, the raw results, the progress file and the environment
note. No product code, test code or fixture was changed.
