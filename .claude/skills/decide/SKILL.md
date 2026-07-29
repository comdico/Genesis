---
name: decide
description: The decision gate. Use this after orienting and BEFORE writing any implementation code for a ticket. Also use it mid-work whenever an unanticipated technical choice surfaces. Produces a decision manifest for human approval and appends approved decisions to the Locked Decision Log. Triggers include starting any ticket, choosing a library or approach, changing data shapes or routing, or any moment where two reasonable implementations exist.
---

# Decide

Purpose: technical decisions are never made silently. Every choice that
constrains future work is surfaced, approved, and logged BEFORE implementation.
This is the step that replaces user-story decomposition, where such choices
would otherwise be buried as "implementation detail".

## What counts as a decision

Anything the next ticket would have to honor: library/tooling choices, data
shapes, Ghost routing and tag strategy, template structure, CSS architecture,
naming conventions, scope interpretations, deferrals. If you find yourself
picking between two reasonable options, that pick is a decision.

## Steps

1. Read the ticket's change spec. Enumerate every technical choice the work
   implies — including ones the spec author may not have noticed.
2. Classify each choice:
   - **LOCKED** — already resolved. Cite the lock number from the Locked
     Decision Log. Do not re-decide locked items.
   - **PROPOSED** — new. State the option you recommend, ONE rejected
     alternative, and the consequence (what future work must now honor).
   - **DEFERRED** — explicitly punted. State what it blocks and when to
     revisit.
3. Post the manifest as a Jira comment on the ticket, using the exact format
   below, AND show it to the user in chat.
4. **Wait for human approval.** Do not begin implementation until the user
   approves or amends the manifest. Trivial manifests ("No new decisions;
   covered by locks #N, #M") still get posted but may be approved in passing.
5. On approval, append each PROPOSED item to the Locked Decision Log page as a
   new numbered row (date, decision-as-constraint, rationale, rejected
   alternative). Reference the new lock numbers back in the ticket comment.

## Manifest format (Jira comment)

```
DECISION MANIFEST — [TICKET-ID]

LOCKED (already resolved)
- [Choice] — per lock #N

PROPOSED (needs approval)
- [Choice taken] over [rejected alternative]
  Consequence: [what future work must now honor]

DEFERRED (explicitly punted)
- [Choice] — blocks [what]; revisit when [condition]
```

## The interrupt rule

If an unlisted decision surfaces during the work step: STOP. Amend the
manifest (new comment: "MANIFEST AMENDMENT — [TICKET-ID]"), get approval, log
it, then resume. Burying it and continuing is the single failure mode this
entire workflow exists to prevent.
