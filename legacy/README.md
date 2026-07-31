# Legacy: Confluence/Jira-coupled Genesis loop

This is the original Genesis design: a five-skill session loop (`orient` →
`decide` → `work` → `verify-handoff` → `record`) built around Confluence as
external memory, Jira as the ticket/coordination system, and a separate
Codex-mini agent verifying work through Jira comments.

It was fully drafted but never actually installed in a consuming project (see
`~/Documents/_Projects/_Knowledge/Projects/Genesis/Genesis Status.md` at the
time this was archived). When Grainpress became the first real pilot, it had
no configured Jira ticket discipline and its editorial memory had already
moved from Confluence into Obsidian — so this design's two hard dependencies
weren't operational facts for the first real adopter.

The canonical, installable kit at the repo root is a lighter, git-native
model: no external ticket system or wiki required, decisions stay in the
session and the commit history rather than a separate approved-manifest gate,
and there is no separate verification agent. See the root `README.md` for
the current model.

**This is kept, not deleted**, because the ideas here are real and may fit a
future project that already has Jira/Confluence wired up for that discipline:

- `orient` and `record` as the two must-always-fire session bookends, and the
  specific insight that under-triggering (not over-triggering) is the failure
  mode worth designing against — this shaped the current kit's single
  `genesis-wrap-up` skill.
- The "decision" framing in `decide` (anything that constrains future work)
  and the interrupt rule (stop and re-surface a decision the moment it
  appears mid-work, rather than burying it) — preserved as guidance in
  `install/GENESIS.md` without the formal manifest-and-approval gate.
- `record`'s honesty gate ("do not describe the session as complete unless
  verification actually passed") — preserved directly in the current model's
  reporting step.
- `verify-handoff`'s rule that an unrunnable brief is the writer's defect,
  not the reader's — a good instinct for any handoff, human or agent.

If a future project wants this exact discipline (Confluence memory, Jira
ticket flow, a separate low-cost verification agent), install from here by
hand — `genesis init` does not manage this variant.
