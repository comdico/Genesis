---
name: verify-handoff
description: Write the verification brief and hand the ticket to the tester agent. Use this whenever implementation work on a ticket is believed complete, before claiming a task is done, and before the record step. The brief is what the Codex mini tester executes — its quality determines whether cheap verification works at all.
---

# Verify-handoff

Purpose: package the completed work so a low-cost tester agent (Codex mini)
can verify it with zero project context. The tester only reads the brief —
it was not in the room while the work happened, which is the point.

## Brief-writing rules

- Write for an agent that knows nothing about the project. Every path, URL,
  command, and credential-free setup step must be explicit.
- One criterion per acceptance check from the ticket — same numbering. Never
  drop a check; if one can't be tested, say so and why.
- "PASS looks like" must be concrete and observable: exact text, element,
  status code, or rendered behavior. "Works correctly" is not a criterion.
- If a check needs visual judgment (layout, spacing), reduce it to something
  checkable: "the three cards sit in one row at 1440px; none wraps."

## Format (post as a Jira comment, then transition ticket to Testing)

```
VERIFICATION BRIEF — [TICKET-ID]

CHANGED
- [files / components / settings touched]

HOW TO TEST
- Environment: [URL / branch / commands to run]
- Setup: [any state needed first]

CRITERIA
1. [Acceptance check] → PASS looks like: [exact expected result]
2. [Acceptance check] → PASS looks like: [exact expected result]
```

## After posting

- Transition the ticket to **Testing**.
- Tell the user the ticket is ready for the Codex mini pass.
- If the tester's report later comes back with failures, the next session's
  orient step will route straight into the fix — do not pre-emptively start
  fixing in this session unless the user asks.

## Quality bar

If the tester returns "couldn't run" or misunderstands a criterion, treat it
as a defect in the brief, not the tester. Rewrite the brief; don't escalate
to a bigger model.
