# Genesis kit

Genesis is a lightweight, git-native working method for production projects
with Claude. It is a separate method from BMAD — a project uses one or the
other, never both, and this kit does not manage that choice.

## Install or update the command

```bash
mkdir -p ~/.local/bin
cp bin/genesis ~/.local/bin/genesis
chmod +x ~/.local/bin/genesis
```

`genesis` only resolves by name if `~/.local/bin` is on your `PATH`. Check:

```bash
command -v genesis
```

If that prints nothing, add it to your shell's startup file — for zsh (the
default on current macOS):

```bash
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc
```

(bash: append to `~/.bashrc` or `~/.bash_profile` instead, then `source` that
file.) Run `command -v genesis` again to confirm it now resolves.

Run the `cp`/`chmod` step again any time `bin/genesis` changes in this repo —
there is no separate updater; re-copying is the update.

## Adopt Genesis in a project

```bash
cd /path/to/project
genesis init
```

`genesis init` installs or updates the minimum project-local files Claude
needs, committed with the project itself:

| File | Managed by | Behavior |
|---|---|---|
| `CLAUDE.md` | kit (one block only) | Created if missing. If it already exists, a small block is **appended**, marked by `<!-- Genesis: managed block start -->` / `end` comments — everything else in the file is left exactly as it was, in place. |
| `.genesis/GENESIS.md` | kit | The working method itself: the eight-step cycle and what it deliberately leaves out. Identical across every project that adopts Genesis. |
| `.claude/skills/genesis-wrap-up/SKILL.md` | kit | The one skill in this kit — end-of-session verification and reporting discipline. |
| `.genesis/PROJECT.md` | **project** | Created once, as a skeleton, then never touched again by `genesis init`. This is where the project's own facts go: purpose, key directories, canonical external sources, real verification commands, constraints. Fill it in after the first `genesis init`; keep it current by hand. |

**Conflicts are never silently resolved.** If a kit-managed file
(`.genesis/GENESIS.md` or the skill file) has been hand-edited and no longer
matches what the kit would install, `genesis init` reports it as a conflict,
leaves it untouched, and exits with a nonzero status — it never guesses which
version to keep. `.genesis/PROJECT.md` is project-owned outright and is never
touched after its first creation, conflict or not.

**Re-running `genesis init` is always safe.** Nothing already committed is
silently overwritten; unchanged kit-managed files are refreshed (their
provenance header updated); customized ones are left alone and reported.

**Version identification.** Every kit-managed file starts with a provenance
header naming the exact kit commit it came from, for example:

```
<!-- Genesis kit source: commit 8b096ae, installed 2026-07-31 -->
```

Check installed state — current, missing, or drifted — without writing
anything:

```bash
genesis init --check
```

`genesis` reads the kit from `~/Documents/_Projects/Genesis/genesis-kit` by
default; set `GENESIS_KIT_HOME` to point elsewhere. Once installed, a project
keeps working even if the kit repository is later unavailable — every
installed file is a real copy, never a link back to it.

## Work with Genesis

```bash
claude
```

That's the entire normal workflow after adoption — no bootstrap prompt to
paste. Claude Code loads `CLAUDE.md` automatically at the start of every
session in the project; its managed block imports `.genesis/GENESIS.md` (the
working method) and `.genesis/PROJECT.md` (this project's own context) the
same way. By the time you type your first message, Claude already has both —
the working cycle, the project's purpose and boundaries, its real
verification commands, and its constraints.

## Genesis and BMAD

- Genesis is a separate project-working method from BMAD.
- `genesis init` never installs, wraps, invokes, or modifies anything
  BMAD-related. It only ever touches the files listed above, inside the
  project it's targeting.
- A project may use Genesis, BMAD, or neither — that choice is made per
  project and is not managed by this kit.
- **Grainpress (`grainpress-theme`) is currently the first, and so far only,
  Genesis pilot.** Outpatient Now runs a separate, full BMad-Method install
  unrelated to this kit.

## Remove Genesis safely

There's no uninstall command — removal is a few manual edits, kept manual on
purpose since `.genesis/PROJECT.md` may hold real project knowledge worth
keeping even after you stop using the working cycle.

1. Open `CLAUDE.md` and delete only the block between the marker comments:

   ```
   <!-- Genesis: managed block start (source: genesis-kit — do not hand-edit this block; run `genesis init` to update it) -->
   Always read @.genesis/GENESIS.md and @.genesis/PROJECT.md before doing any work in this project.
   <!-- Genesis: managed block end -->
   ```

   Leave the rest of `CLAUDE.md` exactly as it was.
2. **Read `.genesis/PROJECT.md` before deleting it.** It's project-owned —
   `genesis init` never overwrote it — and may be the only place some of that
   project context is written down. Move anything worth keeping into
   `CLAUDE.md` or another project doc first.
3. Delete the Genesis-managed files:

   ```bash
   rm -rf .genesis .claude/skills/genesis-wrap-up
   ```

   Leave the rest of `.claude/` alone — it may hold unrelated project
   settings or skills.
4. Commit the result like any other project change.

## The working method

See `install/GENESIS.md` for the actual content installed into a project —
that file, not this README, is the canonical description of the working
cycle. In short: read context, state the intended result (including any
technical choice, stated in the open, before implementing), trace
consequences, implement the smallest coherent change, verify for real,
adversarially check likely failure modes, report honestly what's proven
versus inferred versus unverified, and commit only the intended change when
authorized. No tickets, no external wiki, no separate approval gate, no
verification hand-off to another agent, no charters or status forms.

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
