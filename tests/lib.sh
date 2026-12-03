#!/usr/bin/env bash
# Shared fixture and assertion helpers for the Genesis kit test suite.
#
# Every test runs against throwaway Git repositories created under a temp
# directory. Nothing here ever touches a real project.

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)
GENESIS_BIN="$REPO_ROOT/bin/genesis"

# ---------------------------------------------------------------------------
# fixtures
# ---------------------------------------------------------------------------

init_repo() {
  local dir="$1"
  mkdir -p "$dir"
  git -c init.defaultBranch=main init -q "$dir"
  git -C "$dir" config user.email "tests@genesis.invalid"
  git -C "$dir" config user.name "Genesis Tests"
  git -C "$dir" config commit.gpgsign false
}

commit_all() {
  local dir="$1" msg="$2"
  git -C "$dir" add -A
  git -C "$dir" commit -q -m "$msg"
}

full_sha() { git -C "$1" rev-parse HEAD; }
short_sha() { git -C "$1" rev-parse --short HEAD; }

# Rewrite an installed file's provenance stamp to an abbreviated SHA, as
# versions of genesis before full-SHA stamping wrote it.
downgrade_stamp_to_short_sha() {
  local file="$1" kit="$2" full short tmp
  full=$(full_sha "$kit")
  short=$(short_sha "$kit")
  tmp="$file.stamp-tmp"
  sed "s/commit $full,/commit $short,/" "$file" > "$tmp"
  mv "$tmp" "$file"
  grep -qF "commit $short," "$file" || fail "could not downgrade stamp in $file"
}

# Insert a line inside a file's Genesis managed block, as a hand-edit would.
hand_edit_block() {
  local file="$1" text="$2" tmp
  tmp="$file.edit-tmp"
  awk -v t="$text" '
    /^<!-- Genesis: managed block end -->$/ { print t }
    { print }
  ' "$file" > "$tmp"
  mv "$tmp" "$file"
  grep -qF -- "$text" "$file" || fail "could not hand-edit the block in $file"
}

# Change one of the kit's block sources and commit it, producing a second
# distinct historical version of that block.
edit_kit_block() {
  local kit="$1" name="$2" text="$3" src tmp
  src="$kit/install/$name"
  [ -f "$src" ] || fail "no such kit block source: $src"
  tmp="$src.edit-tmp"
  awk -v t="$text" '
    /^<!-- Genesis: managed block end -->$/ { print t }
    { print }
  ' "$src" > "$tmp"
  mv "$tmp" "$src"
  commit_all "$kit" "kit: change $name"
}

# Everything in a file *except* its Genesis managed block — the part of an
# entry point the project owns and Genesis must never disturb.
outside_block() {
  awk '
    index($0, "<!-- Genesis: managed block start") == 1 { inb = 1; next }
    $0 == "<!-- Genesis: managed block end -->" { inb = 0; next }
    !inb { print }
  ' "$1"
}

outside_block_digest() { outside_block "$1" | shasum | awk '{print $1}'; }

# Strip a managed file's provenance line, so two copies stamped at different
# times can be compared on the content that actually matters.
without_stamp() { grep -v '^<!-- Genesis kit source:' "$1"; }

# ---------------------------------------------------------------------------
# fixtures (continued)
# ---------------------------------------------------------------------------

# A fixture kit repo: a real copy of this kit's install/ sources plus an
# unrelated README, committed as one revision.
new_kit() {
  local dir="$1"
  init_repo "$dir"
  cp -R "$REPO_ROOT/install" "$dir/install"
  printf '# fixture kit\n' > "$dir/README.md"
  commit_all "$dir" "kit: initial"
}

# A fixture project repo with one unrelated committed file.
new_project() {
  local dir="$1"
  init_repo "$dir"
  printf '# fixture project\n' > "$dir/README.md"
  commit_all "$dir" "project: initial"
}

# A fixture project with a bare "origin" whose default branch is main, Genesis
# installed from kit $2, and the installed files committed and pushed, so the
# working tree starts clean and origin/main is the released revision.
new_released_project() {
  local dir="$1" kit="$2" remote="$1.origin.git"
  git -c init.defaultBranch=main init -q --bare "$remote"
  new_project "$dir"
  printf '*.log\n' > "$dir/.gitignore"
  commit_all "$dir" "project: ignore logs"
  git -C "$dir" remote add origin "$remote"
  git -C "$dir" push -q origin main
  git -C "$dir" remote set-head origin main >/dev/null
  run_genesis "$kit" "$dir"
  [ "$RC" = 0 ] || fail "genesis init failed in released fixture" "$OUT"
  commit_all "$dir" "project: install Genesis" 2>/dev/null
  git -C "$dir" push -q origin main 2>/dev/null
}

# Make a branch "old" at the current commit, then release one more commit on
# main, leaving "old" one commit behind origin/main.
release_past_old_branch() {
  local dir="$1"
  git -C "$dir" branch old
  printf 'released\n' > "$dir/routes.yaml"
  commit_all "$dir" "release routes" 2>/dev/null
  git -C "$dir" push -q origin main 2>/dev/null
}

# A Claude Code hook event, as JSON on stdout.
claude_event() {
  local event="$1" cwd="$2" tool="${3:-}" command="${4:-}"
  jq -n --arg e "$event" --arg c "$cwd" --arg t "$tool" --arg cmd "$command" \
    'if $e == "SessionStart"
     then {hook_event_name: $e, cwd: $c, source: "startup"}
     else {hook_event_name: $e, cwd: $c, tool_name: $t, tool_input: {command: $cmd}}
     end'
}

# run_claude_hook <json> -> sets OUT and RC.
run_claude_hook() {
  set +e
  OUT=$(printf '%s' "$1" | "$GENESIS_BIN" hook claude 2>&1)
  RC=$?
  set -e
}

# ---------------------------------------------------------------------------
# fixtures: project links
#
# Both link files are project-authored. Nothing in the kit writes them, so the
# tests write them exactly as a human would — plain Markdown with the record
# fields in fenced blocks.
# ---------------------------------------------------------------------------

# write_children <project> <own id> [<child id> <child path>]...
write_children() {
  local dir="$1" own="$2"
  shift 2
  mkdir -p "$dir/.genesis"
  {
    printf '# Child projects\n\n'
    printf 'Explicitly registered participants.\n\n'
    printf '```\nproject_id: %s\n```\n' "$own"
    while [ $# -gt 1 ]; do
      printf '\n```\nid: %s\npath: %s\n```\n' "$1" "$2"
      shift 2
    done
  } > "$dir/.genesis/CHILDREN.md"
}

# write_parent_link <project> <own id> <parent id> <parent path>
write_parent_link() {
  local dir="$1" own="$2" pid="$3" ppath="$4"
  mkdir -p "$dir/.genesis"
  {
    printf '# Participation\n\n'
    printf 'This project takes part in the project named below.\n\n'
    printf '```\nproject_id: %s\nparent_id: %s\nparent_path: %s\n```\n' "$own" "$pid" "$ppath"
  } > "$dir/.genesis/PARENT.md"
}

# assert_link <label> <state> — the reported link for a label names that state.
# Matched on the report line rather than the plan, which uses the same arrow.
assert_link() {
  local label="$1" state="$2" line
  line=$(printf '%s\n' "$OUT" | grep -F -- "    $label " | head -1 || true)
  [ -n "$line" ] || fail "no link line for '$label'" "$OUT"
  case "$line" in
    *"-> $state"*) ;;
    *) fail "link '$label' is not $state: $line" "$OUT" ;;
  esac
}

# The whole "Project links:" block of the last run.
link_report() { printf '%s\n' "$OUT" | awk '/^Project links:/ { p = 1; next } p && /^$/ { exit } p'; }

# ---------------------------------------------------------------------------
# running the subject
# ---------------------------------------------------------------------------

# run_genesis <kit> <project> [extra args...] -> sets OUT and RC.
run_genesis() {
  local kit="$1" proj="$2"
  shift 2
  set +e
  OUT=$(GENESIS_KIT_HOME="$kit" "$GENESIS_BIN" init --path "$proj" "$@" 2>&1)
  RC=$?
  set -e
}

# ---------------------------------------------------------------------------
# assertions — each aborts the test (a subshell) on failure
# ---------------------------------------------------------------------------

fail() {
  printf 'ASSERTION FAILED: %s\n' "$1" >&2
  if [ $# -gt 1 ]; then
    printf -- '--- context ---\n%s\n---------------\n' "$2" >&2
  fi
  exit 1
}

assert_rc() {
  [ "$RC" = "$1" ] || fail "expected exit $1, got $RC" "$OUT"
}

assert_out_contains() {
  case "$OUT" in
    *"$1"*) ;;
    *) fail "output does not contain: $1" "$OUT" ;;
  esac
}

assert_out_lacks() {
  case "$OUT" in
    *"$1"*) fail "output unexpectedly contains: $1" "$OUT" ;;
  esac
}

# assert_plan <path label> <state> — the plan line for a path names that state.
assert_plan() {
  local label="$1" state="$2" line
  line=$(printf '%s\n' "$OUT" | grep -F -- "$label " | head -1 || true)
  [ -n "$line" ] || fail "no plan line for $label" "$OUT"
  case "$line" in
    *"-> $state "*) ;;
    *) fail "plan for $label is not $state: $line" "$OUT" ;;
  esac
}

assert_file_exists() { [ -f "$1" ] || fail "expected file to exist: $1" "$OUT"; }
assert_file_absent() { [ ! -e "$1" ] || fail "expected path to be absent: $1" "$OUT"; }

assert_file_contains() {
  grep -qF -- "$2" "$1" 2>/dev/null || fail "file $1 does not contain: $2" "$(cat "$1" 2>/dev/null)"
}

assert_file_lacks() {
  if grep -qF -- "$2" "$1" 2>/dev/null; then
    fail "file $1 unexpectedly contains: $2" "$(cat "$1")"
  fi
}

# assert_file_matches <file> <extended regex> [what] — case-insensitive.
# Used where the requirement is semantic ("this rule is still stated") rather
# than a particular sentence, so wording can be improved without breaking it.
assert_file_matches() {
  grep -qEi -- "$2" "$1" 2>/dev/null \
    || fail "file $1 does not state: ${3:-$2}" "$(cat "$1" 2>/dev/null)"
}

assert_file_not_matches() {
  if grep -qEi -- "$2" "$1" 2>/dev/null; then
    fail "file $1 unexpectedly states: ${3:-$2}" \
      "$(grep -nEi -- "$2" "$1")"
  fi
}

# assert_text_matches <file> <extended regex> [what] — like
# assert_file_matches, but matched against the file with all whitespace
# collapsed to single spaces. A statement in wrapped prose is still the same
# statement when the wrap happens to fall in the middle of it, so where the
# requirement is "the file says this", the line breaks must not decide it.
assert_text_matches() {
  collapse_ws "$1" | grep -qEi -- "$2" \
    || fail "file $1 does not state: ${3:-$2}" "$(cat "$1" 2>/dev/null)"
}

assert_text_not_matches() {
  if collapse_ws "$1" | grep -qEi -- "$2"; then
    fail "file $1 unexpectedly states: ${3:-$2}" "$(cat "$1" 2>/dev/null)"
  fi
}

collapse_ws() { tr '\n' ' ' < "$1" | tr -s '[:space:]' ' '; }

# assert_section <file> <extended regex> [what] — the file has a Markdown
# heading matching the regex. Structural rather than textual: a heading's
# wording may improve, but the home it provides may not disappear.
assert_section() {
  grep -qEi -- "^#{1,6} .*$2" "$1" 2>/dev/null \
    || fail "file $1 has no section for: ${3:-$2}" "$(grep -E '^#{1,6} ' "$1" 2>/dev/null || true)"
}

assert_no_section() {
  if grep -qEi -- "^#{1,6} .*$2" "$1" 2>/dev/null; then
    fail "file $1 unexpectedly has a section for: ${3:-$2}" \
      "$(grep -nEi -- "^#{1,6} .*$2" "$1")"
  fi
}

digest() { shasum "$1" | awk '{print $1}'; }

# assert_prefix_bytes <file> <snapshot> — file begins with exactly the bytes
# of snapshot. Used where Genesis appends to a project-owned file: everything
# that was already there must survive verbatim, ahead of whatever was added.
assert_prefix_bytes() {
  local file="$1" snapshot="$2" n tmp rc
  n=$(wc -c < "$snapshot" | tr -d ' ')
  tmp="$file.prefix-tmp"
  head -c "$n" "$file" > "$tmp"
  cmp -s "$tmp" "$snapshot"
  rc=$?
  rm -f "$tmp"
  [ "$rc" -eq 0 ] || fail "file does not begin with the original bytes: $file" "$(cat "$file")"
}

assert_files_identical() {
  cmp -s "$1" "$2" || fail "files differ but should be identical: $1 vs $2" \
    "$(diff "$1" "$2" 2>&1 || true)"
}

# The two deployed copies of one canonical skill must differ in nothing but
# (possibly) their install date — same content, same source commit.
assert_same_canonical_skill() {
  local a="$1" b="$2"
  diff <(without_stamp "$a") <(without_stamp "$b") >/dev/null \
    || fail "deployed skill copies are not the same canonical skill: $a vs $b" \
      "$(diff <(without_stamp "$a") <(without_stamp "$b") || true)"
}

# assert_block_count <file> <n> — the file has exactly n Genesis blocks.
assert_block_count() {
  local file="$1" want="$2" starts ends
  starts=$(grep -cF -- "<!-- Genesis: managed block start" "$file" || true)
  ends=$(grep -cF -- "<!-- Genesis: managed block end -->" "$file" || true)
  [ "$starts" = "$want" ] || fail "expected $want block start markers in $file, got $starts" "$(cat "$file")"
  [ "$ends" = "$want" ] || fail "expected $want block end markers in $file, got $ends" "$(cat "$file")"
}

assert_unchanged() {
  local path="$1" before="$2"
  local now
  now=$(digest "$path")
  [ "$now" = "$before" ] || fail "file changed but should not have: $path" "$OUT"
}
