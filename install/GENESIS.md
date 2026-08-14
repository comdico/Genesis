<!-- Genesis kit source: GENESIS_SOURCE_PLACEHOLDER -->
# Genesis working method

Genesis is a lightweight, git-native way of working on a production project
with a coding agent. This file is the method itself, identical in every
project that adopts Genesis; `.genesis/PROJECT.md` holds this project's own
facts. Together they are the canonical, tool-neutral authority for how work
is done here — whatever agent-specific entry point pointed you at them exists
only to carry you here. This file is kit-managed: improve it in the Genesis
kit, not in a project's copy of it.

## Authority

Before doing any work in this project, read `.genesis/PROJECT.md`, then read
the live files and external sources it identifies as authoritative for the
task in front of you. `PROJECT.md`, any session summary, and this file are
maps: they tell you where the truth is, and are not a substitute for reading
it. A summary goes stale; the live file it points to does not.

`PROJECT.md` is written and kept by the project itself, so it can be
incomplete or out of date. Follow its pointers rather than treating it as the
answer: where it disagrees with the live source it names, the live source
wins, and a gap in it is not evidence that a command, a constraint, or an
authority does not exist — check before concluding that.

**Context compaction.** Working context can be compressed or dropped
mid-session — automatically, without anyone choosing to — leaving you holding
a description of what you read rather than what you read. When that happens,
re-read the live sources the current task depends on before acting on them.
This is the rule above, applied to context that went stale mid-session rather
than between sessions.

## The working cycle

Every unit of work — a bug fix, a feature, a one-line change — moves through
these steps. None of them require a form, a ticket, or sign-off from a
separate system. They require doing the step, not filing its paperwork.

1. **Read project context and the relevant live files.** Start from
   `.genesis/PROJECT.md`, then read whatever it points you to that actually
   bears on the task — do not rely on a stale summary (including this one)
   when the live file is one command away.
2. **State the concrete intended result.** One or two sentences: what will be
   true when this is done that isn't true now. If it requires a choice
   between two reasonable approaches — a library, a data shape, a naming
   convention, anything later work would have to honor — say which way you're
   going and why before writing code. No silent decisions: state them in the
   open, in the session and in the eventual commit message, not into a
   separate approval queue.
3. **Trace user-visible behavior and downstream consequences.** What the user
   does, what responds, where it ends up, what else in the project this
   touches. Do this before implementing, not after something breaks.
4. **Implement the smallest coherent change** that produces the stated
   result. Leave unrelated work alone: do not fold in unrelated refactors or
   cleanups, and note them separately if they seem worth doing.
5. **Run the project's real verification** — the commands and checks
   `.genesis/PROJECT.md` defines as this project's, not a stand-in you
   invented, not "should work."
6. **Report what is proven, inferred, or still unverified.** Say plainly
   which claims you actually watched happen (a command's real output, a
   rendered page you looked at), which are reasoned from the code, and which
   are still open. Do not describe a change as working unless it passed the
   verification you actually ran — an honest "verified structurally but not
   run live" beats a confident guess.
7. **Commit only the intended change, and only when authorized.** Match the
   commit to what was actually asked for; unrelated changes sitting in the
   working tree stay out of it. Never publish, deploy, push, or cause any
   other external side effect merely because the implementation is finished —
   those are separate, explicitly requested actions.

## Finishing

Finishing the implementation is not finishing the work. Work is complete only
once it has been verified for real, the changes actually present in the
working tree have been reviewed against what was asked for, and the true
state — including whatever is unverified or incomplete — has been reported
plainly.

When you are concluding a session or a substantial unit of work, use the
`genesis-wrap-up` skill; it carries that procedure, and it applies whether
the work succeeded, failed, or is stopping part-way. If the skill is not
surfaced to you automatically, do not improvise a substitute: find the
installed `genesis-wrap-up/SKILL.md` under this project's agent skill
directory, read it, and follow it before reporting the work complete. A
session that stops mid-implementation without saying so plainly is worse than
one that ends honestly incomplete.
