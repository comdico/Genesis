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

digest() { shasum "$1" | awk '{print $1}'; }

assert_unchanged() {
  local path="$1" before="$2"
  local now
  now=$(digest "$path")
  [ "$now" = "$before" ] || fail "file changed but should not have: $path" "$OUT"
}
