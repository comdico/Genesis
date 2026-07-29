# Genesis kit — repo-side process files

Companion to the Genesis Confluence space (GEN):
https://comdico.atlassian.net/wiki/spaces/GEN/

## Install (per project repo)

1. Copy `.claude/` into the repo root. Claude Code auto-discovers the skills.
2. Copy `CLAUDE.md` into the repo root and fill in every `[BRACKETED]` value —
   especially the Confluence cloud ID and page IDs (create the project's
   Current State and Locked Decision Log pages first by copying them from the
   GEN space; the page ID is in each page's URL).
3. Give `codex-tester-prompt.md` to your Codex mini agent as its standing
   instructions (it is not a Claude Code skill).

## The loop

orient → decide → work → verify-handoff → record

- orient: start of every session, loads Confluence/Jira state
- decide: decision manifest approved before any code (the no-user-stories gate)
- work: implementation rules; scope = change spec
- verify-handoff: writes the brief, hands ticket to Codex mini
- record: rewrites Current State; session isn't over until this runs

## Maintaining the process

The source of truth for these skill files is the repo. When you improve one,
also update the human-readable mirror in the GEN space so the playbook and the
skills never disagree. Process improvements go to GEN and to this kit — never
only into one project.

## Notes

That's the full kit. Inside: CLAUDE.md (the constitution template — fill in the bracketed cloud ID, page IDs, and Jira key per project), the five skills under .claude/skills/ (orient, decide, work, verify-handoff, record), codex-tester-prompt.md (the standing instructions for your Codex mini agent — it's deliberately not a Claude Code skill, since it runs on the other side), and a README with install steps.

A few design choices baked in that you should know about. The skill descriptions are written "pushy" on purpose — orient triggers even on "continue where we left off," and record triggers on "I'm done" or "wrapping up" — because under-triggering is the common failure mode, and your whole system depends on those two running every session. The decide skill contains the interrupt rule as its own named section, since that mid-work moment is exactly where debt was getting buried. And the tester prompt includes a COULD NOT RUN verdict with an explicit "don't improvise a workaround" rule — that's what turns a confused mini-model from a false-positive machine into a brief-quality detector, per the verify-handoff skill's closing rule: an unrunnable brief is the builder's defect, not the tester's.

Your system is now codified end to end: the Genesis space holds the eight-phase playbook and templates for starting projects, and this kit holds the session loop for running them. When you install it into the two site repos and run your first orient → record cycle, you'll find the rough edges fast — bring them back here or fold fixes into GEN and the kit together, per the README's rule that process improvements never live in only one place.
