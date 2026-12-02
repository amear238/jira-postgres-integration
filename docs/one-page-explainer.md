# What I built, in plain words

**A system that copies support tickets from Jira into a database, and that fails loudly and safely when something goes wrong.** I designed this system and directed the build, using AI tools.

## The problem it solves

Support teams keep their tickets in one tool, but the people who plan staffing want to look at them in another. Someone has to copy the tickets across, every week, without losing any, duplicating any, or quietly breaking.

## How it works

Each run does the same four things:

1. **Check the bookmark.** The system remembers when it last finished a clean copy.
2. **Fetch only what changed** since then, a page at a time.
3. **Save each ticket by its number.** If a ticket is copied twice, the second copy replaces the first, so there are never duplicates.
4. **Move the bookmark last.** Only after the whole copy worked. If anything went wrong, the bookmark stays put, so the next run picks up exactly where this one should have.

## What happens when things go wrong

Jira can say "slow down", can be down, or can reject the login. Each gets a different response, because they are different problems:

- **"Slow down":** wait exactly as long as Jira says, then try again.
- **Jira is down:** wait a little, then longer, then longer, and give up after five tries. Hammering a struggling server makes it worse.
- **Login rejected:** stop immediately and tell a person. Trying again with a wrong password can never succeed.

Every problem talking to Jira is written to a log, and every stop shows up as a **failure**, never a quiet success.

## The most useful thing I learned

An early test failed, and the system reported success anyway. The error was logged correctly, but the run looked fine on the dashboard. A sync that fails while looking healthy is the worst kind, because nobody finds out until the data is wrong. I fixed it so every stop shows as a failure, and then tested the fix.

## What I can and can't claim

The system is set to start itself every Monday morning, and I confirmed that a scheduled start works. I haven't yet watched it run across a real week. I tested the three failure responses on a stand-in server, because Jira won't produce those errors on demand. The data is test data, so the report shows the logic works, not how fast any real team resolves tickets. For example, one kind of ticket shows about two days to resolve and another about three minutes, and both of those come from when I generated the test data, not from how anyone worked.
