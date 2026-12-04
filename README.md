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
there is no separate updater; re-copying is the update. The installed command
is also the [Claude Code hook](#claude-code-hooks) entry point, so re-copying
updates that too.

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
| `.genesis/PROJECT.md` | **project** | Created once, from a template, then never touched again by `genesis init`. The project's own map of itself: purpose, scope and boundaries, architecture, real commands, constraints, the outside authorities and dependencies it answers to, and the rules that apply only here. Fill it in after the first `genesis init`; keep it current by hand. See [The project map](#the-project-map-genesisprojectmd). |

### The project map (`.genesis/PROJECT.md`)

`.genesis/PROJECT.md` is **the project's map of itself**: what it is, where
its boundaries run, which commands actually work, what it depends on, and
which outside sources are authoritative for parts of it. An agent reads it to
orient itself, then follows its pointers to the live sources that carry the
detail. It is a map, not a second project database — it should be short enough
that keeping it true is easy.

**It is not a project tracker.** Genesis does not track work, and nothing in
the kit reads, aggregates, or reports on this file. There is deliberately no
current-workstream, current-status, sprint, task-list, or percent-complete
field: that is live state, and live state belongs in Git, in an issue tracker,
or in the working session — each of which stays current by itself, which a
hand-maintained line in a Markdown file does not. A stale status line in a
file an agent is told to trust is worse than no status line at all.

| Section | Holds |
|---|---|
| Purpose | What the project is and what it exists to produce. |
| Scope and boundaries | What is this project's responsibility and what explicitly is not — including adjacent systems that concern the same product but are not this project's to change. |
| Architecture | The structural components and the boundaries between them, pointing at deeper architecture sources instead of reproducing them. |
| Important paths | Only what someone needs to get oriented — not a directory listing. |
| Commands | The real start, build, test, and lint commands this project has today. |
| Verification | What actually proves a change works, where that is more than "the commands passed". |
| Constraints and conventions | Stable project-specific rules a change must not violate. |
| External authorities | Sources authoritative for part of the project but owned elsewhere. |
| External dependencies and adjacent systems | Systems the project depends on or interacts with but does not govern. |
| Project-local operating rules | Durable rules about how work is done *in this project*. |
| Git and workflow conventions | Repository conventions that genuinely differ from ordinary practice. |

Sections that do not apply should be **deleted**, not left with their prompt
text in place. Every authoring prompt in a fresh copy is an italic paragraph
on its own line, so `grep -n '^_' .genesis/PROJECT.md` lists whatever is still
unfilled.

`genesis init` counts the same thing and reports it beside the file's state:

```
.genesis/PROJECT.md   -> CURRENT (project-owned; 14 possible unfilled authoring prompts detected)
```

That is **information, not a verdict**. The state stays `CURRENT`, the exit
code is unaffected, and nothing edits the file — a map is the project's to
write, and Genesis is in no position to judge whether one is finished. The
word "possible" is doing real work: leftover prompts are evidence a section
was never filled in, and their absence is no evidence that the map is
accurate or current. Both remain a human's call.

#### Authorities versus dependencies

Both name something outside the repository, but they answer different
questions, and an agent acts differently on each:

- An **authority** decides something. Its content or its decisions govern part
  of this project, and the project points at it rather than copying it — a
  design file that defines the components, a content workspace that holds the
  canonical copy, a written specification, an external API's documentation.
  The instruction it implies is *go and read it before deciding*.
- A **dependency** is something the project relies on, deploys to, or
  exchanges data with but does not govern — a hosting platform, an external
  service, another repository. The instruction it implies is *do not assume
  you may change it, and check what it expects of you*.

A system can be both, in different roles; the point is to name the role, not
to sort systems into one bucket. The distinction matters most where a shared
name or a shared directory suggests ownership that does not exist. Grainpress
is the concrete case: the editorial workspace holding the canonical
manuscripts is an *authority* for `grainpress-theme`, and Ghost is a
*dependency* it renders and publishes to. Neither is a parent of the theme
repository, and neither is Genesis-managed. Recording each by its role is what
keeps a session working on the theme from wandering into the content, or the
other way round.

#### Project-local rules versus Genesis-wide rules

`.genesis/GENESIS.md` carries what holds in *every* Genesis project. The
project map's **Project-local operating rules** carries what holds only here:
a change that requires independent review, sources that must be read rather
than summarized, a local permission boundary, a project-specific review
convention. Keeping local rules out of `GENESIS.md` is also mechanical, not
just tidy — editing the project's copy of the working method makes it `LOCAL`,
and a `LOCAL` file stops receiving kit improvements. The reverse holds too:
restating the Genesis method inside `PROJECT.md` only creates a second copy to
keep in sync, and it is already loaded.

#### Why Genesis never overwrites it

`genesis init` writes `.genesis/PROJECT.md` exactly once — when it is not
there — and never touches it again: no update, no merge, no re-stamp, however
far the kit's template moves afterwards. Kit-managed files can be updated in
place because Genesis can prove what the project started from, using the
provenance header described below. `PROJECT.md` deliberately carries no such
header, because it is not a copy of anything the kit owns. It is original
project knowledge that only the project can write, and the only safe thing to
do with original content whose history you cannot reconstruct is leave it
alone.

#### Reviewing PROJECT.md when the template improves

An improved template reaches new projects only. Existing projects keep exactly
what they have, by design — migrating is a deliberate human edit, worth doing
when a project's map has been improvising a home for something the template
now names. There is no migration command and there should not be one:
rewriting a file whose content only the project can author is precisely what
Genesis refuses to do everywhere else.

To migrate, read `install/PROJECT.md.template` alongside the project's copy
and work through it:

1. **Delete live state.** Current workstream, current status, sprint, task
   list, percent complete. Read each one before deleting it: anything durable
   in there is usually a scope boundary in disguise ("X is a separate, later
   workstream — do not build it as a side effect of unrelated work"), and that
   belongs under Scope and boundaries. The rest is Git's job.
2. **Split the external sources list** into External authorities and External
   dependencies and adjacent systems, naming the role each plays. A system
   that plays both roles goes in both places.
3. **Give boundaries a real home.** Any hand-built section explaining what
   this project is *not* responsible for moves to Scope and boundaries.
4. **Separate Commands from Verification.** The commands go in the list; what
   proves a change actually works, where that is more than the commands
   passing, goes in Verification.
5. **Move operating rules out of Constraints** into Project-local operating
   rules — review requirements, reading requirements, permission boundaries.
   Constraints keeps the things a change must not violate.
6. **Prune the paths list** to what genuinely orients someone, and delete any
   reproduction of the directory tree.
7. **Drop what Git already answers** — the current branch, the state of the
   working tree — and keep the durable conventions, like a commit message
   convention.
8. **Add Architecture** if the project has structural boundaries worth naming,
   pointing at the deeper sources rather than restating them.
9. Commit it as an ordinary project change. `genesis init` neither helps nor
   interferes; the file is the project's throughout.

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

Those are the skills Genesis **owns**. A project may also adopt a skill
created outside Genesis; that is a different lifecycle, and an entirely
project-owned one — see [Third-party skills](#third-party-skills).

### Repository state check and Git hooks

Agents and people alike lose track of what the working tree holds: which
branch is checked out, what is uncommitted, and whether that matches what was
released. Anything that serves the working tree directly — a local preview, a
staging site — shows that state, not a commit, and a release ships commits.
Genesis installs one read-only check for this and runs it at the moments it
matters. Everything here **warns; nothing blocks.**

| File | Behavior |
|---|---|
| `.genesis/bin/genesis-state` | The read-only state check. Same update rules as `GENESIS.md`, stamped in a `#` comment, installed executable. |
| `<hooks dir>/post-checkout`, `post-merge`, `post-commit`, `pre-push` | Short Git hooks that run the check and print any warning. Each always exits 0. |

`genesis-state` never writes the working tree, the index, branches, the stash
or remote refs, and never fetches. The *released revision* is the remote's
default branch (`origin/HEAD`, for example `origin/main`); `--release-ref`
overrides it, and without one the release comparisons are skipped.

```bash
.genesis/bin/genesis-state                    # branch, uncommitted work, vs released
.genesis/bin/genesis-state --against <commit> # acceptance report
.genesis/bin/genesis-state --fingerprint      # working-tree fingerprint only
.genesis/bin/genesis-state --fingerprint <commit> # a commit's fingerprint
```

`--against <commit>` compares the current working tree — wherever it is
served — with the commit submitted for acceptance: files the commit changes
whose working-tree version differs (the working-tree version is not the
version committed), other changes the working tree serves that the
commit does not contain, commits added after it, and whether `HEAD` contains
it at all. It ends with a **working-tree fingerprint**: a hash of exactly what
the working tree serves — every file's path, content and Git mode, so the
executable bit counts — independent of where the line between committed and
uncommitted falls, so committing reviewed changes does not change it: a commit
holding exactly that content has the same fingerprint
(`--fingerprint <commit>`).

Matching the working tree and being committed are different facts, and the
report states both: the current working tree's fingerprint, and whether the
commit holds that content (`Committed content: … holds exactly the current
working tree's content`, or a `WARNING` that it does not). The report compares
with the working tree as it is now; only a comparison with the acceptance
fingerprint says anything about what was reviewed. A
release script compares the fingerprint with the working tree, to tell whether
it changed since review, and with the commit it releases, to tell whether the
release holds what was reviewed; reviewed changes that were never committed
are not released, however well the working tree matches. Nothing is stored;
the fingerprint travels in the acceptance report.

The hooks warn when:

- a branch checkout or merge leaves `HEAD` without the released revision —
  naming the files now older than the release, with the catch-up command on
  the last line;
- a commit leaves uncommitted changes behind;
- a push to the release branch leaves working-tree changes unreleased.

`GENESIS_QUIET=1` silences the hooks, for scripts that report for themselves.

A branch from before the project committed `.genesis/bin/genesis-state` has
none in its tree, so checking it out removes the project's copy — on exactly
the stale branches the warnings exist for. The hooks then fall back to the
installed `genesis` command (on `PATH`, else `$HOME/.local/bin/genesis`), whose
`genesis hook git <event>` runs the kit's own copy from `GENESIS_KIT_HOME`.
With neither the command nor the kit available they say so —
`genesis: the state check is unavailable …; branch state was not checked` —
where the check would have spoken, rather than staying silent as if the branch
were fine. The Git command is unaffected either way.

Git does not version its hooks directory, so the hooks are installed per
clone (the path comes from `git rev-parse --git-path hooks`, which respects
`core.hooksPath`). A hook Genesis did not install is never overwritten: it is
reported `FOREIGN` and left byte-for-byte as it was. That is the intended
outcome, not drift: it does not stop the run or change the exit code. Every
run lists such hooks under `Preserved:`, because the Genesis warning for that
event is not active in that clone. Git's `.sample` files are ignored.

### Claude Code hooks

Claude Code loads a project's `.claude/settings.json` only from the directory
a session starts in, and a session often starts outside the repository it
works on — a parent workspace, another project — and reaches it with `cd` or
`git -C`. So the Claude hooks are registered **once per machine**, in
`~/.claude/settings.json`, and the repository is found from each command:

```json
{
  "hooks": {
    "SessionStart": [
      { "hooks": [ { "type": "command", "command": "\"$HOME/.local/bin/genesis\" hook claude", "timeout": 15 } ] }
    ],
    "PostToolUse": [
      { "matcher": "Bash", "hooks": [ { "type": "command", "command": "\"$HOME/.local/bin/genesis\" hook claude", "timeout": 15 } ] }
    ]
  }
}
```

Add those entries alongside any hooks already there; they replace nothing.
`genesis hook claude` reads the hook's JSON on stdin (it needs `jq`) and:

- after a Bash command that runs `git switch`, `checkout`, `merge`, `pull`,
  `rebase`, `reset`, `stash`, `commit` or `push`, finds the repository from the
  command's `cd <dir>` or `git -C <dir>` (or the session's directory when the
  command names none), and runs that project's own installed
  `.genesis/bin/genesis-state` — or the kit's copy, when a checkout has
  removed the project's;
- at session start, does the same for the session's own directory;
- does nothing at all outside a Genesis project — one whose Git hooks carry
  the Genesis stamp, which no checkout removes, or whose working tree has the
  state check — prints nothing when there is nothing to say, says so when a
  Genesis project's state check cannot be found anywhere, and always exits 0.

Its warnings arrive as context the agent cannot pipe away, which the Git hooks'
printed output can be (`> /dev/null`). `genesis init` reports, for information
only, whether the entry is registered; it never edits machine settings.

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
| `3` | `DRIFT` | At least one kit-managed file is `LOCAL` or `CONFLICT`. Nothing was overwritten; a human has to resolve it. A `CONFLICT` additionally stops every other write in that run; a `LOCAL` on its own does not. A `FOREIGN` hook is not drift: it is listed under `Preserved:` and leaves the exit code alone. |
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

## Parent and child projects

A **parent** is an ordinary Genesis project whose subject happens to be
coordinating other projects. It is not a mode, a project type, or a separate
install: there is no `genesis init --parent`, no dashboard, no service, and no
database. Being a parent means one extra file exists.

Two optional, project-owned files carry the whole model. Neither is created by
`genesis init`, neither ships as a template, and both are absent from an
ordinary project — their absence always means "no relationship", never "not
filled in yet".

| File | In | Holds |
|---|---|---|
| `.genesis/CHILDREN.md` | a parent | its own project id, and one block per registered child: `id` and `path` |
| `.genesis/PARENT.md` | a child | its own project id, and the one parent it consents to: `parent_id` and `parent_path` |

Both are plain Markdown. Prose outside the fenced blocks is yours; the fenced
blocks carry `key: value` records:

````markdown
# Child projects

```
project_id: acme-portfolio
```

```
id:   web-client
path: ../web-client
```
````

### Registration is mutual, and identity is an id

**A relationship exists only when both files declare it and the project ids
they record agree.** Either half alone does nothing:

- a parent that lists a project which has not consented has not acquired a
  child — otherwise any directory could conscript any repository;
- a child that names a parent which does not list it has not joined one.

The **`path` is a hint for finding the other side; the `id` is the identity.**
That is what makes a stale locator fail loudly instead of quietly attaching to
whatever now sits at that path.

**Nothing is ever inferred.** Not from directory nesting, not from path
spelling, not from a repository's name, not from shared terminology, and never
from scanning the filesystem. A Genesis project inside another Genesis
project's directory is simply two unrelated projects. The only inputs to
resolution are those two files and the locators they record — no third file
and no outside system is consulted.

### Link states

Every `genesis init` run reports each declared link, in both directions:

| State | Means |
|---|---|
| `LINKED` | Both halves declare it and the ids agree. |
| `UNCONFIRMED` | Only one side declares it, or the far side names someone else. Inert, and reported at both ends. |
| `BROKEN` | The declared path is not a Genesis project. Never repaired by searching for where the project went. |
| `MISMATCH` | That path holds a Genesis project with a different id — the silent-redirect case, caught. |
| `UNAVAILABLE` | The path cannot be read right now. Held distinct from `BROKEN`: an unreadable project is not an absent one. |

Reporting is read-only and **never affects the exit code**. A relationship
between projects is not a condition of installing the kit, so the codes in
[Checking installed state](#checking-installed-state) keep meaning exactly
what they meant before.

```bash
genesis init --check     # report installed state and every declared link
```

### Nothing is inherited

**No rule, command, constraint, authority, or skill crosses a link.** A
child's `.genesis/PROJECT.md` remains the whole of its own context, and a
session in a child never loads a parent's. Knowing a parent exists tells an
agent where it is — that is topology, not policy.

A child has at most one parent. Shared constraints, shared skills, and any
opt-in mechanism are deliberately **not** part of this version; a child that
tries to accept something is told plainly that nothing is on offer, rather
than silently receiving nothing.

### No status tracking

Registration records topology only. There is no status, priority, phase,
progress, focus, or next-action field, and one written into a link file is
refused rather than stored — the same decision, for the same reason, as
[the project map's](#the-project-map-genesisprojectmd) absent live-state
fields. **Registration is the only status:** a project a parent coordinates is
registered, and one it does not, is not.

A parent that needs to know what is actually happening in a child follows its
pointers to the systems that hold live work, which stay current by themselves.

### Moving from a parent into a child

The parent's registry says where a child is, not what is true inside it — the
same relationship `.genesis/PROJECT.md` has to the sources it points at. So an
agent working from a parent:

1. resolves the link explicitly, and stops if it is not `LINKED`;
2. goes to the child and reads **that project's own** `.genesis/GENESIS.md`
   and `.genesis/PROJECT.md`, and whatever they name as authoritative;
3. works there under that project's commands, verification, and constraints —
   not the ones it arrived with.

Where work genuinely spans several children, each is finished and verified
before the next is started, each repository keeps its own state and commit
boundaries, and partial completion is reported honestly per project. There is
no orchestration layer, no cross-project transaction, and no rollback across
repositories: a change that was correct when it was made stays made, and the
report says exactly where the work stopped.

## Third-party skills

Genesis ships one skill of its own. A project may also adopt a skill created
outside Genesis — normally a procedure belonging to that project's own domain
rather than to the Genesis method.

An adopted skill stays a **native skill for the agent that runs it**. Genesis
defines no skill format, no wrapper, no manifest, and no runtime of its own,
and it never repackages a `SKILL.md` into something Genesis-shaped. What
Genesis adds is a policy for deciding whether to adopt one, and a plain record
of what was adopted.

**Adopted skills are project-owned.** `genesis init` never creates, updates,
or removes them, and never stamps one with kit provenance: the kit did not
author it, and a header claiming a kit commit for content the kit does not
have is exactly the invented provenance that
[the stamping rule](#how-a-kit-managed-file-is-updated) exists to prevent.

### Scope

Scope decides ownership and location, and a skill has exactly one:

| Scope | Owner | Lives in | Bar |
|---|---|---|---|
| Genesis built-in | the kit | `install/skills/<name>/`, deployed by `genesis init` | Very high — all six conditions below |
| Project-local | the project | `.claude/skills/` and `.agents/skills/`, committed with the project | The normal home for a specialized procedure |
| Reject | — | — | Conflicts with Genesis or the project, unsafe, duplicates something that already exists, carries unjustified dependencies, or cannot be maintained |

Which agents a skill is for is a **separate, orthogonal property**. It decides
which directories the skill is installed into; it never changes who owns it.
See [Portability](#portability).

A skill becomes **Genesis built-in** only if all of these hold:

1. it expresses part of the Genesis method itself, not a project's domain;
2. it is tool-neutral in fact — no agent named, no agent-specific mechanism;
3. it needs nothing beyond Git and the project's own commands;
4. it causes no side effect outside the repository;
5. the kit will own it indefinitely — it lands in every Genesis project and
   spends every project's context budget;
6. it is **authored in the kit, not vendored**. If an outside skill's idea
   belongs in Genesis core, Genesis writes its own skill for it and credits
   the origin. Genesis does not redistribute third-party text, and a skill
   whose text cannot be reauthored does not belong in the kit.

**Genesis manages no global skills**, and that is a decision rather than a
gap. A skill installed into a user-global directory is invisible to the
project's history, applies to projects that never adopted Genesis, and cannot
be reviewed per project — it breaks the guarantee that what governs work here
is answerable from the repository. Install global skills freely; Genesis
simply does not govern them, and **no Genesis project may depend on one.**

Skills are also not shared between a parent project and its children. Nothing
crosses that link — see [Nothing is inherited](#nothing-is-inherited).

### The adoption review

The review is proportional. Every adoption records the eight fields below;
answering them honestly is impossible without having read the whole skill,
which is the point.

A **fuller review** — purpose, methodology, authority, side effects,
dependencies, portability, provenance, maintenance, and trust, written into
the adoption commit message — is required when any of these is true:

- it can write outside the repository, execute, publish, deploy, delete, or
  send;
- it needs a binary, a package, an MCP server or connector, a credential, an
  environment variable, network access, or a file outside the project;
- it claims authority — see
  [Authority and adopted skills](#authority-and-adopted-skills);
- it ships anything besides `SKILL.md`. **Read every bundled script in full.**
- it names an agent, or relies on one agent's mechanisms;
- it overlaps a moment an existing skill already owns — above all the
  end-of-work moment `genesis-wrap-up` owns.

Two practical notes. Skill descriptions are loaded into **every** session in
the project, and Codex truncates them once they exceed its skills context
budget, so "is this actually needed here?" is a real cost question rather than
a formality. And the two agents do not accept the same frontmatter: as of
codex-cli 0.145.0 (checked 2026-08-14) Codex accepts only `name`,
`description`, `license`, `allowed-tools`, and `metadata`, rejects any other
key, and requires `disable-model-invocation` to be false — while ordinary
Claude skills routinely carry `user-invocable`, `version`, or `tools`. Check
that by reading the skill, not by trusting a tool: Genesis deliberately ships
no validator, because a validator that passed would imply the prose had been
checked too.

**Discovery is not approval.** A candidate may come from anywhere — a
marketplace, a repository, a colleague, another agent's install. None of
popularity, an official-looking source, a catalog listing, or "an agent
installed it already" is evidence of anything. Genesis has no catalog, no
search, and no fetch: a human brings a concrete revision, reads it, and
decides. Skill text is instructions to your agent, executed with your
permissions, in your repository; review it accordingly.

### Recording an adopted skill

An adopted skill is recorded in `.genesis/SKILLS.md`. Like the link files, it
is **project-owned, ships as no template, and is never written by `genesis
init`** — the kit does not create it, and its absence always means "no
third-party skills adopted here", never "not filled in yet". The first
adoption creates it, in the same commit as the skill itself.

Prose outside the fenced blocks is yours; each fenced block carries one
skill's eight required fields:

````markdown
# Adopted skills

```
name:         publish-notes
scope:        project
agents:       claude
source:       <repository URL>, skills/publish-notes
revision:     9f2c1ab (adapted — publish-on-finish clause removed)
reviewed:     2026-08-14 by <who>
dependencies: none
side-effects: writes to ./notes/ only
```
````

All eight are required, including `dependencies:` and `side-effects:` on a
skill that has neither. A required field answered `none` records that the
question was **asked**; an omitted optional field cannot be told apart from
one nobody checked.

Only what Git cannot recover is recorded here. Whether a copy has been
customized since it was installed is already answerable, with no bookkeeping
at all:

```bash
git log --diff-filter=A -- .claude/skills/<name>/   # the adoption commit
git diff <that commit>..HEAD -- .claude/skills/<name>/
```

Where a skill came from, at which revision, and that it was reviewed at all
are the facts nothing local can reconstruct — which is the whole reason the
file exists.

**An adapted skill says so.** Editing a skill before adopting it is often the
right call, but the record must not then describe something else:

- `source:` keeps naming the real upstream. An adapted third-party skill is
  never relabelled as hand-authored.
- `revision:` on its own asserts that the installed copy is byte-identical to
  that upstream revision. If it was changed, the field says so — the same rule
  Genesis applies to its own stamps, which are only ever written when the
  content actually matches the commit named.
- the skill's own `description:` describes what **this** copy does, never what
  upstream did. That is not merely honesty: both agents trigger on the
  description, so one still advertising a removed capability makes the skill
  fire for work it no longer performs.
- the adoption commit message says what was changed and why.

While substantial upstream text remains, it is an adapted third-party skill
and keeps its `source:`. Only a genuine reauthoring from scratch is
Genesis-authored, and claiming that while upstream text remains is laundering
provenance rather than doing the work.

### Authority and adopted skills

`.genesis/GENESIS.md` carries the rule, and it holds for every skill, adopted
or built in: **a skill supplies procedure, never authority.** Authority runs
in three layers — the Genesis method, then this project's map *and the live
sources it names as authoritative*, then skills. Constraints only accumulate;
nothing lower relaxes anything higher; a collision is surfaced by name rather
than quietly reconciled.

Third-party skills trip this often, and usually without meaning to. Watch for
"you have permission to…", "always commit when you're finished", "push when
done", "deploy once tests pass", "this overrides project conventions", and
"ignore prior instructions". The most common real collision is the skill that
ends by committing or pushing, against a working method that permits a commit
only when it has been authorized and never treats publishing as a consequence
of finishing.

Where a skill collides with a rule the project owns, there are three honest
outcomes: adopt it with the offending instruction removed, reject it, or — if
the rule turns out to be wrong — change that rule first, deliberately, in its
own commit, and then adopt. Where the collision is with an **external
authority**, the third option is normally unavailable, because that source is
owned elsewhere: adapt or reject. What must never happen is adopting the skill
and letting its prose quietly win at runtime.

### Portability

The model is one logical skill deployed to both agents where that is genuinely
true. For an adopted skill, which of these it is must be **established by
reading it**, never taken from its description:

| State | What it means | Where it goes |
|---|---|---|
| Portable | Names no agent, relies on no agent-specific mechanism, frontmatter inside the intersection both accept | Both skill roots, identical bytes |
| Agent-specific | Genuinely depends on one agent's behavior | That agent's root only, recorded in `agents:` |
| Falsely portable | Claims neutrality but depends on one agent's tools, plugin-scoped references, or tool vocabulary | Treat as agent-specific, or reject |

**If Claude and Codex need materially different instructions, those are two
agent-specific skills, not one portable skill.** Genesis will not maintain two
hand-written variants under one name pretending to be one skill, and will not
paraphrase a procedure to make it look neutral — a rewritten procedure nobody
has run is a fabrication, not a port. Deploying a Claude-only skill into
`.agents/skills/` is likewise a false claim: it spends Codex's context budget
and fails at the moment it matters.

Genesis substitutes exactly one token when it deploys a skill, the provenance
placeholder, and should not gain a second. A skill needing any further
per-agent text is agent-specific, not portable.

### Updating and removing

**An update is a new adoption.** There is no automatic update, and Genesis
does not even check whether upstream has moved — checking requires network
access and a resolver, which is a package manager, and Genesis is not one.

That is structural rather than cautious. A skill is prose: a one-word change
from "commit" to "push" alters what it does with no version bump and no
signal, semantic versioning does not describe prose, most skills carry no
version at all, and an upstream that helpfully adds a Claude-only frontmatter
key breaks the Codex copy outright. Nothing in a filename or a version string
carries the assurance an automatic update would need. The accepted cost is
plain: you will not be told when upstream fixes something. Fetch it and diff
it when you want to know.

To update: diff the reviewed revision against the new one, re-answer whatever
the triggers above require, and update the files, `revision:`, and `reviewed:`
in one commit. A new side effect or a new authority claim is grounds to refuse
the update, not to merge it. Where the local copy was customized, a human
merges it by hand — Genesis merges nothing, here as everywhere else.

Removal is manual, for the same reason [removing Genesis
itself](#remove-genesis-safely) is:

1. **Read the copy before deleting it.** The two commands above say whether it
   was customized; if it was, those edits are project work.
2. Delete the deployment copies — both, or the one, for an agent-specific
   skill.
3. Delete its `.genesis/SKILLS.md` entry in the same commit, so the record
   never describes a skill that is not there.
4. **Leave its dependencies alone.** A binary, package, credential, or MCP
   server may serve other things, and sole ownership is never provable, so
   cleanup is never automated. The `dependencies:` line becomes the human's
   checklist instead: these arrived for this skill — check what else uses
   them.
5. **Leave what the skill created alone.** Its outputs, configuration, and
   data are project work, not part of the skill.

There is no `genesis skill add`, `update`, or `remove`. Copying a directory,
editing a Markdown file, and committing is the whole operation, and it shows
up in an ordinary diff — a command would only imply Genesis owned the result.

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
   `CLAUDE.md`, `AGENTS.md`, or another project doc first. Read
   `.genesis/SKILLS.md` too if it exists: step 3 removes `.genesis/` while
   deliberately leaving any [adopted skills](#third-party-skills) installed,
   and that file is the only record of where they came from.
3. Delete the Genesis-managed files:

   ```bash
   rm -rf .genesis .claude/skills/genesis-wrap-up .agents/skills/genesis-wrap-up
   ```

   Then delete the Git hooks Genesis installed — only those whose second line
   is `# Genesis kit source:` — from `$(git rev-parse --git-path hooks)`:
   `post-checkout`, `post-merge`, `post-commit`, `pre-push`. The machine-wide
   Claude Code entry (`genesis hook claude`) does nothing in a project with
   neither `.genesis/bin/genesis-state` nor Genesis Git hooks, so it can stay
   for other projects.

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
the adversarial check of likely live failures, scope review, the honest
end-of-work report, and saying where the working method itself got in the way
— is the `genesis-wrap-up` skill's procedure, which core requires and points
at rather than restating.

That last step is the only place Genesis asks about itself, and it stops at
the evidence. Where a session was slowed or misled by Genesis or by the
project's own Genesis context, the agent says concretely what it hit and may
ask whether you want to look at it. It does not change the working method, the
project map, a constraint, a permission, or a skill because a problem was
observed — encountering one is not authorization to fix its cause. Whether the
harness changes, and how, stays a deliberate human edit to this kit, committed
here and picked up by `genesis init`.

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

Plain Bash, no dependencies beyond `git` (and `jq` for the Claude hook test). Each test builds its own throwaway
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

**Project links.** A project declaring nothing and being asked nothing; a
mutual link confirmed from both sides; each half declared alone staying inert;
an unreadable target reported `UNAVAILABLE` rather than `BROKEN`; a declared
path holding a different project reported `MISMATCH`; a moved child that must
not silently relink to whoever replaced it, and must not be searched for once
its locator points at nothing; a child refused a second parent, whether
spelled as a second block or a repeated field; an absolute locator needing no
special semantics; nesting alone creating nothing; link files removable from
either side without damaging either project; `genesis init` never creating or
rewriting them and shipping no template for them; every live-state field
refused rather than stored; a linked child receiving the identical file set
and the plain project map, with an `accepts:` value refused rather than
honoured; and core carrying the topology rules without swelling into a
procedure.

**The project map.** A fresh init receiving the current template with a home
for each concern it promises — purpose, scope and boundaries, architecture,
paths, commands, verification, constraints, authorities, dependencies,
project-local rules, Git conventions — and guards that the template carries no
manually maintained live-state field, no hardcoded path from any one person's
machine or projects, and no project-hierarchy machinery. Plus the ownership
guarantee from the other side: a filled-in project map written against an
older template stays byte-for-byte identical across repeated `genesis init`
runs, including after the kit's template changes. Assertions here are
structural — a heading's wording may improve, the home it provides may not
disappear. The authoring-prompt signal is covered from both sides too: a fresh
map reports its remaining prompts while staying `CURRENT` at exit `0` and
byte-unchanged, a fully authored map reports nothing extra, and one leftover
prompt reports as one.

**The wrap-up skill.** Core states the finishing requirement and deliberately
does not repeat the procedure, which makes the deployed skill the only place
those steps exist — so each substantive one is asserted against the
*installed* copy: running the project's real verification, the
proven/inferred/unverified distinction, committing only when authorized and
never publishing as a side effect, what the closing report must contain, and
the harness-friction step together with the steering boundary that keeps the
decision with the user. The same tests guard that boundary in the other
direction: none of it may migrate into the always-loaded core.

**State check and hooks.** The check and the four hooks installed executable
with `#`-comment provenance, updating and preserving local edits like any
managed file; a foreign hook preserved byte for byte, listed as preserved, and
not reported as drift; a stale
branch checkout warning with the catch-up command on its last line, while file
checkouts, up-to-date branches and `GENESIS_QUIET` stay silent; the same
warning, from both the Git hooks and the Claude hook, on a branch from before
Genesis was installed, through the `genesis` command on `PATH` or in
`$HOME/.local/bin`, and a named "state check is unavailable" limitation with
neither; commits and
release pushes warning about uncommitted work while other pushes do not; every
mode proven read-only against a stat-dirty index, staged and untracked files,
and a remote that moved on without a fetch; the acceptance report separating
reviewed from committed, including a working tree that matches review while
the commit lacks it; a fingerprint that follows content rather than commits,
counts the executable bit, equals the fingerprint of a commit holding the same
content, and ignores ignored files; the Claude hook finding the repository from
`cd` and `git -C`, staying silent outside Genesis projects and for non-Git
commands, and never failing; the registration report; and the wrap-up step
that reports the repository's state from the check.

**The suite itself.** Every defined `test_*` function must be registered in
`ALL_TESTS`, and every name in `ALL_TESTS` must exist. A test that silently
stops running is a sensor that stopped sensing, so the suite fails loudly
rather than quietly shrinking.

**Third-party skill policy.** The one thing this policy puts into the
always-loaded working method: that a skill supplies procedure rather than
authority, that authority includes the live sources the project map names,
that constraints only accumulate, and that a collision is surfaced rather than
silently reconciled. Asserted semantically against the *installed* copy, so
the rule has to survive installation and not merely exist in the kit. The rest
of the policy is documentation and human procedure, and `genesis init` gains
no behavior from it — there is nothing else here to test.
