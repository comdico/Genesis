# Genesis kit

Genesis is a lightweight, git-native working method for production projects
with Claude. It is a separate method from BMAD — a project uses one or the
other, never both, and this kit does not manage that choice.

## Interface principle

**Genesis is infrastructure, not a destination.**

Genesis should make a project understandable and operable from the tools
people already use rather than require a separate Genesis interface. Editors
should be able to work naturally in systems such as Obsidian; developers and
agents in VS Code or the terminal; and higher-level planning, research, and
coordination through conversational interfaces.

Genesis provides the common project grammar, context, rules, and capabilities
beneath those surfaces. It should connect them without trying to replace them.

New Genesis features should therefore be judged partly by whether they make
existing workflows more coherent and portable. A feature that requires users
to leave their normal working environment simply to "use Genesis" should face
a high bar.

Skills follow the same principle: they extend what an agent can do within the
user's existing working environment rather than becoming a separate Genesis
workflow.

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
| `.genesis/GENESIS.md` | kit | The working method itself: the eight-step cycle and what it deliberately leaves out. Identical across every project that adopts Genesis. Updated in place when the project's copy is untouched; left alone when it isn't. |
| `.claude/skills/genesis-wrap-up/SKILL.md` | kit | The one skill in this kit — end-of-session verification and reporting discipline. Same update rules as `GENESIS.md`. |
| `.genesis/PROJECT.md` | **project** | Created once, as a skeleton, then never touched again by `genesis init`. This is where the project's own facts go: purpose, key directories, canonical external sources, real verification commands, constraints. Fill it in after the first `genesis init`; keep it current by hand. |

### How a kit-managed file is updated

A kit improvement should reach the projects that never touched their copy,
without ever overwriting a project that did. `genesis init` decides that by
comparing three versions of each kit-managed file: the **installed** copy,
the **current kit** source, and the **original** — the kit source as it was
at the exact commit the installed copy's provenance header records.

If the installed copy already matches the current kit, the file is `CURRENT`
and nothing happens — no comparison against the original is even needed.
Otherwise:

| Installed vs. original | Kit vs. original | State | What happens |
|---|---|---|---|
| unchanged | changed | `UPDATE` | The kit change is applied in place and re-stamped. |
| changed | unchanged | `LOCAL` | The local customization is preserved, untouched. |
| changed | changed | `CONFLICT` | Nothing is written, here or anywhere else in the run. Genesis never merges or picks a side. |
| original cannot be reconstructed | — | `CONFLICT` | Same: nothing is written. Unknown provenance is never guessed. |

"Cannot be reconstructed" covers every case where the original is not
recoverable with certainty: the file carries no provenance header, the
recorded commit is not in the kit repository (rebuilt or re-cloned history),
the commit is ambiguous, or that commit did not contain the file. All of them
fail toward *leave it alone*.

**Conflicts are never silently resolved.** A `LOCAL` or `CONFLICT` file is
reported, left byte-for-byte as it was, and makes the run exit nonzero.
`.genesis/PROJECT.md` is project-owned outright and is never touched after its
first creation, whatever state anything else is in.

**One invocation is one transaction.** A `CONFLICT` in any kit-managed file
stops the entire run: nothing is written, including files the plan listed as
`MISSING` or `UPDATE` that would have been perfectly safe on their own. A
project left half-updated around an unresolved file is harder to reason about
than one left entirely alone — resolve the conflict, then re-run to apply the
rest. `BLOCKED` stops everything for the same reason.

`LOCAL` is deliberately *not* a stopper. A locally customized file whose kit
source has not changed since it was installed says nothing about the other
managed files, so safe updates to them still apply — the run just exits `3` to
report the drift.

**Re-running `genesis init` is always safe.** An installation that already
matches the kit produces no file writes at all — not even a refreshed
provenance header — so re-running it leaves a clean working tree.

**Version identification.** Every kit-managed file carries a provenance
header naming the exact kit commit it came from, as a full SHA:

```
<!-- Genesis kit source: commit 8b096ae6108d1c72baa54571dbe19419c4d39bcb, installed 2026-07-31 -->
```

The full SHA is deliberate: an abbreviation is only unique until the kit grows
the commit that collides with it, and provenance has to stay reconstructable
for the life of the installed file. Abbreviated SHAs written by earlier
versions of `genesis` are still read and resolved, as long as they still
resolve to exactly one commit — an ambiguous one is a `CONFLICT` like any
other unreconstructable provenance, never a guess at which commit was meant.

That header is what makes the three-way comparison above possible, so it is
only ever written when it is true: `genesis init` stamps a file with a commit
**only if the kit's copy of that file is identical to that commit's version
of it.** If a managed source under `install/` has uncommitted changes, or the
kit is not a Git repository at all, no honest provenance can be recorded —
`genesis init` refuses to install or update anything and exits 6 rather than
stamp a commit whose content the file does not match. Commit the kit change
first, then install. (An uncommitted change to an unrelated file, such as this
README, does not block anything: only the managed sources are checked.)

### Checking installed state

```bash
genesis init --check
```

`--check` writes nothing and reports the state as found; without it, the same
codes report the state after applying whatever was safe. When several files
are in different states, the highest-precedence one wins, in this order:

| Exit | State | Meaning |
|---|---|---|
| `6` | `BLOCKED` | The kit's managed sources are uncommitted or unversioned. Nothing can be installed from it until that is fixed, and nothing is written. |
| `3` | `DRIFT` | At least one kit-managed file is `LOCAL` or `CONFLICT`. Nothing was overwritten; a human has to resolve it. A `CONFLICT` additionally stops every other write in that run; a `LOCAL` on its own does not. |
| `5` | `MISSING` | Genesis is not installed here, or the installation is incomplete. |
| `4` | `UPDATE` | A safe kit update is available for at least one file, and nothing is drifted. |
| `0` | `CURRENT` | The installation matches the current kit — or, without `--check`, the run applied everything successfully. |
| `1` | `ERROR` | Usage or environment error: no kit at `GENESIS_KIT_HOME`, or the target is not inside a Git repository. |

Exit `3` deliberately covers both `LOCAL` and `CONFLICT`: in each case a
kit-managed file no longer tracks the kit and someone has to decide what to
do about it.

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
`GENESIS.md` or the wrap-up skill, **commit that change here first** —
`genesis init` refuses to install from an uncommitted managed source, because
it could not record provenance a later run can reconstruct. Once committed,
projects pick up the change the next time someone runs `genesis init` there:
it applies in place for any project that never touched its copy, and reports
`LOCAL` or `CONFLICT` without overwriting anything for one that did.

### Tests

```bash
tests/run-tests.sh              # everything
tests/run-tests.sh test_name    # one test
```

Plain Bash, no dependencies beyond `git`. Each test builds its own throwaway
kit repository and project repository under a temp directory and runs
`bin/genesis` against them — no test ever reads or writes a real project.
`tests/lib.sh` holds the fixture builders and assertions; `tests/run-tests.sh`
holds the cases and the runner. The suite covers fresh-install planning, a
current installation, an older pristine installation against a newer kit,
local customization, both sides changed, full-SHA stamping and legacy
short-SHA provenance, the conflict transaction gate (a mixed `CONFLICT` +
`UPDATE` fixture that must write neither file) and the `LOCAL` carve-out that
must still apply an unrelated update, unreachable and absent provenance, dirty
and unversioned kit sources, `CLAUDE.md` block appending, `PROJECT.md` never
being overwritten, and the `--check` exit codes.
