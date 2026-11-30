# Jira support-ops pipeline

A pipeline that copies support tickets from Jira Service Management (Free plan) into Postgres, built in n8n with HTTP Request nodes. The point is not the report. It is how the pipeline behaves when the API misbehaves: every failure is logged, every stop ends the run red, and the bookmark moves only after a clean finish.

I designed this system and directed the build, using AI tools.

## What's here

| Path | What it is |
|---|---|
| `workflow/jsm-pull-all-pages.json` | The n8n workflow, 25 nodes. The Jira site name is replaced with `YOUR-SITE`. No credentials are included |
| `sql/schema.sql` | The three tables: `tickets`, `sync_errors`, `sync_state` |
| `docs/writeup-and-incident-walkthrough.md` | How it works, the failure rules, three staged failures with run ids, and what is and isn't proven |
| `docs/one-page-explainer.md` | The same in plain words |
| `docs/resolution-report.md` | Resolution time by request type and priority, on test data |

## How a run works

1. Read the bookmark: the start time of the last clean pull. None means a full pull.
2. Ask Jira only for tickets updated since then, plus 5 minutes of overlap.
3. Walk every page, 50 tickets each. Guards stop it at a page cap or a repeated page token.
4. Upsert each ticket on its key, so a re-read updates instead of duplicating.
5. Move the bookmark last. Any failure leaves it where it was.

| Response | What the pipeline does |
|---|---|
| 429 | Waits the seconds in `Retry-After` (capped at 60) and retries the same page |
| 5xx | Retries with waits of 2, 4, 8, 16 and 32 seconds, then gives up |
| 401, 403, 404 | Stops at once and flags a human |
| No response | Logs it and stops |
| Page cap or repeated token | Logs it and stops |

## Status, 2026-11-30

- Set to run every Monday at 07:00, server time. The first scheduled Monday run, on 2026-11-30, started on its own and finished clean.
- All 261 tickets are generated test data. The report shows the logic works, not how fast any team resolves tickets.
- The 429, 503 and 401 cases were tested against a stand-in server. Jira itself has not returned those errors here.

## Run it yourself

1. Create a Postgres database and run `sql/schema.sql`.
2. Import `workflow/jsm-pull-all-pages.json` into n8n (built on self-hosted n8n 2.27.4).
3. In the Fetch Page node, replace `YOUR-SITE` with your Jira site and add a Basic Auth credential: your Atlassian email and an API token.
4. Add a Postgres credential to the seven Postgres nodes.
5. In Init State, change the project key `SOD` to yours.
6. Run it once by hand. An empty `sync_state` makes the first run a full pull; later runs pull only what changed.
