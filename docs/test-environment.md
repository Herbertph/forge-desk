# Test environment

How the Unflaky team runs Forge Desk for testing. Keep this up to date: the
next member reuses it and restarts it if it is down.

## Latest verified setup

- **Date:** 2026-11-28
- **By:** qa-manager
- **Host:** Windows (win32), Node.js ≥ 22, Docker Desktop available.

### Install

```sh
npm ci
```

### Run (demo fixture — no network, no token needed)

```sh
npm run build
FD_CONFIG=config.demo.yaml npm start
```

- URL: <http://localhost:8080>
- Health: `GET /healthz` → `{"status":"ok"}`
- Demo data: `test/fixtures/demo.json` ("Acme demo roadmap", view id `demo`;
  contains an intentional dependency cycle `acme/api#11 → #12 → #13` and a
  dangling reference `acme/api#10 → #99`).
- Stop: `Ctrl-C` in the terminal that owns the process (or kill the recorded
  PID). Never stop processes the team did not start.

### Ports

- `8080` is the server default (`FD_PORT` / `PORT` env override if taken; pick
  a free port, never Unflaky's own port 4646).

### Checks

```sh
npm run typecheck
npm test
npm run format:check
```

## Notes

- No database, no data volume for planning: snapshots are in-memory and
  refetched after a restart.
- `.env` files, compose overrides and port changes stay local and untracked.
- Record any deviation from the commands above here before handing off.
