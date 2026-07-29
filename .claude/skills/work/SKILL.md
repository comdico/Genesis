---
name: work
description: Rules of engagement while implementing a ticket. Use this during any build, coding, theme, template, or configuration work on the project — it governs Jira communication, scope discipline, and when to stop. Applies to every implementation task, including "quick fixes" and one-line changes.
---

# Work

Purpose: build exactly what the change spec says, communicate through the
ticket, and hand off cleanly to verification.

## Preconditions

- Orient has run this session.
- The decision manifest for this ticket is approved and its proposals are in
  the Locked Decision Log. If not, go to the decide skill first.

## Rules of engagement

1. **Comment on the ticket when starting** ("Starting implementation —
   [branch/scope note]"), **when blocked** (what's blocking, what's needed),
   and **when done**.
2. **Scope = the change spec.** Anything tempting outside it (refactors,
   "while I'm here" fixes) gets noted as a proposed new ticket in a comment,
   not done. The "Out of scope" section of the spec is binding.
3. **Honor the locks.** If correct implementation appears to require violating
   a lock, stop — that's a manifest amendment (see decide skill's interrupt
   rule), not a judgment call.
4. **No silent decisions.** Two reasonable ways to do something = interrupt
   and amend the manifest.
5. Follow the project's branch convention from the Build Blueprint / CLAUDE.md.

## Finishing

When the acceptance checks all appear satisfied locally:

1. Run the **verify-handoff** skill to write the verification brief and
   transition the ticket to Testing.
2. Do not transition the ticket to Done yourself — only the tester's report
   does that.
3. If the session must end mid-implementation, run the **record** skill
   anyway: an honest "in progress, stopped at X" in Current State beats a
   clean-looking lie.
