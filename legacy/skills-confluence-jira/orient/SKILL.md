---
name: orient
description: Start-of-session orientation. Use this at the beginning of EVERY working session, before reading code, before answering questions about the project, and before picking up any ticket — even if the user jumps straight to a task like "fix the nav" or "continue where we left off". Reads project state from Confluence and the active ticket from Jira, then summarizes standing before any work begins.
---

# Orient

Purpose: load the project's external memory so this session starts from truth,
not from guesses. Never skip this because the task "seems simple" — simple
tasks done against stale state are how debt gets buried.

## Steps

1. Read CLAUDE.md for the canonical Confluence page IDs and Jira project key.
2. Fetch the **Current State** page (use the page ID directly; don't search).
3. Fetch the **Locked Decision Log** page. You don't need to memorize it —
   note the highest lock number and skim for locks touching today's area.
4. Identify the ticket for this session:
   - If the user named a ticket, fetch it with comments.
   - Otherwise check Current State's "Active work" and "Next up", confirm the
     choice with the user before proceeding.
5. Read the ticket's full comment trail. If the last comment is a failed test
   report, this session's job is the fix — say so.

## Output (required before anything else)

Post a short orientation summary to the user, in this shape:

> **Where we are:** [1–2 sentences from Current State]
> **This session:** [TICKET-ID] — [intent line from the ticket]
> **Relevant locks:** [#N short label, #M short label — or "none touch this"]
> **Flags:** [conflicts between ticket and locks, stale state, missing spec
> links — or "none"]

If the ticket conflicts with a lock, stop and raise it. Do not resolve the
conflict silently — that is a decision, and decisions go through the decide
skill.

After the summary, proceed to the **decide** skill. Do not write code first.
