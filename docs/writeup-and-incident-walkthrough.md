# B014 write-up: a support-ops pipeline that fails safely

**I designed this system and directed the build, using AI tools.** Date: 2026-11-29. Status: DRAFT for Amear's edit before any public use.

## What it is

A pipeline that pulls support tickets from Jira Service Management (Free plan), stores them in Postgres, and feeds a support-ops report. It is set to run itself every week, on Monday at 07:00. It runs in n8n using HTTP Request nodes. The portfolio point is not the report. It is how the pipeline behaves when the API misbehaves, and that the failures are written down.

## How it works

1. **Read the bookmark.** A one-row table (`sync_state`) holds the time of the last clean pull. Empty means do a full pull.
2. **Ask Jira only for what changed.** With a bookmark, the query is "updated in the last N minutes", where N is the time since the bookmark plus 5 minutes of overlap. Jira evaluates this on its own clock, so there is no timezone guesswork.
3. **Walk every page.** 50 tickets per page, following Jira's page token. Guards stop it at a page cap or if the same token comes back twice.
4. **Upsert on the ticket key.** Pulling the same ticket twice updates it rather than duplicating it. This is what makes the overlap safe.
5. **Move the bookmark last.** It is set to the run's start time, and only after the final page finished cleanly. Any failure leaves it where it was, so the next run re-reads the same window.

## The failure rules

| Response | What the pipeline does |
|---|---|
| 429 (rate limited) | Wait the number of seconds in `Retry-After` (capped at 60), retry the same page |
| 5xx (server error) | Retry the same page with doubling waits: 2, 4, 8, 16, 32 seconds; give up after 5 retries |
| 401 / 403 / 404 | Stop at once, no retries, flag a human |
| No response at all (network drop) | Log it and stop |
| Page cap or repeated page token | Log it and stop (more pages remain, so the sync is incomplete) |

Every error is written to a `sync_errors` table. Every stop ends the n8n run **red**, not green. That last rule came from a real bug (below).

## Three failures, staged and recorded

The 429, 503 and 401 cases were run against a stand-in server I built in n8n that replies with a chosen status code. They ran on a copy of the workflow with no Jira credential, writing to a test bookmark row. Jira would not return these errors on demand, and the real credential never went to the stand-in. The retry and classification code in the copy is identical to the live workflow.

**Failure 1: rate limited (429 with Retry-After: 3).** The stand-in rejected two calls, then accepted the third.
- Run: exec 5139185, success, 6.7 seconds.
- Logged: two rows, "retry 1 of 5 in 3s (Retry-After 3s)" and "retry 2 of 5 in 3s (Retry-After 3s)". It obeyed the server's number, not its own ladder.
- Result: third call returned 200, the run finished clean, and only then did the test bookmark move.

**Failure 2: server down (503, no Retry-After).** The stand-in always failed.
- Run: exec 5139194, ended red after 64 seconds.
- Logged: retries at waits of 2, 4, 8, 16 and 32 seconds (log timestamps 16:34:28.9, :31.1, :35.4, :43.6, 16:35:00.0), then "gave up after 5 retries".
- Result: bookmark unchanged (read back from the database).

**Failure 3: bad credentials (401).** The stand-in answered 401.
- Run: exec 5139222, ended red in 0.4 seconds.
- Logged: one row, "unauthorized, token rejected. HUMAN NEEDED, no retry". Zero retries.
- Result: bookmark unchanged.

## Real incidents that shaped the design

- **The silent fail.** A real 404 (a wrong URL I used on purpose) was logged correctly, but n8n showed the run as green "success". A sync that fails and looks fine is worse than one that crashes. Fix: a Stop-and-Error node on every stop path. The same flaw existed on the no-response path and the page-cap path, and both were fixed and then verified red (no-response: exec 5139048; page cap forced to 1: exec 5139241).
- **A wrong prediction during the build.** The 20-minute window was predicted to return 86 tickets and returned 81. The assumption was that Jira's cutoff lands on the minute. It lands on the second. The database cross-check showed 81 fits between 80 and 83. The fix was to trust the measurement, not the guess.
- **The missing resolved date.** The pull uses Jira's resolution date and, when that is missing on a Done ticket, the date the ticket moved to Done. Without that fallback, resolved tickets would show no resolution time and no error, another silent fail, found earlier in the build. The database now holds 87 resolved tickets and 0 Done tickets with a blank date.

## What is proven and what is not

**Proven (run record or database read-back):** full pull of 261 tickets equals Jira's 261; incremental pull of 81 on a moved bookmark; bookmark moves only on a clean finish; the 404, no-response, page-cap, repeated-token, 429, 503 and 401 behaviors above; and one run started by the schedule trigger on its own (exec 5139573: incremental, clean finish, bookmark advanced from 14:34:34 to 16:52:22 UTC).

**Not proven:**
- Jira itself has never returned a 429 or 5xx to this pipeline. The stand-in server did. Atlassian documents `Retry-After`, but I have not seen Jira send it here.
- The 429/503/401 tests ran on a copy, not the live workflow. The live workflow's red ending was verified on three other stop paths: no response, page cap and repeated token. So "every stop shows up as a failure" is verified on the live workflow for those three, and on the identical copy for the give-up-after-retries and 401 stops. The live copy of that last node (Fail Run) has not itself been triggered.
- The repeated-token stop was forced: I made the check treat the first real page token as already seen, because Jira will not repeat one on request. That proves the red ending. The detection itself was proven earlier against a stand-in that really repeated a token.
- The weekly timing. The schedule trigger was first tested at a 2-minute interval. It is now set to Monday 07:00 (the n8n server's timezone). The first Monday run started on its own and finished clean on 2026-11-30 (exec 5158336: incremental, no changed tickets, bookmark advanced). One Monday run does not show the weekly interval; that needs a second.
- The report's numbers are test data and prove logic only. Of 261 tickets, 87 are resolved. Request type "Submit a request or incident" (201 tickets, 67 resolved) has a median resolution of about 45.9 hours, because those tickets were created on 2026-11-27 and resolved in one batch on 2026-11-29. "Ask a question" (60 tickets, 20 resolved) has a median of about 3.3 minutes. Both come from when the seed scripts ran, and priority makes no difference in either group. Full table in `2026-11-29-b014-resolution-report-block.md`.

## Limits to say out loud

All 261 tickets are generated test data on a free Jira plan. Resolution times are artifacts of the seeding, not a measure of any team. The scheduled start is proven, but the weekly cadence has not yet been observed over a real week.
