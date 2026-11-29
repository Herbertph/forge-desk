# Mobile & UI test cases — Forge Desk 4.2.1 full cycle

Cases `U-01` … `U-08` from `docs/test-plan.md`, executed by mobile-qa on branch
`feature/full-test-cycle` against the demo app at <http://localhost:8081>
(container `forge-desk-demo`, `config.demo.yaml`). Environment and restart recipe:
`docs/test-environment.md`.

All checks run in headless Chrome through the DevTools protocol (CDP) —
`Emulation.setDeviceMetricsOverride` for viewports, `Emulation.setTouchEmulationEnabled` +
`Input.dispatchTouchEvent` / `Input.synthesizePinchGesture` for touch, `Input.dispatchKeyEvent`
for the keyboard, `Emulation.setEmulatedMedia` for `prefers-color-scheme`. Every case has a
manual equivalent, given below so it can be repeated by hand.

Common setup for all cases:

1. `curl -s http://localhost:8081/healthz` returns `{"status":"ok"}`.
2. Open `http://localhost:8081/#/view/demo/graph` (23 issues, 34 dependencies, 7 waves plus the
   Unschedulable column).
3. Clear site data (`localStorage`) when a case depends on a stored theme.

---

## U-01 — 1024 px layout versus `docs/screenshots/graph-1024.png`

1. Set the viewport to 1024 × 768 and open the graph tab.
2. Check the page does not scroll horizontally.
3. Count the wave headers and the red Unschedulable column; count the cards inside it.
4. Count the critical-path markers; look for dashed external cards.
5. Drag the graph vertically; the wave headers must stay pinned.
6. Compare against the reference screenshot.

Expected: 1024 px layout usable; columns, unschedulable column, critical path and pinned headers
as in the screenshot; no page overflow.

Result: **passed** — 8 column headers (7 waves + Unschedulable, "5 issues in or behind a cycle"),
23 cards (4 ready / 14 blocked / 3 in cycle / 2 blocked by cycle), 5 cards inside the red band,
7 critical-path markers, header row stayed at y = 180 while the canvas panned 240 px,
`document.scrollWidth` = 1024. Notes: `graph-1024.png` predates the 4.2.1 project sidebar
(issue #10), so the comparison is structural, not pixel-exact; the fixture has no external issues,
so the dashed-node rendering is not exercised.

## U-02 — narrow viewport (≤ 430 px)

1. Set 430 × 932, then 390 × 844, with touch enabled.
2. Check for page-level horizontal overflow.
3. Open the tab row: every tab must be reachable and ≥ 44 px tall; the header buttons must stay
   visible.
4. Tap a card: the details panel must open inside the viewport and scroll.
5. Drag the graph with one finger: it must pan.
6. Open Execution order and swipe the table sideways: Status, Assignees, Blocked by and Actions
   must remain reachable.
7. Select the Problems and Releases tabs at both widths.

Expected: tabs, header and panel usable, no horizontal data loss, graph navigable.

Result: **failed** — no page overflow (430/430, 390/390), 4 tabs at 44 px, Projects / Refresh /
Export / Theme buttons visible, details panel 414 × 452 inside the 430 px viewport and scrollable,
touch pan works (`translate(16px,0)` → `translate(-164px,0)`), the order table scrolls horizontally
by touch (396 → 860 px content, 402 px swipe), Problems and Releases render correctly.
Failing checks: at both widths the tab strip (310 px of 457 px at 390; 350 px at 430) clips the
Problems tab mid-label and hides Releases entirely, with no scroll affordance → issue #9.

## U-03 — dark theme, system preference, theme menu

1. Emulate `prefers-color-scheme: dark` with no stored preference; open the graph.
2. Check body, card, panel and table colours and compute text contrast.
3. Open the theme menu; check the three options and the version label.
4. Choose Light, then Dark; reload; check the choice persists.
5. Select a card and open Execution order and Problems in dark theme.
6. Put the preference back to "Match system" and flip the emulated media.

Expected: dark surfaces everywhere, readable contrast, a persisted explicit choice that overrides
the system setting, and "Match system" following it.

Result: **passed** — body `rgb(14,16,20)`, cards `rgb(22,25,32)`; contrast 14.75:1 (title),
5.69:1 (keys, labels, inactive tab), 6.69:1 (status badge); menu "Theme · Match system · Light ·
Dark · Forge Desk 4.2.1"; Light/Dark stored in `localStorage` and kept over the reload; order,
problems and details panel keep dark surfaces; with no stored preference the page switched
`rgb(243,244,246)` ↔ `rgb(14,16,20)` with the media query.

## U-04 — focus states, keyboard traps, `/` `Esc` `F` at 390 px

1. Press Tab 46 times and record the focused element and its outline.
2. Press `/`, then `Esc`, then `F`; then focus a card and press Enter and Space.
3. Repeat at 390 × 844.

Expected: a visible focus ring on every stop, no trap, `/` focuses and opens the search, `Esc`
leaves the field/closes the panel, `F` fits, Enter/Space open the details panel.

Result: **passed** — 45 focus stops, all with a `2px solid` outline; focus cycles back to the first
control (no trap); `/` opened the filter row and focused `#filter-input`; `Esc` closed the details
panel; `F` fitted the graph (100 % → 20 %); Enter and Space on a focused card opened the panel.
One behaviour is recorded under U-06 because the case is about filter state: `Esc` inside the
search field empties the field while the filter stays applied (issue #8).

## U-05 — zoom, pinch and pan with touch; Fit

1. Pan with one finger.
2. Put two fingers on the graph and spread them; check the zoom label.
3. Zoom out with the − button past 70 %; check the compact card mode and its on-screen text size.
4. Press Fit; check the zoom and how much of the graph is inside the stage.

Expected: pan and pinch change the view, compact cards below 70 %, Fit restores the overview.

Result: **failed** — touch pan works; zoom buttons work; below 70 % the graph switches to compact
cards with ~11.9 px on-screen titles at 48 %; Fit resets 48 % → 20 %. Failing check: a two-finger
spread leaves the zoom at 100 % and pans instead (`translate(16px,0)` → `translate(111px,0)`);
`Input.synthesizePinchGesture` behaves the same → issue #4 (duplicate filed as #7). Note: at
430 px the 20 % minimum zoom means Fit still leaves 9 of 23 cards outside the stage; recorded as a
limitation, not a defect.

## U-06 — filter + sort + deep link round-trip

1. Press `/`, type `status:blocked`; check the card count, match counter and URL.
2. Choose "Last updated" in the sort menu.
3. Open the resulting URL in a fresh tab; check the query, the sort and the cards.
4. Open the filter menu and click the "Blocked" facet; check the query it writes.
5. Switch to Execution order; check the query and row count.
6. Enter a term that matches nothing; check the empty state and its Clear filter button.
7. With the toolbar open, type a query and press `Esc`.

Expected: the filter applies everywhere, the URL round-trips and the visible state always shows
the active query.

Result: **failed** — the filter leaves 14 of 23 cards with `?q=status%3Ablocked`; the deep link
restores query, sort and the same 14 issues; the facet menu writes `status:blocked`; Execution
order keeps the query (14 rows); the no-match state shows "No issues match this filter zzzz…" with
Clear filter. Failing checks: a shared filtered link opens with the filter row collapsed
(`#sort-filter` hidden, `aria-expanded=false`) though the view is filtered (issue #8), and `Esc`
in the field empties it while the filter and URL keep the query (issue #8).

## U-07 — visual defects versus screenshots

1. Open the graph at 1440 × 900 with the toolbar closed, then open it.
2. Look for clipped text, broken or empty icons, overlapping controls, and page overflow.
3. Check the fonts loaded and compare with `docs/screenshots/graph.png`.

Expected: no truncation of user-visible data, intact icons, no overlaps, no overflow.

Result: **passed** — 0 clipped text nodes, 25 inline icons all with a size and a path, 0
overlapping header controls, no page overflow, Geist and Geist Mono loaded, 23 cards and 34 edges.
The screenshots in `docs/screenshots/` do not match the 4.2.1 layout → issue #10 (documentation).

## U-08 — mobile-native app

Out of scope: no native mobile app exists (web UI only, per `docs/test-plan.md`). Recorded, not
counted as a pass.
