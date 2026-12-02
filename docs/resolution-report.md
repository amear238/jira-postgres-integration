# Resolution time by request type and priority

**Date:** 2026-11-29. **Source:** a read-only SQL query on `jsm_ops.tickets` (261 rows, equal to Jira's own count of 261), run through a separate read-only n8n check workflow (exec 5139254). Request type names read from Jira's service-desk API in the same run. The query is [`sql/resolution-report.sql`](../sql/resolution-report.sql). Re-run on 2026-12-01 (exec 5197570), it reproduces every figure below.
**Resolution time** is `resolved_at` minus `created_at`, in minutes. Only resolved tickets count toward it.

## The result

| Request type | Tickets | Resolved | Median resolution | Slowest |
|---|---|---|---|---|
| 1 "Submit a request or incident" | 201 | 67 | 2,752.1 min (about 45.9 hours) | 2,752.5 min |
| 2 "Ask a question" | 60 | 20 | 3.3 min | 3.4 min |
| All | 261 | 87 | n/a | n/a |

(Type 3 "Emailed request" has no tickets.)

By priority (resolved / total, median minutes):

| Priority | Type 1 | Type 2 |
|---|---|---|
| Highest | 3 / 10, 2,752.1 | 0 / 3, no data |
| High | 11 / 30, 2,752.1 | 5 / 9, 3.4 |
| Medium | 29 / 81, 2,752.1 | 5 / 24, 3.3 |
| Low | 21 / 70, 2,752.1 | 9 / 21, 3.3 |
| Lowest | 3 / 10, 2,752.1 | 1 / 3, 3.4 |

Integrity check: zero tickets resolved before they were created. 87 resolved tickets, all with a resolved date (none blank).

## What this does and does not show

**Correction to an earlier claim.** An earlier build note said every ticket was created and resolved within minutes. That is true only for request type 2. Type 1 tickets were created on 2026-11-27 and resolved together in one batch on 2026-11-29 (last resolved 14:12:42 UTC), so their "resolution time" is about two days.

**Neither number measures a real team.** Both are artifacts of when the seeding scripts ran: type 2 was created and resolved within a few minutes of each other, type 1 was created two days before it was resolved. Priority makes no difference in either group, because the scripts did not treat priorities differently.

**So the report proves the logic, not performance.** It shows the pipeline can pull tickets, keep the resolved date, and group by request type and priority correctly. It cannot show that any group is slow or fast. Present it that way.

Only 87 of 261 tickets are resolved (33%). The other 174 are still open, so the medians cover resolved tickets only.
