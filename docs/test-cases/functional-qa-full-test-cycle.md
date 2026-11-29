# Functional test cases — Forge Desk 4.2.1 (F-01…F-12)

Owner: functional-qa. Source of expectations: `docs/test-plan.md`,
`docs/test-requirements.md`, `docs/API.md`, `README.md`, and the demo fixture
(`config.demo.yaml` + `test/fixtures/demo.json`).

Target: demo app <http://localhost:8081>, view `demo` (`#/view/demo/graph`),
container `forge-desk-demo` (see `docs/test-environment.md`).

Shared preconditions for every case:

- The demo app answers `GET /healthz` with `{"status":"ok"}`.
- `GET /api/views/demo/snapshot` returns 23 open issues, 34 dependency edges,
  7 waves, 5 unschedulable issues, 1 cycle (`acme/api#11 → #12 → #13`) and one
  dangling reference (`acme/api#99`).
- A fresh browser profile per case (no `localStorage`, viewport 1440×900)
  unless a step says otherwise.

A case passes only when **all** of its checks pass. A check whose precondition
the fixture does not provide is recorded as "not exercised" with the reason;
the report lists every such gap.

---

## F-01 Graph tab renders the demo

1. Open `#/view/demo/graph` and wait for the 23 cards.
2. Read the wave headers, the column bands and the cards.

Checks:

- 8 columns in x order: `Wave 1` … `Wave 7` then `Unschedulable`.
- Wave header strip sits above the zoomed canvas (`.col-heads` outside
  `.canvas`, `position: absolute; top: 0`, `z-index: 5`) and keeps `top: 0`
  after a pan, so headers stay pinned while the graph moves.
- The unschedulable column is visually red/danger-tinted (`.band.unsched`,
  `.col-head.unsched`) and holds exactly `acme/api#11, #12, #13, #14`,
  `acme/web#7`.
- Cards carry status classes: 3 × `st-in-cycle`, 2 × `st-blocked-by-cycle`,
  14 × `st-blocked`, 4 × `st-ready`.
- Every critical-path card shows `.card-crit`; the number of marked cards
  equals `plan.criticalPath.length` (7), and critical dependency edges are
  drawn with the `crit` marker (`.edge.crit` > 0).
- External issues render as dashed cards with an `External` badge
  (R5). *Demo fixture has 0 external issues (`stats.external = 0`): covered by
  the supplementary check in the report.*

## F-02 Issue selection highlights relations and opens the details panel

1. Click the card `acme/api#5` ("Users and memberships endpoints").
2. Read card classes, `.rel` labels and the details panel.

Checks:

- Selected card has `.selected` and `.rel` = `Selected`; the lines of the
  selected issue are emphasised (`.edge.up` / `.edge.down`).
- Every transitive prerequisite of `acme/api#5` is `.hl-up` with
  `Prerequisite`; every transitive dependent is `.hl-down` with `Dependent`;
  no unrelated card gets either class.
- Panel shows: key `acme/api#5`, title, `Wave 3 of 7`, `Position 5 of 18`,
  `2 issues must finish first`, `9 issues wait on this` (transitive dependents,
  with the note "Plus 7 indirect dependents, highlighted in the graph"),
  priority `P1`, milestone `v0.2 Core API`, label `backend`, `Blocked by` = 2
  (`api#2`, `api#4` in the `repo#n` form), `Blocks` = 2 (direct), `In progress` = 0.
- Clicking a related issue in the panel moves the selection; `Esc` closes the
  panel (`.panel` no longer `.open`) and removes all highlights.
- Clicking empty graph background with no selection does nothing harmful.

## F-03 Execution order tab

1. Open `#/view/demo/order`.
2. Read the table groups, order numbers and columns.

Checks:

- Group rows: `Wave 1` … `Wave 7` then `Unschedulable`; group counts match
  wave sizes (`4 issues, can run in parallel` first, `1 issue` where size 1).
- Scheduled rows show linear order numbers 1…18 (`order + 1`), unique and
  consecutive; the 5 unschedulable rows show `–` instead of a number.
- Critical-path rows show the critical marker (`.crit` in the `#` column);
  count equals `plan.criticalPath.length`.
- `Blocked by` column lists the direct blockers as issue buttons
  (`acme/api#4` → `api#2`), and `Nothing` for issues without blockers.
- Unschedulable rows explain the reason (`Part of the loop api#11 → api#13 →
  api#12 → api#11` for cycle members, `Waits on the cycle through api#12` for
  blocked-by-cycle).
- Clicking a row opens the details panel for that issue; the `Show in graph`
  action switches to the Graph tab with the issue selected.

## F-04 Problems tab

1. Open `#/view/demo/problems`.
2. Read the tab badge, the lede and every section.

Checks:

- Problems tab badge shows `3` (cycle + blocked-by-cycle + dangling warning)
  and matches the number of rendered sections.
- Lede: `3 problems in this plan` and `5 issues can't be scheduled until the
  dependency cycle is broken…`.
- Cycle section: pills drawn as a closed loop that follows the real edges
  `api#11 → api#13 → api#12 → api#11` (the fixture declares `#11 depends on
  #12`, `#12 blocked by #13`, and a native `#11 ← #13` relation), closing back
  on `api#11` (`.issue-pill.back`), with the cycle explanation.
- `Waiting on the cycle` section lists `api#14` and `web#7`, each with
  `via …` naming the cycle issue it waits on.
- Dangling reference section: explanation plus message
  `acme/api#10 references acme/api#99, which does not exist or is not
  accessible`.
- Clicking a cycle pill / `Show` button selects the issue and opens the Graph
  tab; the details panel is not shown on the Problems tab.

## F-05 Sort menu

1. On the Graph tab read the row order per wave column for the default sort
   (`Issue number`).
2. Choose each of the five modes in the Sort menu and re-read the graph.

Checks:

- The five options are `Issue number`, `Last updated`, `Prerequisites`,
  `Dependents`, `Execution order`; the chosen one is `aria-checked`.
- Wave membership and wave numbers never change: the same issues stay in the
  same columns and the headers keep `Wave n` labels and counts.
- Row order inside the columns changes as the mode demands; verified for
  Wave 1, whose order differs between `number`, `updated`, `dependents` and
  `execution` (e.g. `updated` puts `acme/api#3` first, `dependents` puts
  `acme/web#5` second).
- Execution-order mode restores the server row order (same as first visit).
- The same order is applied to the rows of the Execution order tab.
- The URL carries `sort=<mode>` (default `number` omitted) and the Sort button
  title shows `Ordered by …`.
- An issue without an update time sorts last under `Last updated`
  (R11). *Demo fixture gives every issue an `updatedAt`: covered by the
  supplementary check in the report.*

## F-06 Filter language

For every query, type it into `#filter-input` and compare the visible cards
with the expected set; also compare the `n of 23` match counter and the
Execution order tab rows.

Checks:

- `authentication` → only `acme/api#4` (text matches title).
- `#12` → only `acme/api#12`; `acme/api#12` → same; `acme/web#12` → none.
- `status:blocked` → 14 issues; `status:ready` → 4; `status:cycle` → 3;
  `status:blocked-by-cycle` → 2; `status:unschedulable` → 5;
  `status:external` → 0 (and the empty state is shown).
- `priority:P0` → 6 issues; `priority:none` → only `acme/api#16`.
- `label:docs` → only `acme/api#8`; `label:backend` → 11 issues.
- `@bob` → `acme/api#2`, `acme/api#5`, `acme/api#15`.
- `milestone:"v0.1 Foundations"` → 5 issues; `milestone:v0.1` → 0.
- `repo:web` → 8 issues (all `acme/web`) — and only the columns holding
  `acme/web` issues remain (`Wave 1, 3, 5, 6, 7, Unschedulable`); hidden waves
  disappear, no empty `Wave 2`/`Wave 4` headers remain.
- `parent:#2` → `acme/api#2` and `acme/web#2` (a bare number matches by issue
  number in any repository, like `#12`; nothing declares a parent here).
- `is:critical` → the 7 critical-path issues.
- `no:assignee` → 8 issues; `no:milestone` → 7 issues; `no:label` → 0.
- Same-field alternatives: `status:ready,blocked` = `status:ready status:blocked`
  = 18 issues; different fields must all match: `status:blocked repo:web` = 5.
- Exclusion: `-@bob` → 20; `label:frontend -label:design` → 7.
- With `priority:P0` (the chains between the P0 issues run through hidden
  P1/P2 issues) dashed "through hidden issues" lines are drawn
  (`.edge.indirect` > 0, title `… through hidden issues`) and the legend shows
  `Through hidden issues`; with `repo:api` no wave column is left empty.
- Filter menu parity: pressing `Filter` lists the same statuses/priorities/
  people/milestones/labels/repos; choosing `Blocked` writes `status:blocked`
  into the input and yields the same 14 issues as typing it; the facet shows
  the count 14 and `aria-checked=true`; choosing it again removes the token.
- `zzz-no-match` → graph empty state `No issues match this filter`, counter
  `0 of 23`, order tab empty state, and `Clear filter` restores 23.
- A filter never changes tab membership: the Problems tab keeps its problems
  with a filter active (R10: one query drives every tab, problems stay
  reachable).

## F-07 URL state

Checks:

- Deep link `#/view/demo/order?q=status%3Ablocked&sort=updated` restores:
  Execution order tab active (`aria-selected=true`), filter input
  `status:blocked`, 14 rows, Sort button title `Ordered by Last updated`.
- Bare visit `/` opens the first (only) view: the hash is rewritten to
  `#/view/demo/graph` and the graph renders 23 cards.
- Editing the hash to `#/view/demo/problems` applies immediately (no reload):
  Problems tab active.
- `#/view/demo/graph?q=priority:P0&sort=dependents` yields 6 cards and the
  dependents order; an unknown `sort=bogus` falls back to `Issue number`.
- Typing in the filter updates the hash (`q=`) without a history entry per
  keystroke; changing tab writes `#/view/demo/<tab>`.
- Reloading a deep link keeps the same tab, query and sort.

## F-08 Status labels (R9)

Checks (each label replaces `Ready` and is excluded from `status:ready`):

- `agent:claimed` / `agent/claimed` → **In progress**; `agent:blocked` →
  **Blocked**; `spec:decomposed` → **Spec**; `wayfinder:map` → **Map**.
- Dependency/cycle state wins over a status label (a label on a blocked or
  in-cycle issue does not show its label status).
- Assignees alone do not imply progress.
- Removing the label and refreshing shows **Ready** again.
- *The demo fixture contains none of these labels: covered by the
  supplementary fixture check in the report; the "remove + refresh" step needs
  a live forge (out of scope this cycle).*

## F-09 Keyboard and theme

Checks:

- `/` from the page body opens the sort/filter row and focuses
  `#filter-input`; `/` typed inside the filter is not swallowed.
- `Esc` in the filter blurs it and clears focus; `Esc` with a selection closes
  the details panel.
- `F` on the Graph tab fits the graph (same zoom percentage as the `Fit`
  button) and does nothing on other tabs.
- Tab walk: starting from the first card, `Tab` moves through cards in DOM
  order; every interactive control is reachable and shows a visible focus ring
  (`.card:focus-visible`, buttons).
- Theme menu lists `Match system`, `Light`, `Dark`; choosing `Dark` sets
  `html[data-theme=dark]` and survives a reload; `Match system` removes the
  attribute and honours `prefers-color-scheme`.
- The running version (`Forge Desk 4.2.1`) is visible in the theme menu.

## F-10 Refresh

1. Record `Fetched …`, the hash text and its tooltip.
2. Click `Refresh` and watch the network + the UI.

Checks:

- A `POST /api/views/demo/refresh` request is sent; the button shows
  `Refreshing` while the request runs and `Refresh` afterwards.
- The fetched-at text/tooltip updates to the new time (visible change).
- The content hash stays identical because the fixture data is unchanged
  (R1 determinism); it is re-rendered with the same short hash.
- No error banner appears and the plan stays usable (23 cards).

## F-11 Export menu

Checks:

- The Export menu lists `JSON`, `Markdown`, `Mermaid`, `DOT`, each linking to
  `/api/views/demo/export.<format>`.
- Clicking an entry downloads a file with a sensible name
  (`demo.<ext>`, e.g. `demo.plan.json` / `demo.plan.md`) rather than opening a
  blank tab; all four formats are reachable from the menu.
- On a scoped (project) route the entry points at the scope export
  (URL check only, no download).

## F-12 Pan / zoom / LOD

Checks:

- Dragging empty canvas pans the graph (translate changes, no selection
  change).
- `Ctrl`/`Cmd` + wheel zooms around the pointer and the zoom label follows;
  a pinch gesture (touch emulation, two pointers) zooms as well.
- The `Fit` button and the `F` key produce the same zoom (whole graph
  visible); pressing `100%` on the label resets to 100 %.
- Zooming out below 70 % switches the cards to the compact LOD form
  (`.graph-pane.compact`, card foot hidden, text counter-scaled) and zooming
  back restores the detail cards.
- Panning/zooming never changes the wave headers' vertical position
  (pinned) nor the wave membership.
