# Test requirements — Forge Desk 4.2.1 full cycle

Checkable requirements distilled from `README.md`, `docs/API.md`,
`docs/DETERMINISM.md`, `docs/ARCHITECTURE.md`, `docs/PREREQUISITES.md` and
`docs/CONFIGURATION.md`. Test cases in `docs/test-plan.md` reference these IDs.

## Planning core

- **R1 Determinism.** The same issue data always produces byte-identical plan
  JSON, the same order, the same layout and the same content hash — across
  repeat fetches and server restarts. Nothing may depend on wall-clock time,
  randomness or API response order. The content hash doubles as `ETag`.
- **R2 Execution order.** Dependencies come from native relations and body
  lines (`Depends on #12`, `Blocked by: [#12]`); waves are parallel layers,
  wave 1 can start now; a linear order breaks ties by priority label
  (`P0, P1, P2`); the critical path is the longest chain.
- **R3 Problem surfacing.** Cycles and dangling references are reported, never
  hidden: red "unschedulable" column in the graph, Problems tab with badge
  count and explanations, `check` CLI exits `2`.
- **R4 Open-issues-only.** Only open issues are planned; a closed issue never
  blocks anything.
- **R5 External issues.** A prerequisite in another view's repository appears
  as an external (dashed) node; dependencies across sources are not followed.

## Exports and CLI

- **R6 Exports.** JSON, Markdown, Mermaid, DOT. Markdown and DOT number waves
  from 1; JSON `wave` is 0-based. Export responses carry
  `Content-Disposition`; exports have no `ETag`.
- **R7 CLI.** `serve`, `views [--json]`, `plan <viewId> [-f md|json|mermaid|mmd|dot]`,
  `check [viewId...] [--json]`. `check` exit codes: `0` ok, `1` config/token/
  fetch error, `2` cycles or dangling references. Config resolution order:
  `--config`, `FD_CONFIG`, `./config.yaml`, env-only mode.

## Web UI

- **R8 Tabs and panels.** Graph (one column per wave + red unschedulable
  column, pinned wave headers, pan/zoom, `F` fit, compact LOD cards),
  Execution order (table grouped by wave), Problems (cycles, blocked issues,
  warnings with explanations). Clicking an issue highlights prerequisites and
  dependents and opens the details panel.
- **R9 Status labels.** `agent:claimed`/`agent/claimed` (and closing-PR
  references) → **In progress**; `agent:blocked` → **Blocked**;
  `spec:decomposed` → **Spec**; `wayfinder:map` → **Map**. All four replace
  **Ready**, are excluded from "ready to start" and `status:ready`, and
  dependency/cycle status takes precedence over all of them. Assignees alone
  do not imply progress. Removing the label and refreshing restores **Ready**.
- **R10 Filter language.** One query drives every tab: text, `#12`,
  `owner/repo#12`, qualifiers `status:`, `priority:`, `label:`, `@user`,
  `milestone:`, `repo:`, `parent:#71`, `is:critical`, `no:*`; same-field values
  are alternatives, different fields must all match, leading `-` excludes.
  Filter menu writes the same qualifiers. `/` focuses search, `Esc` leaves it
  or closes the details panel.
- **R11 Sort.** Issue number (default), last updated, prerequisite count,
  dependent count, execution order; per-wave columns keep their headers and
  numbers; no update time sorts last.
- **R12 URL state.** `#/view/<id>/<tab>?q=<query>&sort=<mode>` is shareable
  and restores view, tab, filter and sort. The first view opens on bare
  visits.
- **R13 Theme and responsiveness.** Light/dark/system theme menu; the layout
  stays usable at small viewports (minimum 1024 px is screenshot-covered;
  smaller sizes must not lose content or controls). The running version is
  visible in the theme menu.

## HTTP API

- **R14 Endpoint contract.** The endpoints and success shapes in
  `docs/API.md`, including `GET /healthz` (no auth), `/api/views`,
  `/api/views/:id/snapshot` (ETag / `If-None-Match` → `304`),
  `POST /api/views/:id/refresh`, `/api/views/:id/export.:format`,
  `/api/settings` (`refreshMinutes`, `version`).
- **R15 Project catalog and scope reads.** `GET /api/projects` catalog union
  (configured order, sorted distinct repos, policy `usable`/`conflict`),
  project/source snapshot + `freshness` shape, cache-first GETs (no
  `refresh=1` interpretation), protected refresh POSTs, scope exports honour
  `?refresh=1`.
- **R16 Sweeps.** `POST /api/refresh` starts/joins a protected all-source
  sweep; `GET /api/refresh` reports current/most recent without starting work.
- **R17 Caching headers.** All `/api/` responses `Cache-Control: no-store`.
  Static assets: `index.html` no-cache, `assets/` immutable, per-request
  resolution (no restart needed after rebuild).
- **R18 Authentication.** Without `FD_BASIC_AUTH` there is no login page and
  preferences are unavailable (`login-disabled`). With it: login page,
  form login `303`, session cookie, `GET /api/session` with CSRF token,
  logout; origin enforcement, CSRF per session, exclusive credentials.
- **R19 Webhooks.** Only exist with a secret configured (else `404`);
  HMAC-SHA256 verification over the raw body (`X-Hub-Signature-256`,
  `X-Gitea-Signature`); JSON only, 1 MiB; exempt from basic auth; invalidate
  the affected views (plan cache and scope observations).
- **R20 Request protection.** 1 MiB JSON limit, malformed JSON / unsupported
  content types / invalid paths rejected safely, credentials never logged or
  echoed, `FD_BASIC_AUTH` value never exposed in responses.
- **R21 Preferences.** Available only with login + configured storage;
  authoritative state with `revision`; favorites cap 200; remembered project
  may lie outside the catalog; removals keep the project visible and
  removable; single-owner via Linux `flock` (`store-locked` on conflict);
  unavailable reasons (`login-disabled`, `storage-not-configured`,
  `storage-missing`, `store-locked`, `unreadable`, `corrupt`,
  `unsupported-version`) map to honest messages; refuses symlinks and
  group/other-writable storage; non-Linux platforms refuse by design
  (`unsupported-platform` → unavailable, never a crash).

## Release publication (opt-in)

- **R22 Capability gating.** No release routes/capability unless configured;
  planning stays live when the forge is down or the release runtime fails;
  planning never issues writes.
- **R23 Real-forge behaviour** (Gitea 1.26.1, dedicated credentials, SSH
  trust, digest approval, reconciliation, receipts): **out of scope** this
  cycle — requires a real Gitea instance and secrets only the client can
  provide. HTTP-level behaviour is covered by the existing mocked unit tests.

## Non-functionals

- **R24 No secrets anywhere.** Tokens/passwords never appear in responses,
  logs, exports or error messages; config `tokenEnv` indirection is honoured.
- **R25 Failure containment.** Fetch errors, partial coverage and cooldowns
  surface as `freshness`/warnings without crashing the server; the server
  shuts down cleanly on SIGTERM.
