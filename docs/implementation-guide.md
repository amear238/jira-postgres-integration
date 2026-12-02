# Implementation guide

I designed this system and directed the build, using AI tools.

This covers what you provide, how setup goes, and what happens on the first full pull.

## What you provide

| Item | Notes |
|---|---|
| A Jira Service Management site | Built and tested on the Free plan |
| The project key | The export is set to `SOD`; you change it to yours |
| An Atlassian email and API token | Stored in n8n as a Basic Auth credential |
| A PostgreSQL database | You need rights to create a schema and tables, and a connection credential for n8n |
| An n8n instance | Built on self-hosted n8n 2.27.4 |
| One named person who acts on a red run | See the [user guide](user-guide.md) |

## Setup

1. Create a Postgres database and run `sql/schema.sql`. It creates the `jsm_ops` schema with three tables: `tickets`, `sync_errors` and `sync_state`.
2. Import `workflow/jsm-pull-all-pages.json` into n8n.
3. In the **Fetch Page** node, replace `YOUR-SITE` with your Jira site and add the Basic Auth credential.
4. Add your Postgres credential to the seven Postgres nodes.
5. In **Init State**, change the project key `SOD` to yours **in both places**: the full-pull query and the incremental query. If only the first is changed, the first run works and later runs fail.
6. Check your ticket count against the page limit below.
7. Run it once by hand.
8. Switch the workflow on so the schedule runs: every Monday at 07:00, in the n8n server's timezone.

## Check the page limit first

A run reads 50 tickets per page and stops after 10 pages (500 tickets). If your project holds more than that, the first pull ends **red**: the pages already read stay in `tickets`, `sync_errors` gets a "page cap reached" row, and the bookmark stays empty. Raise `cap` in the **Init State** node before the first run.

## The first full pull

- `sync_state` is empty, so the run asks for every ticket in the project.
- It follows Jira's page token from page to page.
- Each ticket is saved by its key, so reading a ticket twice updates the row instead of adding one.
- The bookmark is set to the run's start time, and only after the last page finishes cleanly.

Later runs ask only for tickets updated since the bookmark, plus 5 minutes of overlap.

## Confirm it worked

```sql
select count(*) from jsm_ops.tickets;
select * from jsm_ops.sync_state;
select * from jsm_ops.sync_errors order by id desc;
```

A clean first pull shows a ticket count that matches Jira's count for the project, one `sync_state` row holding the run's start time, and a green run in n8n. On the test project, the full pull brought in 261 tickets, equal to Jira's 261.

## What has not been proven

The 429, 503 and 401 responses were tested against a stand-in server. Jira itself has not returned those errors here. See [the write-up](writeup-and-incident-walkthrough.md#what-is-proven-and-what-is-not).
