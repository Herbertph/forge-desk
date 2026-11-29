# Mobile & UI QA report — Forge Desk 4.2.1 full cycle

- Member: mobile-qa (Unflaky). Branch `feature/full-test-cycle`.
- Build: Forge Desk 4.2.1 (`main` at `e8d5f4f`), demo app container `forge-desk-demo`,
  <http://localhost:8081>, config `config.demo.yaml` (view `demo`, 23 issues, 34 dependencies,
  7 waves, 1 cycle, 1 dangling reference).
- Cases: U-01 … U-08 from `docs/test-plan.md`, steps and evidence in
  `docs/test-cases/mobile-qa-full-test-cycle.md`.
- Raw results: `docs/test-reports/raw/mobile-qa-full-test-cycle.json`.

## Result

| Cases | Done | Passed | Failed | Blocked | Out of scope |
| --- | --- | --- | --- | --- | --- |
| 8 | 8 | 4 | 3 | 0 | 1 |

41 individual checks were run: 36 passed, 5 failed. The UI is sound at desktop widths
(1024 / 1440 px), in dark and light theme, with the keyboard, and at phone widths except for the
four defects below. Three of them are minor and one is already tracked by the functional pass.

## Per case

| Case | Result | Short reason |
| --- | --- | --- |
| U-01 1024 px layout | passed | 8 columns incl. the red Unschedulable column (5 cards), 23 cards, 7 critical-path markers, headers pinned while panning, no page overflow. Reference screenshot is stale (#10), comparison is structural. |
| U-02 narrow viewport | **failed** | Tabs, header, details panel and graph are usable and the order table keeps its data (swipeable), but at 390/430 px the tab strip clips Problems and hides Releases (#9). |
| U-03 dark theme | passed | Dark surfaces everywhere, contrast 14.75:1 / 5.69:1 / 6.69:1, menu with Match system · Light · Dark and "Forge Desk 4.2.1", choice persisted, system preference followed. |
| U-04 keyboard | passed | 45 focus stops all with a 2 px ring, no trap, `/` focuses and opens the filter, `Esc` closes the panel, `F` fits, Enter/Space open the details panel at 390 px. |
| U-05 touch zoom | **failed** | Pan works, buttons and compact LOD work, but a two-finger pinch pans instead of zooming (#4, duplicate #7). |
| U-06 filter + sort + deep link | **failed** | Round-trip and facet parity work, but a shared filtered link opens with the filter row collapsed and `Esc` empties the field while the filter stays applied (#8). |
| U-07 visual audit | passed | No clipped text, 25 intact icons, no overlapping controls, no overflow, fonts loaded. Screenshots stale (#10). |
| U-08 mobile-native app | out of scope | No native app exists; only the responsive web UI applies. |

## Defects filed (all severity minor, nothing fixed by the QA team)

- **#4** — touch pinch does not zoom the graph (filed by functional-qa, F-12/U-05). My pass
  reproduces it independently and adds mobile evidence.
- **#7** — pinch-to-zoom pans the dependency graph on touch devices (U-05). **Duplicate of #4**,
  commented as such; close both together.
- **#8** — a filter from a shared link or cleared with `Esc` is not shown in the search field
  (U-06, U-04). Two repro paths, one header logic.
- **#9** — at 430 px and below the Problems and Releases tabs are clipped by the tab strip (U-02).
- **#10** — README / `docs/screenshots/` still show the pre-4.2.1 layout (U-01, U-07);
  documentation.

## Limitations and notes

- The demo fixture has **no external issues** and **no status labels** (`agent:claimed`,
  `agent:blocked`, `spec:decomposed`, `wayfinder:map`), so the dashed external node rendering and
  the spec/map/in-progress badges could not be exercised here; they belong to the fixture used by
  F-01/F-08.
- The graph has a **20 % minimum zoom**; at 430 px "Fit" leaves 9 of 23 cards outside the stage.
  Recorded as a design limitation, not filed.
- At ≤ 640 px the header hides the fetched-at/hash chip and the legend; that is the intended
  responsive simplification and no control is lost.
- The Execution order table is 860 px wide at 430 px; it scrolls horizontally by touch, so no
  data is lost, but it needs a sideways swipe to reach Status/Assignees/Blocked by/Actions.
- Phone testing used headless Chrome with device metrics + touch emulation (CDP); no physical
  device was available. Pinch was driven both with `Input.dispatchTouchEvent` and
  `Input.synthesizePinchGesture`.
- The app was already running as documented in `docs/test-environment.md`; it stayed up and
  healthy for the whole pass. I did not restart or stop any container.

## Environment deviations

None. The demo app and `docs/test-environment.md` were used as recorded; no host-side `npm test`
or `format:check` was involved.
