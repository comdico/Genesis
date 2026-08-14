# Genesis kit

Genesis is a lightweight, git-native working method for production projects
worked on with a coding agent. It is a separate method from BMAD — a project
uses one or the other, never both, and this kit does not manage that choice.

Genesis has **one logical operating model**, not a Claude version and a Codex
version. The working method and the project's own context live in two
tool-neutral files, and each supported agent gets a thin entry point that does
nothing but send it to them.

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

`genesis init` installs or updates the minimum project-local files the
supported agents need, committed with the project itself.

### Canonical, tool-neutral

These two files are the actual content. Everything else in the table below
exists to route an agent to them.

| File | Managed by | Behavior |
|---|---|---|
| `.genesis/GENESIS.md` | kit | The working method itself: the invariants that hold on every task, and the ordinary working cycle. Identical across every project that adopts Genesis, and written for no particular agent. Updated in place when the project's copy is untouched; left alone when it isn't. |
| `.genesis/PROJECT.md` | **project** | Created once, as a skeleton, then never touched again by `genesis init`. This is where the project's own facts go: purpose, key directories, canonical external sources, real verification commands, constraints. Fill it in after the first `genesis init`; keep it current by hand. |

### Agent entry points

Each is a **thin** pointer at the two files above — it never restates their
contents. Genesis owns only its marked block; the rest of each file belongs to
the project.

| File | Agent | Behavior |
|---|---|---|
| `CLAUDE.md` | Claude Code | Created if missing. If it already exists, the Genesis block is **appended** after a blank line and everything else is left exactly as it was, in place. The block uses Claude's `@` import syntax, so both canonical files are loaded automatically at session start. |
| `AGENTS.md` | Codex | Same lifecycle, same markers. Codex has no import syntax, so the block instead instructs it to read both canonical files before acting. Codex loads the root `AGENTS.md` into its developer message automatically. |

Both blocks are delimited by the same markers:

```
<!-- Genesis: managed block start (source: genesis-kit — do not hand-edit this block; run `genesis init` to update it) -->
...
<!-- Genesis: managed block end -->
```

### Skills

**What belongs in core, and what belongs in a skill.** `.genesis/GENESIS.md`
is loaded on every task in the project, so it carries only what genuinely
applies to every task: the invariants (authority, context compaction,
consequence review, real verification, honest reporting, commit discipline)
and the ordinary working cycle. A skill carries an ordered procedure that
belongs to a *particular* moment in the work, and is loaded when that moment
arrives rather than always. `genesis-wrap-up` is the existing example: the
core file states that work is finished only once it has been verified,
scope-reviewed, and honestly reported, and the skill holds the end-of-work
steps that satisfy it. The procedure is written down once, in the skill —
core states the requirement and points at it rather than repeating it.

There is **one canonical skill source per skill** in the kit, under
`install/skills/<name>/`. The per-agent copies are deployment projections of
it, not separately maintained skills — the kit never holds two hand-written
versions of the same skill.

| File | Agent | Behavior |
|---|---|---|
| `.claude/skills/genesis-wrap-up/SKILL.md` | Claude Code | End-of-session verification and reporting discipline. Same update rules as `GENESIS.md`. |
| `.agents/skills/genesis-wrap-up/SKILL.md` | Codex | The same skill, from the same source, installed where Codex looks for project skills. |

Two copies are necessary because the two agents genuinely read different
directories: Codex discovers `.agents/skills/` but not `.claude/skills/`.
Because both copies come from one source, they stay identical in content and
carry the same provenance — and `genesis init` updates both together.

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

### How a managed block is updated

A block lives inside a file the project otherwise owns, so it cannot carry a
provenance header of its own: the block has to stay thin, and stamping it
per-commit would rewrite every project's entry point on every kit commit. Git
already stores every version each block source has ever had, so **that history
is the provenance.** `genesis init` extracts the installed block and compares
its content hash against those versions:

| Installed block | State | What happens |
|---|---|---|
| no markers (or no file) | `MISSING` | The block is created, or appended after a blank line to the existing file. |
| matches the current kit block | `CURRENT` | Nothing happens. |
| matches an older kit version of the block | `UPDATE` | Only the block's lines are replaced; everything outside it is preserved byte for byte. |
| matches no version, and the kit's block has never changed | `LOCAL` | The hand-edit is preserved, untouched. |
| matches no version, and the kit's block has also changed | `CONFLICT` | Nothing is written, here or anywhere else in the run. |
| markers duplicated, unpaired, or out of order | `CONFLICT` | Same: the block's extent isn't decidable, so the file is not touched. |

The `LOCAL`/`CONFLICT` split is the one place the absence of a stamp costs
something. For a hand-edited block, Genesis cannot tell *which* version it
started from. When the kit's block has only ever had one version that question
has only one answer — the kit demonstrably has not changed since install — so
the edit is `LOCAL` and the rest of the run proceeds. Once the kit's block has
more than one version, the install point is genuinely unknowable, and Genesis
treats unknowable provenance the same way it does everywhere else: as a
`CONFLICT`, never a guess.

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

### Adopting Genesis in a project that predates Codex support

A project installed before Codex support existed has `CLAUDE.md` and
`.claude/skills/`, and no `AGENTS.md` or `.agents/skills/`. That is an
**incomplete installation, not drift**: the Codex surfaces are reported
`MISSING`, the Claude ones stay `CURRENT`, and `genesis init` adds what's
missing without touching what was already correct. Re-running `genesis init`
is the whole upgrade.

## Work with Genesis

```bash
claude    # or
codex
```

That's the entire normal workflow after adoption — no bootstrap prompt to
paste, and nothing to remember per agent. Each agent loads its own entry point
at the start of every session in the project, and each entry point leads to
the same `.genesis/GENESIS.md` (the working method) and `.genesis/PROJECT.md`
(this project's own context). By the time you type your first message the
agent already has both — the working cycle, the project's purpose and
boundaries, its real verification commands, and its constraints — plus the
`genesis-wrap-up` skill for closing the session honestly.

Only Claude Code and Codex are supported today. Another agent can still be
pointed at `.genesis/GENESIS.md` and `.genesis/PROJECT.md` by hand — they are
plain, tool-neutral Markdown — but `genesis init` does not manage an entry
point for it.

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

1. In `CLAUDE.md` and `AGENTS.md`, delete only the block between the marker
   comments — the start marker, the end marker, and everything between them:

   ```
   <!-- Genesis: managed block start (source: genesis-kit — do not hand-edit this block; run `genesis init` to update it) -->
   ...
   <!-- Genesis: managed block end -->
   ```

   Leave the rest of each file exactly as it was; only the block was ever
   Genesis's. If removing the block empties the file, delete the file.
2. **Read `.genesis/PROJECT.md` before deleting it.** It's project-owned —
   `genesis init` never overwrote it — and may be the only place some of that
   project context is written down. Move anything worth keeping into
   `CLAUDE.md`, `AGENTS.md`, or another project doc first.
3. Delete the Genesis-managed files:

   ```bash
   rm -rf .genesis .claude/skills/genesis-wrap-up .agents/skills/genesis-wrap-up
   ```

   Leave the rest of `.claude/` and `.agents/` alone — they may hold unrelated
   project settings, skills, or plugin configuration.
4. Commit the result like any other project change.

## The working method

See `install/GENESIS.md` for the actual content installed into a project —
that file, not this README, is the canonical description of the working
cycle. In short: read context, state the intended result (including any
technical choice, stated in the open, before implementing), trace
consequences, implement the smallest coherent change, verify for real, report
honestly what's proven versus inferred versus unverified, and commit only the
intended change when authorized. Closing the work out — final verification,
the adversarial check of likely live failures, scope review, and the honest
end-of-work report — is the `genesis-wrap-up` skill's procedure, which core
requires and points at rather than restating.

What Genesis deliberately leaves out, and why it stays out of the
always-loaded file: no external ticket system or wiki dependency (a project
with Jira, Confluence, or GitHub Issues keeps using them for coordination as
it already does; Genesis neither requires nor manages them); no formal
decision-manifest-and-approval gate, because decisions are stated in the open
as they are made and the commit history is the record; no separate
verification agent or handoff protocol, because whoever did the work runs the
real verification and reports it honestly; and no phase gates, charters, or
status forms. This is maintainer rationale — an agent doing ordinary project
work does not need it loaded into every task.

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
`GENESIS.md`, an entry-point block, or the wrap-up skill, **commit that change
here first** — `genesis init` refuses to install from an uncommitted managed
source, because it could not record provenance a later run can reconstruct.
For blocks the reason is the same in a different form: the kit's Git history
*is* the block's provenance, so an uncommitted block source has none. Once
committed, projects pick up the change the next time someone runs `genesis
init` there: it applies in place for any project that never touched its copy,
and reports `LOCAL` or `CONFLICT` without overwriting anything for one that
did.

A skill is authored once, under `install/skills/<name>/`. Never hand-write a
per-agent copy in the kit — the agent-native copies are produced by
`genesis init`, and a skill edited in only one of them would silently diverge.
Keep skill text tool-neutral for the same reason: one source is deployed to
every supported agent.

### Tests

```bash
tests/run-tests.sh              # everything
tests/run-tests.sh test_name    # one test
```

Plain Bash, no dependencies beyond `git`. Each test builds its own throwaway
kit repository and project repository under a temp directory and runs
`bin/genesis` against them — no test ever reads or writes a real project.
`tests/lib.sh` holds the fixture builders and assertions; `tests/run-tests.sh`
holds the cases and the runner.

**Managed files.** Fresh-install planning, a current installation, an older
pristine installation against a newer kit, local customization, both sides
changed, full-SHA stamping and legacy short-SHA provenance, the conflict
transaction gate (a mixed `CONFLICT` + `UPDATE` fixture that must write
neither file) and the `LOCAL` carve-out that must still apply an unrelated
update, unreachable and absent provenance, dirty and unversioned kit sources,
`PROJECT.md` never being overwritten, and the `--check` exit codes.

**Managed blocks.** All five states across both entry points: creation in a
fresh project, appending to a project-owned `AGENTS.md` whose original bytes
must survive verbatim, repeated `init` never duplicating a block, a pristine
older block updating in place while content on *both sides* of it stays byte
for byte identical, a hand-edited block left untouched, a hand-edited block
against a changed kit becoming a `CONFLICT`, duplicate and unpaired markers
failing safely, an uncommitted block source blocking the run, and Claude's `@`
imports remaining intact.

**Skills.** Both agent copies created from the one canonical source with
matching content and provenance, a pre-Codex project reported `MISSING` rather
than drifted and upgraded without disturbing its Claude side, a kit update
applying to both pristine copies, customization of one copy preserved without
affecting the other, a conflict in one copy still stopping every write, and a
guard that the canonical skill text names neither agent.
