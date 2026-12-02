# User guide

I designed this system and directed the build, using AI tools.

How the finished sync is used day to day.

## What runs, and when

The workflow starts on its own every Monday at 07:00, in the n8n server's timezone. You can also run it by hand from n8n. Each run copies the tickets updated since the last clean run, plus 5 minutes of overlap.

## Reading `tickets`

`jsm_ops.tickets` holds one row per ticket.

| Column | Meaning |
|---|---|
| `issue_key`, `issue_id` | The ticket's key and id in Jira |
| `request_type_id` | The Jira request type |
| `summary`, `status`, `priority` | As Jira had them at the last pull |
| `created_at`, `updated_at` | Jira's dates |
| `resolved_at` | Jira's resolution date. When that is missing on a Done ticket, the date it moved to Done |
| `pulled_at` | When this row was last written |

Tickets with no resolved date:

```sql
select issue_key, status, priority, created_at
from jsm_ops.tickets
where resolved_at is null
order by created_at;
```

For resolution times by request type and priority, run [`sql/resolution-report.sql`](../sql/resolution-report.sql).

## Checking `sync_errors`

```sql
select occurred_at, call_name, status_code, message
from jsm_ops.sync_errors
order by id desc
limit 20;
```

A row does not always mean the run failed. A retry is logged too, for example `HTTP 429: retry 1 of 5 in 3s (Retry-After 3s)`, and that run can still finish green.

## What a red run means, and who acts

A red run means the sync stopped before finishing. The bookmark did not move, so the next run reads the same window again.

The workflow sends no email or chat message. You see a red run in n8n's executions list, so the person named during setup needs to look there after the Monday run. They need access to n8n, the Jira credential and the database.

| What the row says | What happened | What to check, then run it again |
|---|---|---|
| `HTTP 401: unauthorized` | Jira rejected the token. No retry | The email and API token in the credential |
| `HTTP 403: forbidden` | A permission problem. No retry | The account's access to the project |
| `HTTP 404: not found` | Wrong URL or project. No retry | The site name in **Fetch Page** and the project key in **Init State** |
| `gave up after 5 retries` | Jira kept answering 429 or 5xx. 5xx waits were 2, 4, 8, 16 and 32 seconds; a 429 waits as long as `Retry-After` says, up to 60 seconds, or doubles the same way when Jira sends no header | Whether Jira is healthy |
| `HTTP 400` or another `client error, no retry` | Jira rejected the request. No retry | The project key (both places) and the query in **Init State** |
| A `jsm_pull fetch` row with no status code | No response from Jira, for example a network drop | The network path from n8n to Jira |
| `page cap reached` | More pages remained after the limit | `cap` in **Init State** |
| `repeated page token` | Jira returned the same page token twice | Run once more; if it repeats, look at the run in n8n |

If a run is red and there is no new row, open that run in n8n and read the node that failed.
