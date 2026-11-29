# API QA test cases — Forge Desk 4.2.1 full test cycle

Owner: api-qa. Plan: `docs/test-plan.md` cases A-01…A-14; requirements:
`docs/test-requirements.md` (R14–R21, R24–R25). Branch: `feature/full-test-cycle`.

Everything below was executed against the demo app and purpose-built extra
instances (see "Environment used" at the end). All checks were done by hand
with `curl`/Node scripts; no product code, fixture or test file was changed.

Rule applied: a case passes only when every check passes. Two low-severity
contract deviations (A-03, A-08) are filed as GitHub issues.

## A-01 Health, settings, views list

Steps:

1. `GET /healthz` (no auth).
2. `GET /api/settings`.
3. `GET /api/views`.

Expected: `200 {"status":"ok"}`; settings `{refreshMinutes, version}`;
views array of `{id, title, source, kind, repos}`.

Result: **PASS**. `/healthz` → `200 {"status":"ok"}`; settings →
`{"refreshMinutes":5,"version":"4.2.1"}`; views → the demo view with kind
`fixture` and repos `acme/api`, `acme/web`.

## A-02 Views and snapshot schema vs `docs/API.md`

Steps:

1. `GET /api/views/demo/snapshot`, validate the `Snapshot`/`Plan`/`Layout`
   schema from `docs/API.md`.
2. Validate invariants: nodes sorted by (repo, number), `order` matches the
   scheduled nodes, `waves` partition the scheduled nodes, `unschedulable`
   matches `wave: null`, edge `sources` a sorted subset of
   `native|body|sub-issue`, stats counters, integer layout geometry with one
   layout node per plan node and two points per edge.
3. Repeat for the project and source snapshots (nested `.snapshot`).

Expected: all fields present and consistent; demo has 23 issues, 34
dependencies, 7 waves, one cycle `acme/api#11 → #12 → #13` and one dangling
reference `acme/api#10 → #99`.

Result: **PASS**. Named view and both scope snapshots pass the schema script
(top-level keys, node fields, statuses, priority range, order/waves
consistency, stats, integer layout). Cycle and dangling warning present.

## A-03 ETag, conditional GET, refresh and cache headers

Steps:

1. Fetch snapshot headers; compare `ETag` with `contentHash`.
2. `If-None-Match` with the exact ETag, `W/"…"` and `*`.
3. `If-None-Match` with a stale value.
4. `POST /api/views/demo/refresh`; compare `fetchedAt`.
5. After refresh, send the previous ETag again.
6. Check `Cache-Control` on success, 304, 404, 403, 400 (malformed body),
   malformed URL, 405.

Expected: ETag equals the quoted content hash; matching/weak/`*` answer `304`
with no body; stale value answers `200`; refresh refetches (new `fetchedAt`,
same hash); old ETag still answers `304`; every `/api/` response carries
`Cache-Control: no-store`.

Result: **FAIL** (1 of 6 checks). ETag/304/refresh/no-store all behave as
documented. The single failure: a request whose URL is not validly encoded
(`GET /api/views/%zz/snapshot`) answers `400` with Fastify's
`{"statusCode":400,"code":"FST_ERR_BAD_URL",…}` and **no** `Cache-Control`
header, while every other `/api/` response seen (200/304/400/401/403/404/409/
413/415/503) carries `no-store`. Filed as issue #3 (low severity).

## A-04 Exports json/md/mmd/dot

Steps:

1. `GET /api/views/demo/export.{json,md,mmd,dot}`; check status, content type,
   `Content-Disposition`, absence of `ETag`.
2. Compare wave numbering: JSON `wave` 0-based 0–6; Markdown `### Wave 1…7`;
   DOT `subgraph "wave_1"…"wave_7"`.
3. Parse the DOT with Graphviz 9.0 (`dot -Tsvg`).
4. Render the Mermaid with `minlag/mermaid-cli` (`flowchart LR`).
5. Repeat for a project export (filename separator replacement, freshness and
   warning comments in mmd/dot, JSON is a `Snapshot`).

Expected: `200` with `inline; filename="<id>.<ext>"`, documented content
types, no ETag; valid Mermaid/DOT; 1-based md/dot waves, 0-based JSON.

Result: **PASS**. All four formats return the documented headers and
filenames (`demo.json`, `project-demo-acme-api.json`, …); JSON waves 0–6,
Markdown waves 1–7, DOT groups `wave_1`–`wave_7`; DOT parses in Graphviz and
renders SVG; Mermaid renders to SVG without parser errors; unschedulable
issues are listed; freshness/warning lines appear as `%%`/`//` comments in
scope exports.

## A-05 Project catalog and scope reads

Steps:

1. `GET /api/projects`: union of view repositories, configuration order,
   sorted distinct lowercase repos, policy shape.
2. Project and source snapshots: `{scope, snapshot, freshness, job}`, `viewId`
   conventions `project:<source>/<owner>/<repo>` and `source:<source>`,
   `fetchedAt` = oldest repository check, `freshness` exact shape.
3. Unknown project/source → 404 `unknown-project` / `unknown-source`.
4. Conflict instance: two views with different `ordering.priorityLabels` →
   catalog `policy.status = conflict` with source, `differingSettings`,
   `views`, explanation; project/source snapshot → `409 policy-conflict`.

Expected: as documented in `docs/API.md`; conflict inside the successful
response and as `409` on scope routes; no tokens in responses.

Result: **PASS**. Catalog has one source `demo`, projects `acme/api`,
`acme/web` sorted and distinct, `policy {status:"usable"}`; scope responses
match the documented shapes and `viewId` conventions; unknown project/source
return the documented `404` codes; the conflict config returns the conflict
object with `differingSettings:["ordering.priorityLabels"]` and a `409` on the
scope route.

## A-06 Refresh POSTs, cache-first GETs and export revalidation

Steps:

1. Scope refresh without `x-forge-desk-request: 1` → rejection.
2. Scope refresh with the header and a foreign `Origin` → rejection.
3. Scope refresh with the header and the matching `Origin` → `200`.
4. Cache-first `GET …/snapshot?refresh=1` must not refetch (compare
   `lastCheckedAt`/`fetchedAt`).
5. Scope export `?refresh=1` and `?refresh=true` must revalidate; `?refresh=0`
   must be ignored.
6. 20 concurrent project-refresh POSTs: all answer `200`, one coalesced job,
   bounded upstream requests.

Expected: launch protection (`403 missing-launch-header` /
`forbidden-origin`), cache-first GETs ignore `refresh=1`, exports honour
`?refresh=1|true` only, admission coalesces concurrent work.

Result: **PASS**. `403` with the documented codes without the header / with a
foreign origin; `200` with both; snapshot `?refresh=1` did not change
`lastCheckedAt`; export `?refresh=1` and `?refresh=true` advanced `fetchedAt`
(00:03:49 → 00:04:13 → 00:04:15) while `?refresh=0` stayed cached; 20
concurrent refreshes returned 20×`200` and produced only one upstream list +
dependency pair (4 mock requests).

## A-07 All-source sweeps

Steps:

1. `GET /api/refresh` before any sweep → `null`.
2. `POST /api/refresh` without the launch header → `403`; with it → `200`
   `SweepStatus` (trigger, state, sources in config order, projects).
3. `GET /api/refresh` reports id/last state without starting work.
4. Five concurrent POSTs join the running sweep (same id/startedAt).
5. Pacing with `refresh.requestsPerMinute: 5`: start a sweep against a mock
   Gitea source with 3 projects (6 request starts) and measure request times.

Expected: documented `SweepStatus` fields; GET starts no work; join keeps the
id; request starts never exceed the configured per-minute window.

Result: **PASS**. GET is `null` before the first sweep and stable afterwards;
unprotected POST `403 missing-launch-header`; sweep returns the documented
fields (state `completed`/`partial`, source `partial` because the fixture has a
dangling reference, project `checked` with `lastCheckedAt`); five concurrent
POSTs returned one id and one `startedAt`; with 5 requests/minute the first 5
starts were immediate and the 6th arrived 59.8 s later (sweep finished at
60 s), matching the 60-second window.

## A-08 Webhooks

Steps:

1. Instance without `FD_WEBHOOK_SECRET`: `POST /api/webhooks/github` → 404.
2. Instance with a secret: valid GitHub HMAC, invalid and missing signature,
   Gitea/Forgejo headers, `X-Hub-Signature-256` on the Gitea path.
3. Ping → `200 {"ok":true}`; unknown repository and missing
   `repository.full_name` → `202 {"invalidated":[]}`; signed invalid JSON →
   `400`.
4. Content types: `application/json`, `application/json; charset=utf-8`,
   `text/plain`, `text/html`, `application/octet-stream`,
   `application/vnd.api+json`, no content type.
5. Body size: 1,048,575 bytes accepted, >1 MiB → `413`.
6. Cache invalidation: snapshot, delivery, snapshot again.
7. Webhooks are exempt from basic auth; secret/signature never logged.

Expected (docs `docs/API.md` §webhooks): 404 without secret; `401` for
missing/malformed/wrong signatures; **JSON only — other content types `415`**;
`413` above 1 MiB; `202` with sorted invalidated view ids; next snapshot is
refetched (new `fetchedAt`, same hash); no secret in logs.

Result: **FAIL** (1 of 6 checks). Signature verification, ping, 404 without
secret, 413, 202 invalidated ids, basic-auth exemption, cache invalidation
(fetchedAt advanced, hash unchanged) and log hygiene all pass. **`text/plain`
bodies are accepted** (`202 {"invalidated":["demo"]}`) instead of `415`, while
`text/html`, `application/octet-stream`, `application/vnd.api+json` and a
missing content type correctly answer `415`. Filed as issue #2 (low severity).

## A-09 Authentication and session controls

Steps:

1. Login instance: `GET /login` (no auth), protected routes without
   credentials (`/api/views`, `/api/session`, browser `GET /` with
   `Accept: text/html`).
2. Form login (correct and wrong password).
3. `GET /api/session` for username + CSRF token.
4. Logout; reuse of the old cookie.
5. Cross-session CSRF, missing CSRF, foreign `Origin`, Authorization + cookie.
6. Login-disabled instance: `/login` and `/api/session`.

Expected: login page `200`; protected API `401 {"error":"Unauthorized"}`;
browser navigation redirected to the login page; form login `303` with an
HttpOnly cookie; wrong password `401`; session JSON
`{"username","csrfToken"}`; logout `303` clearing the cookie; CSRF/origin/
mixed-credential rejections with the documented codes; login routes absent
without a login.

Result: **PASS**. `/login` `200`; `/api/views` and `/api/session` `401`;
browser `GET /` `302 → login`; correct login `303` + `ev_session` cookie
(HttpOnly, SameSite=Lax); wrong password `401`; session returns the user and
CSRF token; logout `303` and the old cookie is dead (`401`); cross-session CSRF
`403 invalid-csrf`, missing CSRF `403 missing-csrf`, foreign Origin
`403 forbidden-origin`, Authorization + cookie `403 mixed-credentials`;
without a login `/login` and `/api/session` answer `404`.

## A-10 Preferences CRUD

Steps (login instance with `FD_PREFERENCES_DIR`):

1. `GET /api/preferences`; add in-catalog favorite, duplicate add.
2. Add with uppercase repo; add outside catalog.
3. `PUT` remembered project (new, duplicate, outside catalog).
4. Delete favorite, delete absent favorite, DELETE with a body.
5. Malformed inputs: invalid JSON, extra fields, `text/plain`, form encoding,
   body > 1 KiB, bad repo grammar, unknown source.
6. Unauthenticated access (cookie-less and Basic-auth-only).
7. Cap: on a 212-project catalog, add favorites up to the limit, then one more.
8. Persistence and outside-catalog favorites: remember + favorite, restart with
   a reduced catalog, read, remove, re-add.

Expected: available response `{available, revision, favorites, rememberedProject}`;
commit increments the revision, no-ops keep it; catalog membership enforced;
`400 invalid-request` for malformed input; `401` before login; `409` at the
200-favorite cap; state survives a restart, favorites outside the catalog stay
with `inCatalog:false` and can be removed.

Result: **PASS**. Revision 0→1→2→3→4 with identical no-op adds/remembers;
uppercase `ACME/Web` normalized to `acme/web`; outside-catalog add/remember
`409 not-in-catalog`; DELETE of an absent favorite keeps the revision; DELETE
with a body `400`; invalid JSON, extra fields, `text/plain`, form encoding and
>1 KiB `400 invalid-request` without echoing values; unauthenticated reads and
writes `401 unauthenticated`; GET with Basic auth `200`; the 200-favorite cap
accepts exactly 200 and then `409 favorites-limit` (and accepts a new favorite
after a removal); after a restart with a reduced catalog the stored favorite
shows `inCatalog:false`, `rememberedProject` is retained, the favorite can be
removed, and re-adding it is `409`.

## A-11 Request protection

Steps:

1. 2 MiB JSON to `POST /api/views/demo/refresh` → size rejection.
2. Malformed JSON with `Content-Type: application/json`.
3. `text/plain` body to a JSON route.
4. Invalid-encoding path (`/api/views/%zz/snapshot`) and encoded traversal
   (`/api/projects/demo/%2e%2e/%2e%2e/snapshot`), very long paths.
5. Credentials hygiene: requests with Basic credentials, then grep the
   container logs and response bodies for the password/Authorization header.
6. Health check after all of the above.

Expected (R20/R24): safe 4xx, no stack traces, credentials never logged or
echoed, server healthy afterwards.

Result: **PASS**. 2 MiB JSON → `413 {"error":"Request body is too large"}`;
malformed JSON → `400` with a plain message; `text/plain` on the named-view
refresh route is accepted and the body ignored (route takes no body);
invalid encoding → `400` safe JSON, traversal and long paths → `404`;
logs contain method/URL/host only — no `Authorization`, password, webhook
secret or signature; no response body contains the Basic-auth password;
`/healthz` still `200` afterwards.

## A-12 Error containment

Steps:

1. Unknown view snapshot; unknown export format for a named view, a project and
   a source; unknown `/api/` path; unsupported method.
2. Webhook to an unknown repository and without `repository.full_name`.
3. Health check after the error batch.

Expected: documented `404` bodies, no `5xx`, server stays healthy.

Result: **PASS**. `404 {"error":"Unknown view: nope"}`,
`404 {"error":"Not found"}` for the three unknown export formats, unknown
`/api/` path and `PUT /api/views`; webhooks to unknown/missing repositories
answer `202 {"invalidated":[]}`; `GET /healthz` `200` afterwards.

## A-13 Determinism at the API

Steps:

1. Compare `contentHash` of the demo view on the demo app (8081) and on a
   freshly started instance with the same fixture (8082).
2. Compare full documents ignoring `fetchedAt`; repeat fetches on 8081.
3. Restart the demo container (documented recipe) and compare the hash.
4. Compare Markdown exports between both instances.

Expected (R1): identical hashes and documents; restart keeps the hash.

Result: **PASS**. Both servers return
`1181a20e638836c9b73543250bb11eaf0a77e5b0735529275c36d30e8acb2d21`; documents
are identical except `fetchedAt`; after the documented restart of
`forge-desk-demo` the hash is unchanged; Markdown exports match.

## A-14 CLI

Steps (inside the app container, `--config /app/config.demo.yaml`):

1. `views --json` and human output.
2. `plan demo -f md|json|mermaid|mmd|dot`.
3. `check demo` and `check demo --json`.
4. Bad config path and invalid format.

Expected (R7): documented outputs; `check` exit `2` with the demo cycle and
dangling-reference warnings; exit `1` on config error.

Result: **PASS**. `views --json` matches `/api/views`; all five formats exit
`0`; `check demo` exits `2` listing the cycle, blocked-by-cycle and dangling
reference warnings; `check --json` returns `{ok:false, configWarnings, views[…]}`;
missing config prints `Config file not found: …` and exits `1`; invalid format
exits `1`. CLI Markdown/DOT/Mermaid output equals the API exports apart from
timestamps, and the JSON plan has the same hash and node order.

## Environment used

`docs/test-environment.md` remains authoritative for the demo app (8081) and
the Vitest container. For this pass I additionally ran, from
`forge-desk:local`:

- `fd-api-auth` on host port **8082** — demo fixture + `FD_BASIC_AUTH`
  (local throwaway credentials) + `FD_PREFERENCES_DIR=/home/node/fdprefs` +
  `FD_WEBHOOK_SECRET` (local throwaway value). Used by A-08, A-09, A-10, A-13.
- `fd-api-big` on **8083** — same plus a 212-project catalog (A-10 cap and
  persistence), with a named volume for `/home/node/fdprefs` so a restart keeps
  the profile.
- `fd-api-conflict` on **8084** — one source, two views with different
  `ordering.priorityLabels` (A-05 conflict).
- `fd-api-mock` on **8085** and `fd-api-mock-pacing` on **8086** — a Gitea
  source pointing at a small local mock forge (`mock-gitea.mjs`, host port
  8090) used for A-06 admission and A-07 pacing.

All ports are distinct from 8080 (unrelated process) and 4646 (Unflaky). These
five extra containers and the mock forge were removed after the pass; the demo
app (8081) and the Vitest container were left running. To retest issue #2 or
#3, restart the demo app as documented and start the auth instance with:

```sh
MSYS_NO_PATHCONV=1 docker run -d --name fd-api-auth -p 8082:8080 \
  -e FD_CONFIG=/app/config.demo.yaml \
  -e FD_BASIC_AUTH=admin:<local-test-password> \
  -e FD_WEBHOOK_SECRET=<local-test-secret> forge-desk:local
```
