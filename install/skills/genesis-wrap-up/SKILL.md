---
name: genesis-wrap-up
description: End-of-session discipline for a Genesis-adopted project. Use this before ending ANY working session in this project — after completing work, after a failed or partial attempt, and whenever the user says they're done, signs off, says "wrapping up", "that's everything", "let's stop here", or similar. A session is not properly finished until this has run, even if the honest answer is "incomplete, stopped at X".
---
<!-- Genesis kit source: GENESIS_SOURCE_PLACEHOLDER -->

# Genesis wrap-up

Purpose: close a session honestly, so the next session (or the next person
reading the commit log) knows exactly what happened and can trust it. This is
the one step in the Genesis working cycle (see `.genesis/GENESIS.md`) that
under-triggers if left to memory alone — treat the trigger phrases in the
description above as real signals, not just examples.

## Steps

1. **Run the real project verification** from `.genesis/PROJECT.md`'s
   verification commands, if you haven't already for the final state of the
   change. Do not report a result you did not actually observe.
2. **Do the adversarial check.** What's the most likely way this breaks in
   actual live use that the verification command wouldn't catch? Check it
   specifically, not generically.
3. **State plainly what's proven, inferred, or still unverified.** A stranger
   reading only this summary should know exactly what to trust and what not
   to. Do not describe the session as "done" or "working" unless it actually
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
   was committed.

## Honesty gate

If verification failed, was skipped, or couldn't be run, say so in step 6
without softening it. "Looks right" and "should work" are not verification
outcomes — they are the exact phrasing this gate exists to catch. A confident
summary of an unverified change is worse than an honest incomplete one.
