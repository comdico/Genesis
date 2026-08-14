#!/usr/bin/env bash
# Genesis kit test suite.
#
#   tests/run-tests.sh              run everything
#   tests/run-tests.sh test_name    run one test
#
# Every test builds its own throwaway kit repo and project repo under a temp
# directory. No test ever reads or writes a real project.

set -uo pipefail

SUITE_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
# shellcheck source=tests/lib.sh
. "$SUITE_DIR/lib.sh"

WORKDIR=$(mktemp -d "${TMPDIR:-/tmp}/genesis-tests.XXXXXX")
trap 'rm -rf "$WORKDIR"' EXIT

# ---------------------------------------------------------------------------
# tests
# ---------------------------------------------------------------------------

test_fresh_install_planning() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"

  run_genesis "$kit" "$proj" --check
  assert_rc 5
  assert_plan "CLAUDE.md" MISSING
  assert_plan ".genesis/GENESIS.md" MISSING
  assert_plan ".genesis/PROJECT.md" MISSING
  assert_plan ".claude/skills/genesis-wrap-up/SKILL.md" MISSING
  assert_out_contains "Summary: MISSING"

  # --check must not write anything.
  assert_file_absent "$proj/CLAUDE.md"
  assert_file_absent "$proj/.genesis"
  assert_file_absent "$proj/.claude"

  run_genesis "$kit" "$proj"
  assert_rc 0
  assert_out_contains "Summary: CURRENT"
  assert_file_exists "$proj/CLAUDE.md"
  assert_file_exists "$proj/.genesis/GENESIS.md"
  assert_file_exists "$proj/.genesis/PROJECT.md"
  assert_file_exists "$proj/.claude/skills/genesis-wrap-up/SKILL.md"

  # Managed files are stamped with the exact kit commit they came from.
  local sha
  sha=$(full_sha "$kit")
  assert_file_contains "$proj/.genesis/GENESIS.md" "<!-- Genesis kit source: commit $sha, installed "
  assert_file_contains "$proj/.claude/skills/genesis-wrap-up/SKILL.md" \
    "<!-- Genesis kit source: commit $sha, installed "
  assert_file_lacks "$proj/.genesis/GENESIS.md" "GENESIS_SOURCE_PLACEHOLDER"
}

test_current_installation_is_noop() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0

  local before_genesis before_skill
  before_genesis=$(digest "$proj/.genesis/GENESIS.md")
  before_skill=$(digest "$proj/.claude/skills/genesis-wrap-up/SKILL.md")

  run_genesis "$kit" "$proj" --check
  assert_rc 0
  assert_plan ".genesis/GENESIS.md" CURRENT
  assert_plan ".claude/skills/genesis-wrap-up/SKILL.md" CURRENT
  assert_plan "CLAUDE.md" CURRENT
  assert_plan ".genesis/PROJECT.md" CURRENT
  assert_out_contains "Summary: CURRENT"

  # Re-running the real thing is a genuine no-op: no rewritten headers.
  run_genesis "$kit" "$proj"
  assert_rc 0
  assert_unchanged "$proj/.genesis/GENESIS.md" "$before_genesis"
  assert_unchanged "$proj/.claude/skills/genesis-wrap-up/SKILL.md" "$before_skill"
}

test_older_pristine_install_gets_kit_update() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0
  local v1
  v1=$(full_sha "$kit")
  assert_file_contains "$proj/.genesis/GENESIS.md" "commit $v1,"

  printf '\nAdded in kit v2.\n' >> "$kit/install/GENESIS.md"
  commit_all "$kit" "kit: v2"
  local v2
  v2=$(full_sha "$kit")

  run_genesis "$kit" "$proj" --check
  assert_rc 4
  assert_plan ".genesis/GENESIS.md" UPDATE
  assert_plan ".claude/skills/genesis-wrap-up/SKILL.md" CURRENT
  assert_out_contains "Summary: UPDATE"

  run_genesis "$kit" "$proj"
  assert_rc 0
  assert_file_contains "$proj/.genesis/GENESIS.md" "Added in kit v2."
  assert_file_contains "$proj/.genesis/GENESIS.md" "commit $v2,"
  assert_file_lacks "$proj/.genesis/GENESIS.md" "commit $v1,"
}

test_local_customization_is_preserved() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0

  printf '\nLocal project addition.\n' >> "$proj/.genesis/GENESIS.md"
  local before
  before=$(digest "$proj/.genesis/GENESIS.md")

  run_genesis "$kit" "$proj" --check
  assert_rc 3
  assert_plan ".genesis/GENESIS.md" LOCAL
  assert_out_contains "Summary: DRIFT"

  run_genesis "$kit" "$proj"
  assert_rc 3
  assert_unchanged "$proj/.genesis/GENESIS.md" "$before"
  assert_file_contains "$proj/.genesis/GENESIS.md" "Local project addition."
}

test_both_sides_changed_is_conflict() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0

  printf '\nLocal project addition.\n' >> "$proj/.genesis/GENESIS.md"
  printf '\nAdded in kit v2.\n' >> "$kit/install/GENESIS.md"
  commit_all "$kit" "kit: v2"
  local before
  before=$(digest "$proj/.genesis/GENESIS.md")

  run_genesis "$kit" "$proj" --check
  assert_rc 3
  assert_plan ".genesis/GENESIS.md" CONFLICT
  assert_out_contains "both changed since install"

  run_genesis "$kit" "$proj"
  assert_rc 3
  assert_unchanged "$proj/.genesis/GENESIS.md" "$before"
  assert_file_lacks "$proj/.genesis/GENESIS.md" "Added in kit v2."
}

test_unreachable_provenance_commit_is_conflict() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0
  local before
  before=$(digest "$proj/.genesis/GENESIS.md")

  # Kit history is rebuilt from scratch: the recorded commit no longer exists,
  # so the installed copy's original source cannot be reconstructed.
  printf '\nAdded after history rebuild.\n' >> "$kit/install/GENESIS.md"
  rm -rf "$kit/.git"
  init_repo "$kit"
  commit_all "$kit" "kit: rebuilt history"

  run_genesis "$kit" "$proj" --check
  assert_rc 3
  assert_plan ".genesis/GENESIS.md" CONFLICT
  assert_out_contains "cannot be reconstructed"

  run_genesis "$kit" "$proj"
  assert_rc 3
  assert_unchanged "$proj/.genesis/GENESIS.md" "$before"
}

test_absent_provenance_stamp_is_conflict() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0

  # Strip the provenance line entirely: nothing to reconstruct from.
  grep -v '^<!-- Genesis kit source:' "$proj/.genesis/GENESIS.md" > "$proj/.genesis/GENESIS.md.tmp"
  mv "$proj/.genesis/GENESIS.md.tmp" "$proj/.genesis/GENESIS.md"
  local before
  before=$(digest "$proj/.genesis/GENESIS.md")

  run_genesis "$kit" "$proj" --check
  assert_rc 3
  assert_plan ".genesis/GENESIS.md" CONFLICT
  assert_out_contains "cannot be reconstructed"

  run_genesis "$kit" "$proj"
  assert_rc 3
  assert_unchanged "$proj/.genesis/GENESIS.md" "$before"
}

test_dirty_managed_source_blocks_everything() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"

  printf '\nUncommitted kit edit.\n' >> "$kit/install/GENESIS.md"

  run_genesis "$kit" "$proj" --check
  assert_rc 6
  assert_plan ".genesis/GENESIS.md" BLOCKED
  assert_out_contains "Summary: BLOCKED"

  run_genesis "$kit" "$proj"
  assert_rc 6
  assert_out_contains "Nothing written."
  assert_file_absent "$proj/CLAUDE.md"
  assert_file_absent "$proj/.genesis"
  assert_file_absent "$proj/.claude"
}

test_dirty_unrelated_file_does_not_block() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"

  # An uncommitted README in the kit says nothing about the managed sources.
  printf '\nUncommitted documentation edit.\n' >> "$kit/README.md"

  run_genesis "$kit" "$proj"
  assert_rc 0
  assert_out_contains "Summary: CURRENT"
  assert_file_exists "$proj/.genesis/GENESIS.md"
  assert_file_contains "$proj/.genesis/GENESIS.md" "commit $(full_sha "$kit"),"
}

test_unversioned_kit_blocks_install() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  rm -rf "$kit/.git"

  run_genesis "$kit" "$proj" --check
  assert_rc 6
  assert_plan ".genesis/GENESIS.md" BLOCKED

  run_genesis "$kit" "$proj"
  assert_rc 6
  assert_file_absent "$proj/.genesis"
}

test_claude_md_block_appended_to_existing_file() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  printf '# Project rules\n\nKeep these.\n' > "$proj/CLAUDE.md"
  commit_all "$proj" "project: add CLAUDE.md"

  run_genesis "$kit" "$proj" --check
  assert_rc 5
  assert_plan "CLAUDE.md" MISSING

  run_genesis "$kit" "$proj"
  assert_rc 0
  assert_file_contains "$proj/CLAUDE.md" "Keep these."
  assert_file_contains "$proj/CLAUDE.md" "<!-- Genesis: managed block start"

  local before
  before=$(digest "$proj/CLAUDE.md")
  run_genesis "$kit" "$proj"
  assert_rc 0
  assert_unchanged "$proj/CLAUDE.md" "$before"
}

test_project_md_is_never_overwritten() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0

  printf '# Real project context\n' > "$proj/.genesis/PROJECT.md"
  local before
  before=$(digest "$proj/.genesis/PROJECT.md")

  printf '\nAdded in kit v2.\n' >> "$kit/install/PROJECT.md.template"
  commit_all "$kit" "kit: change the template"

  run_genesis "$kit" "$proj"
  assert_rc 0
  assert_unchanged "$proj/.genesis/PROJECT.md" "$before"
}

test_not_a_git_project_is_an_error() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/plain"
  new_kit "$kit"
  mkdir -p "$proj"

  run_genesis "$kit" "$proj" --check
  assert_rc 1
  assert_out_contains "not inside a Git project"
}

test_missing_kit_is_an_error() {
  local proj="$TEST_DIR/proj"
  new_project "$proj"

  run_genesis "$TEST_DIR/no-such-kit" "$proj" --check
  assert_rc 1
  assert_out_contains "kit not found"
}

test_new_install_uses_full_sha_provenance() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0

  local full short f
  full=$(full_sha "$kit")
  short=$(short_sha "$kit")
  [ ${#full} -eq 40 ] || fail "fixture sanity: full SHA is not 40 chars: $full"

  for f in "$proj/.genesis/GENESIS.md" "$proj/.claude/skills/genesis-wrap-up/SKILL.md"; do
    assert_file_contains "$f" "<!-- Genesis kit source: commit $full, installed "
    # The abbreviated form is a prefix of the full one, so this only passes
    # if the stamp really is the full SHA and not the short one.
    assert_file_lacks "$f" "commit $short,"
  done
}

test_legacy_short_sha_provenance_still_updates() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0

  # Rewrite the stamp the way earlier versions of genesis wrote it.
  downgrade_stamp_to_short_sha "$proj/.genesis/GENESIS.md" "$kit"

  printf '\nAdded in kit v2.\n' >> "$kit/install/GENESIS.md"
  commit_all "$kit" "kit: v2"
  local v2
  v2=$(full_sha "$kit")

  # The short SHA still resolves uniquely, so the original is reconstructable
  # and the installed copy is recognised as pristine.
  run_genesis "$kit" "$proj" --check
  assert_rc 4
  assert_plan ".genesis/GENESIS.md" UPDATE

  run_genesis "$kit" "$proj"
  assert_rc 0
  assert_file_contains "$proj/.genesis/GENESIS.md" "Added in kit v2."
  assert_file_contains "$proj/.genesis/GENESIS.md" "commit $v2,"
}

test_conflict_blocks_all_writes() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0

  # GENESIS.md: changed on both sides -> genuine three-way CONFLICT.
  # SKILL.md:   untouched locally, changed in the kit -> safe UPDATE.
  printf '\nLocal project addition.\n' >> "$proj/.genesis/GENESIS.md"
  printf '\nAdded in kit v2.\n' >> "$kit/install/GENESIS.md"
  printf '\nSkill addition in kit v2.\n' >> "$kit/install/skills/genesis-wrap-up/SKILL.md"
  commit_all "$kit" "kit: v2"

  local before_genesis before_skill
  before_genesis=$(digest "$proj/.genesis/GENESIS.md")
  before_skill=$(digest "$proj/.claude/skills/genesis-wrap-up/SKILL.md")

  run_genesis "$kit" "$proj" --check
  assert_rc 3
  assert_plan ".genesis/GENESIS.md" CONFLICT
  assert_plan ".claude/skills/genesis-wrap-up/SKILL.md" UPDATE

  run_genesis "$kit" "$proj"
  assert_rc 3
  assert_out_contains "Nothing written."
  assert_unchanged "$proj/.genesis/GENESIS.md" "$before_genesis"
  assert_unchanged "$proj/.claude/skills/genesis-wrap-up/SKILL.md" "$before_skill"
  assert_file_lacks "$proj/.claude/skills/genesis-wrap-up/SKILL.md" "Skill addition in kit v2."
}

test_local_does_not_block_unrelated_update() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0

  # GENESIS.md is locally customized and the kit has not changed it, so it
  # says nothing about SKILL.md, which the kit has moved forward.
  printf '\nLocal project addition.\n' >> "$proj/.genesis/GENESIS.md"
  printf '\nSkill addition in kit v2.\n' >> "$kit/install/skills/genesis-wrap-up/SKILL.md"
  commit_all "$kit" "kit: v2"

  local before_genesis
  before_genesis=$(digest "$proj/.genesis/GENESIS.md")

  run_genesis "$kit" "$proj"
  assert_rc 3
  assert_out_lacks "Nothing written."
  assert_unchanged "$proj/.genesis/GENESIS.md" "$before_genesis"
  assert_file_contains "$proj/.claude/skills/genesis-wrap-up/SKILL.md" "Skill addition in kit v2."
  assert_file_contains "$proj/.claude/skills/genesis-wrap-up/SKILL.md" "commit $(full_sha "$kit"),"
}

ALL_TESTS=(
  test_fresh_install_planning
  test_current_installation_is_noop
  test_older_pristine_install_gets_kit_update
  test_local_customization_is_preserved
  test_both_sides_changed_is_conflict
  test_conflict_blocks_all_writes
  test_local_does_not_block_unrelated_update
  test_new_install_uses_full_sha_provenance
  test_legacy_short_sha_provenance_still_updates
  test_unreachable_provenance_commit_is_conflict
  test_absent_provenance_stamp_is_conflict
  test_dirty_managed_source_blocks_everything
  test_dirty_unrelated_file_does_not_block
  test_unversioned_kit_blocks_install
  test_claude_md_block_appended_to_existing_file
  test_project_md_is_never_overwritten
  test_not_a_git_project_is_an_error
  test_missing_kit_is_an_error
)

# ---------------------------------------------------------------------------
# runner
# ---------------------------------------------------------------------------

PASSED=0
FAILED=0

run_one() {
  local name="$1"
  local log="$WORKDIR/$name.log"
  if (
    set -euo pipefail
    TEST_DIR="$WORKDIR/$name"
    mkdir -p "$TEST_DIR"
    "$name"
  ) > "$log" 2>&1; then
    PASSED=$((PASSED + 1))
    printf '  ok   %s\n' "$name"
  else
    FAILED=$((FAILED + 1))
    printf '  FAIL %s\n' "$name"
    sed 's/^/         /' "$log"
  fi
}

SELECTED=("$@")
if [ ${#SELECTED[@]} -eq 0 ]; then
  SELECTED=("${ALL_TESTS[@]}")
fi

printf 'Genesis kit tests (%s)\n' "$GENESIS_BIN"
for t in "${SELECTED[@]}"; do
  run_one "$t"
done

printf '\n%s passed, %s failed\n' "$PASSED" "$FAILED"
[ "$FAILED" -eq 0 ] || exit 1
exit 0
