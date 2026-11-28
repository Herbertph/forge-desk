# Test reports

Deliverables of the Unflaky QA team for this project. One cycle produces a pair
of files next to each other:

- `<slug>.md` — the client-ready test report (verdict, results, open issues,
  release recommendation).
- `<slug>.results.json` — the same result as data, schema v1, written in the
  same commit. The app renders its numbers from this file.

```json
{
  "version": 1,
  "environment": "staging",
  "recommendation": "GO",
  "totals": { "total": 40, "passed": 38, "failed": 1, "blocked": 1 },
  "coveragePercent": 82,
  "severity": { "critical": 0, "major": 1, "minor": 2 }
}
```

`version` is required and always `1`. `recommendation` is `GO`,
`GO WITH RESERVATIONS` or `NO-GO`. Only real counts, never estimates; the
numbers must match the Markdown report.

## Folders

- `progress/` — live per-member progress JSON (planned/done/passed/failed/
  blocked) while a cycle runs.
- `raw/` — per-member machine-readable results (`<member>-<slug>.json`).

Real defects are filed as GitHub issues on this repository and referenced from
the report.
