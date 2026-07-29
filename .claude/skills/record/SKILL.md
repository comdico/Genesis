---
name: record
description: End-of-session state write-back. Use this before ending ANY working session — after completing work, after a failed attempt, after a partial session, and whenever the user says they're done, signing off, or wrapping up. The session is not over until record has run. Rewrites Current State in Confluence, audits the decision log, and closes the ticket trail.
---

# Record

Purpose: write the session back into the project's external memory so the next
session (and the human) can orient from truth. This step is non-negotiable —
skipping it is how an AI workflow gets amnesia.

## Steps

1. **Rewrite the Current State page** (page ID in CLAUDE.md). REWRITE, do not
   append — the page must stay short enough to read over coffee. Fill every
   section: where we are, active work, blocked/failing, next up, last session
   (today's date, what was done, by which agent, verification outcome).
2. **Audit the decision log.** Every PROPOSED item from this session's
   manifest(s) must exist as a numbered lock. If any are missing, add them
   now with date, rationale, and rejected alternative.
3. **Close the ticket trail.** Final comment on the ticket summarizing the
   session outcome and linking forward ("verification pending", "failed on
   criterion 2, fix queued", or "done").
4. **Honesty gate:** do NOT describe the session as complete unless the
   ticket's test report passed. If verification is pending or failed, Current
   State must say so explicitly, under "Blocked / failing" — the next orient
   must land directly on it.
5. Confirm to the user: one line stating Current State is updated, which locks
   were added (by number), and what "Next up" now says.

## Tone rules for Current State

Plain, specific, and short. No celebration, no hedging. A stranger reading it
should know exactly what to do next and what not to trust yet.
