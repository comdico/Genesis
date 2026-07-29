# [PROJECT NAME]

[One-line description of the site. e.g. "Grainpress — a film photography publication built on Ghost."]

## The one rule

Always run the **orient** skill before any work, and the **record** skill before
stopping. A session that doesn't end with record is an incomplete session.
The full loop is: orient → decide → work → verify-handoff → record.
Never write implementation code before the decide step's manifest is approved.

## Project memory (Confluence)

Confluence is the project's external memory. These page IDs are canonical — use
them directly, do not search for the pages.

- Cloud ID: `[CLOUD-ID]`            <!-- e.g. a54aab0c-42f9-4085-9906-4ae4bc74751d -->
- Space key: `[KEY]`
- Current State page ID: `[PAGE-ID]`
- Locked Decision Log page ID: `[PAGE-ID]`
- Architecture & Content Model page ID: `[PAGE-ID]`
- Build Blueprint page ID: `[PAGE-ID]`

The process these skills implement is documented for humans in the Genesis
space (GEN): https://comdico.atlassian.net/wiki/spaces/GEN/

## Work pipeline (Jira)

- Jira project key: `[KEY]`
- Ticket flow: To Do → In Progress (decide + work) → Testing (verification
  brief posted) → Done, or back to In Progress on a failed test report.
- Tickets are change specs, never user stories. Formats for the change spec,
  decision manifest, verification brief, and test report are in the Genesis
  space under "Template — Jira Formats".
- Jira is coordination, not memory. Tickets link to Confluence specs; never
  duplicate spec content into tickets.

## Decision discipline

A "decision" is anything that constrains future work: library and tooling
choices, data shapes, Ghost routing and tag strategy, CSS architecture, naming
conventions, scope cuts. Decisions are never made silently. They are proposed
in a decision manifest (decide skill), approved by the human, and appended to
the Locked Decision Log with a number, date, rationale, and the rejected
alternative. Cite locks by number ("per lock #14"). To reverse a lock, add a
superseding entry — never delete.

## Stack notes

- Platform: Ghost ([version])
- Theme repo: this repository
- Local dev: [commands]
- Deploy: [path]
