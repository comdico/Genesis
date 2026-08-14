<!-- Genesis kit source: GENESIS_SOURCE_PLACEHOLDER -->
# Genesis working method

This file is installed and updated by `genesis init`. It is identical across
every project that adopts Genesis — project-specific facts belong in
`.genesis/PROJECT.md`, not here. Do not hand-edit this file; edit it in the
kit repo, commit it there, and re-run `genesis init` everywhere it matters.
`genesis init` updates an untouched copy in place; it refuses to overwrite one
that has been hand-edited, and reports that as drift instead.

Genesis is a lightweight, git-native way of working on a production project
with a coding agent. It does not require an external ticket system or wiki. It
is a separate method from BMAD — do not mix the two in one project.

This file and `.genesis/PROJECT.md` are the canonical, tool-neutral guidance
for this project. Whichever agent you are, the method below is the same one:
the agent-specific entry point that pointed you here (`CLAUDE.md`,
`AGENTS.md`) exists only to carry you to these two files.

## The rule

Before doing any work in this project, read `.genesis/PROJECT.md`. It is
imported automatically alongside this file, so you already have it — but
treat it as ground truth, not as a substitute for reading the actual files it
points to. A project-context summary goes stale; the live files it links to
do not.

**Context compaction.** A long session may compact: the earlier conversation
is replaced by a summary automatically, without anyone choosing to. Anything
read before a compaction is no longer in front of you — you are working from
a description of it. After a compaction, re-read the live files the current
task actually depends on before acting on them. This is the rule above
applied to context that went stale mid-session rather than between sessions.

## The working cycle

Every unit of work — a bug fix, a feature, a one-line change — moves through
these steps. None of them require a form, a ticket, or sign-off from a
separate system. They require doing the step, not filling out its paperwork.

1. **Read project context and relevant live files.** Start from
   `.genesis/PROJECT.md`, then read whatever it points you to that's actually
   relevant to the task — do not rely on a stale summary (including this
   one) when the live file is one command away.
2. **State the concrete intended result.** One or two sentences: what will be
   true when this is done that isn't true now. If you notice this requires a
   choice between two reasonable approaches — a library, a data shape, a
   naming convention, anything the next piece of work would have to honor —
   say which way you're going and why before writing code. That's the whole
   of Genesis's decision discipline: no silent choices, stated in the open,
   in the session and the eventual commit message, not filed into a separate
   approval queue.
3. **Trace user-visible behavior and downstream consequences.** What does the
   user do, what responds, where does it end up, what else in the project
   does this touch. Do this before implementing, not after something breaks.
4. **Implement the smallest coherent change** that produces the stated
   result. Do not fold in unrelated refactors or cleanups; note them
   separately if they seem worth doing.
5. **Run the real project verification** from `.genesis/PROJECT.md`'s
   verification commands — not a stand-in, not "should work."
6. **Perform an adversarial check of likely live failures.** Ask what's most
   likely to break in actual use that the verification step wouldn't catch,
   and check those specifically.
7. **Report what is proven, inferred, or still unverified.** Say plainly
   which claims you actually watched happen (a command's real output, a
   rendered page you looked at), which are reasoned from the code, and which
   are still open. Do not describe a session as complete, or a change as
   working, unless it actually passed the verification you ran — an honest
   "verified structurally but not run live" beats a confident guess.
8. **Commit only the intended change, only when authorized.** Match the
   commit to what was actually asked for; do not sweep in unrelated changes
   sitting in the working tree. Never publish or deploy as a side effect of
   committing — those stay separate, explicit actions.

## Wrapping up a session

The `genesis-wrap-up` skill runs this sequence when a session is ending. It is
one skill, installed into whichever skill directories the agents working here
read. If you notice a session is winding down —
the user says they're done, signs off, or the natural unit of work is
finished — run it, or apply steps 5–8 above yourself if the skill doesn't
trigger. A session that stops mid-implementation without saying so plainly is
worse than one that ends honestly incomplete.

## What this deliberately does not include

- No external ticket system or wiki dependency. If a project has its own
  (Jira, Confluence, GitHub Issues), use it for coordination as that project
  already does — Genesis does not require or manage it.
- No formal decision-manifest-and-approval gate. State decisions in the open
  as you make them (step 2); the commit history is the record.
- No separate verification agent or handoff protocol. You run the real
  verification yourself, honestly reported.
- No phase gates, charters, or status forms. The eight steps above are the
  whole method.

If a project later needs the heavier version of this (an external system of
record, a separate low-cost verification pass, a formal locked-decision log),
that is a deliberate, larger choice for that project — see
`~/Documents/_Projects/Genesis/genesis-kit/legacy/` for the original design
this one was distilled from.
