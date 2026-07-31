# Genesis kit

Genesis is a lightweight, git-native working method for production projects
with Claude. It is a separate method from BMAD — a project uses one or the
other, never both, and this kit does not manage that choice.

## Install or update the command

```bash
cp bin/genesis ~/.local/bin/genesis
chmod +x ~/.local/bin/genesis
```

Run that again any time `bin/genesis` changes in this repo — there is no
separate updater; re-copying is the update. `~/.local/bin` must be on your
`PATH` (it already is if `claude` itself resolves from your normal shell).

## Adopt Genesis in a project

```bash
cd /path/to/project
genesis init
claude
```

`genesis init` installs or updates the minimum project-local files Claude
needs, committed with the project itself:

- `CLAUDE.md` at the project root — created if missing, or updated with a
  small, clearly marked block appended to whatever is already there. Existing
  content is never removed or reordered.
- `.genesis/GENESIS.md` — the Genesis working method itself: the eight-step
  working cycle and what it deliberately leaves out. Identical across every
  project that adopts Genesis.
- `.genesis/PROJECT.md` — created once, as a skeleton, then left alone by
  every future `genesis init` run. This is where the project's own facts go:
  purpose, key directories, canonical external sources, real verification
  commands, constraints. Fill it in after the first `genesis init`; keep it
  current by hand.
- `.claude/skills/genesis-wrap-up/SKILL.md` — the one skill in this kit,
  triggered by end-of-session language ("done", "wrapping up", and similar).
  It runs the verification/reporting/commit half of the working cycle.

Because `CLAUDE.md` is loaded automatically at the start of every Claude Code
session, and it in turn imports `.genesis/GENESIS.md` and
`.genesis/PROJECT.md`, **launching `claude` from an adopted project is
enough** — there is no bootstrap prompt to paste.

Run `genesis init` again any time to check for kit updates. It is always
safe to re-run:

- Nothing already committed is silently overwritten.
- If an installed file (`.genesis/GENESIS.md` or the skill file) has been
  hand-edited and no longer matches the kit, `genesis init` reports it as a
  conflict and leaves it untouched rather than guessing which version to
  keep.
- `.genesis/PROJECT.md` is never touched after its first creation — it is
  the project's own file.

Check installed state without writing anything:

```bash
genesis init --check
```

`genesis` reads the kit from `~/Documents/_Projects/Genesis/genesis-kit` by
default; set `GENESIS_KIT_HOME` to point elsewhere. A project that has
already run `genesis init` keeps working even if the kit repository is later
unavailable — the installed files are real copies, not links back to it.

## The working method

See `install/GENESIS.md` for the actual content installed into a project —
that file, not this README, is the canonical description of the working
cycle. In short: read context, state the intended result (including any
technical choice, stated in the open, before implementing), trace
consequences, implement the smallest coherent change, verify for real,
adversarially check likely failure modes, report honestly what's proven
versus inferred versus unverified, and commit only the intended change when
authorized. No tickets, no external wiki, no separate approval gate, no
verification hand-off to another agent.

## `legacy/`

The original Genesis design — a five-skill loop (`orient` → `decide` →
`work` → `verify-handoff` → `record`) built around Confluence as external
memory, Jira as the ticket system, and a separate Codex-mini agent verifying
work through Jira comments — is preserved under `legacy/`, not deleted. It
was fully drafted but never actually installed anywhere. See
`legacy/README.md` for what it is, why it moved, and which of its ideas
carried forward into the current model. `genesis init` does not install from
`legacy/`; adopt it by hand if a project genuinely has that heavier
infrastructure (a real Jira ticket flow, a live Confluence space, a
configured low-cost tester agent) already in place and wants that discipline.

## Maintaining the kit

The source of truth for `install/` is this repo. When you improve
`GENESIS.md` or the wrap-up skill, projects pick up the change the next time
someone runs `genesis init` there — it will either apply cleanly or report a
conflict if that project customized its copy.
