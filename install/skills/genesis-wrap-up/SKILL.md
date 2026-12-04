---
name: genesis-wrap-up
description: End-of-work discipline for a Genesis-adopted project — final verification, an adversarial check of likely live failures, scope review before committing, and an honest status report. Use it whenever a session or a substantial unit of work is concluding — after completing work, after a failed or partial attempt, and whenever the user says they're done, signs off, says "wrapping up", "that's everything", "let's stop here", or similar. Not a mid-implementation checkpoint; it fires when work is ending, not while it is under way. Work is not properly finished until this has run, even if the honest answer is "incomplete, stopped at X".
---
<!-- Genesis kit source: GENESIS_SOURCE_PLACEHOLDER -->

# Genesis wrap-up

Purpose: close out work honestly, so the next session — or the next person
reading the commit log — knows exactly what happened and can trust it.

`.genesis/GENESIS.md` requires that work is finished only once it has been
verified, scope-reviewed, and honestly reported. This file is the procedure
for that, and the only place it is written down: the working method states
the requirement and deliberately does not repeat these steps. This is also
the one part of the Genesis cycle that under-triggers if left to memory
alone — treat the trigger phrases in the description above as real signals,
not just examples.

## Steps

1. **Run the real project verification** — the commands and checks
   `.genesis/PROJECT.md` defines as this project's — if you haven't already
   for the final state of the change. Do not report a result you did not
   actually observe.
2. **Do the adversarial check.** What's the most likely way this breaks in
   actual live use that the verification command wouldn't catch? Check it
   specifically, not generically.
3. **State plainly what's proven, inferred, or still unverified.** A stranger
   reading only this summary should know exactly what to trust and what not
   to. Do not describe the work as "done" or "working" unless it actually
   passed verification — an honest "implemented, not yet run live" is the
   correct report if that's the true state.
4. **Confirm scope before committing.** Check what's actually changed
   (`git status`, `git diff`) against what the session was asked to do.
   Anything unrelated sitting in the working tree stays out of the commit.
5. **Commit only when the user has authorized it**, with a message that
   matches what was actually done — not what was intended, not what's still
   pending. Never publish, deploy, or push as a side effect of this step.
6. **Tell the user, in a few plain sentences:** what changed, what was
   verified and how, what remains open or unverified, and whether anything
   was committed. Report the repository's state from
   `.genesis/bin/genesis-state`, run now, not from memory: whether the work
   is committed — and in which commit — or exists only in the working tree,
   and what else is uncommitted. When the work is submitted for acceptance,
   run `.genesis/bin/genesis-state --against <commit>` with the commit it is
   in (`HEAD` if it is not committed yet) and include its warnings, its
   working-tree fingerprint, and whether that commit holds the reviewed
   content. A later release compares the fingerprint with the working tree,
   to tell whether it changed since review, and with the commit it releases,
   to tell whether the release holds what was reviewed: reviewed changes that
   are not committed are not released, whatever the working tree shows.
7. **Say where the working method got in the way, if it did.** Where Genesis
   or this project's Genesis context materially slowed or misled this
   session — a pointer that led somewhere wrong, a declared command that does
   not exist, guidance that conflicted with itself, a rule that could not
   actually be followed, context that was stale or misleading — name what you
   actually hit, concretely. Only what happened in this session: not a review
   of Genesis, and not a guess at what might go wrong later. Say nothing here
   when nothing got in the way.

## Steering stays with the user

Step 7 surfaces evidence; it does not act on it. Where what you hit looks
like the harness itself should change, say so plainly and ask whether the
user wants to look at it — then stop there.

Do not change Genesis, the project map, project governance, permissions,
constraints, thresholds, skills, or any other control because a problem was
observed. Encountering a problem is not authorization to fix the thing that
caused it. Surfacing the evidence is the whole of the step, and the decision
about whether and how the working method changes is the user's.

Correcting the work this session is doing is a different thing and is
ordinary: re-read a source that turned out to be stale, use the command that
actually exists, follow the rule that actually applies. That is the working
cycle, not a change to the harness.

## Honesty gate

If verification failed, was skipped, or couldn't be run, say so in step 6
without softening it. "Looks right" and "should work" are not verification
outcomes — they are the exact phrasing this gate exists to catch. A confident
summary of an unverified change is worse than an honest incomplete one.
