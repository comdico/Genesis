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
  assert_plan "AGENTS.md" MISSING
  assert_plan ".genesis/GENESIS.md" MISSING
  assert_plan ".genesis/PROJECT.md" MISSING
  assert_plan ".claude/skills/genesis-wrap-up/SKILL.md" MISSING
  assert_plan ".agents/skills/genesis-wrap-up/SKILL.md" MISSING
  assert_out_contains "Summary: MISSING"

  # --check must not write anything.
  assert_file_absent "$proj/CLAUDE.md"
  assert_file_absent "$proj/AGENTS.md"
  assert_file_absent "$proj/.genesis"
  assert_file_absent "$proj/.claude"
  assert_file_absent "$proj/.agents"

  run_genesis "$kit" "$proj"
  assert_rc 0
  assert_out_contains "Summary: CURRENT"
  assert_file_exists "$proj/CLAUDE.md"
  assert_file_exists "$proj/AGENTS.md"
  assert_file_exists "$proj/.genesis/GENESIS.md"
  assert_file_exists "$proj/.genesis/PROJECT.md"
  assert_file_exists "$proj/.claude/skills/genesis-wrap-up/SKILL.md"
  assert_file_exists "$proj/.agents/skills/genesis-wrap-up/SKILL.md"

  # Managed files are stamped with the exact kit commit they came from.
  local sha
  sha=$(full_sha "$kit")
  assert_file_contains "$proj/.genesis/GENESIS.md" "<!-- Genesis kit source: commit $sha, installed "
  assert_file_contains "$proj/.claude/skills/genesis-wrap-up/SKILL.md" \
    "<!-- Genesis kit source: commit $sha, installed "
  assert_file_contains "$proj/.agents/skills/genesis-wrap-up/SKILL.md" \
    "<!-- Genesis kit source: commit $sha, installed "
  assert_file_lacks "$proj/.genesis/GENESIS.md" "GENESIS_SOURCE_PLACEHOLDER"
}

test_current_installation_is_noop() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0

  local before_genesis before_skill before_agent_skill before_claude before_agents
  before_genesis=$(digest "$proj/.genesis/GENESIS.md")
  before_skill=$(digest "$proj/.claude/skills/genesis-wrap-up/SKILL.md")
  before_agent_skill=$(digest "$proj/.agents/skills/genesis-wrap-up/SKILL.md")
  before_claude=$(digest "$proj/CLAUDE.md")
  before_agents=$(digest "$proj/AGENTS.md")

  run_genesis "$kit" "$proj" --check
  assert_rc 0
  assert_plan ".genesis/GENESIS.md" CURRENT
  assert_plan ".claude/skills/genesis-wrap-up/SKILL.md" CURRENT
  assert_plan ".agents/skills/genesis-wrap-up/SKILL.md" CURRENT
  assert_plan "CLAUDE.md" CURRENT
  assert_plan "AGENTS.md" CURRENT
  assert_plan ".genesis/PROJECT.md" CURRENT
  assert_out_contains "Summary: CURRENT"

  # Re-running the real thing is a genuine no-op: no rewritten headers.
  run_genesis "$kit" "$proj"
  assert_rc 0
  assert_unchanged "$proj/.genesis/GENESIS.md" "$before_genesis"
  assert_unchanged "$proj/.claude/skills/genesis-wrap-up/SKILL.md" "$before_skill"
  assert_unchanged "$proj/.agents/skills/genesis-wrap-up/SKILL.md" "$before_agent_skill"
  assert_unchanged "$proj/CLAUDE.md" "$before_claude"
  assert_unchanged "$proj/AGENTS.md" "$before_agents"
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
  assert_file_absent "$proj/AGENTS.md"
  assert_file_absent "$proj/.genesis"
  assert_file_absent "$proj/.claude"
  assert_file_absent "$proj/.agents"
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

# ---------------------------------------------------------------------------
# Phase 2: agent entry points (CLAUDE.md / AGENTS.md managed blocks)
# ---------------------------------------------------------------------------

test_agents_md_created_in_fresh_project() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"

  run_genesis "$kit" "$proj" --check
  assert_rc 5
  assert_plan "AGENTS.md" MISSING
  assert_file_absent "$proj/AGENTS.md"

  run_genesis "$kit" "$proj"
  assert_rc 0
  assert_file_exists "$proj/AGENTS.md"
  assert_block_count "$proj/AGENTS.md" 1
  # Thin entry point: it points at the canonical files, never restates them.
  assert_file_contains "$proj/AGENTS.md" ".genesis/GENESIS.md"
  assert_file_contains "$proj/AGENTS.md" ".genesis/PROJECT.md"
  assert_file_lacks "$proj/AGENTS.md" "The working cycle"
  # Codex has no @-import syntax; the block must tell it to read, not import.
  assert_file_lacks "$proj/AGENTS.md" "@.genesis/"
}

test_agents_md_existing_project_content_is_preserved() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  printf '# House rules\n\nRun the linter before pushing.\n' > "$proj/AGENTS.md"
  commit_all "$proj" "project: add AGENTS.md"
  # Byte snapshot of the project's own file, to compare against afterwards.
  local snapshot="$TEST_DIR/agents-before"
  cp "$proj/AGENTS.md" "$snapshot"

  run_genesis "$kit" "$proj" --check
  assert_rc 5
  assert_plan "AGENTS.md" MISSING

  run_genesis "$kit" "$proj"
  assert_rc 0
  assert_file_contains "$proj/AGENTS.md" "Run the linter before pushing."
  assert_block_count "$proj/AGENTS.md" 1
  # Everything the project already had survives verbatim, ahead of the block
  # (which is appended after a single separating blank line).
  assert_prefix_bytes "$proj/AGENTS.md" "$snapshot"
}

test_repeated_init_does_not_duplicate_blocks() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  printf '# House rules\n' > "$proj/AGENTS.md"
  commit_all "$proj" "project: add AGENTS.md"

  run_genesis "$kit" "$proj"
  assert_rc 0
  local a1 c1
  a1=$(digest "$proj/AGENTS.md")
  c1=$(digest "$proj/CLAUDE.md")

  run_genesis "$kit" "$proj" --check
  assert_rc 0
  assert_plan "AGENTS.md" CURRENT
  assert_plan "CLAUDE.md" CURRENT

  # Two further runs must be byte-for-byte no-ops, not appenders.
  run_genesis "$kit" "$proj"
  assert_rc 0
  run_genesis "$kit" "$proj"
  assert_rc 0
  assert_block_count "$proj/AGENTS.md" 1
  assert_block_count "$proj/CLAUDE.md" 1
  assert_unchanged "$proj/AGENTS.md" "$a1"
  assert_unchanged "$proj/CLAUDE.md" "$c1"
}

test_hand_edited_block_is_not_overwritten() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0

  hand_edit_block "$proj/AGENTS.md" "Also read docs/house-style.md."
  local before
  before=$(digest "$proj/AGENTS.md")

  # The kit's block has only ever had one version, so "the kit has not changed
  # since install" is provable: this is LOCAL, not an ambiguous CONFLICT.
  run_genesis "$kit" "$proj" --check
  assert_rc 3
  assert_plan "AGENTS.md" LOCAL
  assert_out_contains "Summary: DRIFT"

  run_genesis "$kit" "$proj"
  assert_rc 3
  assert_unchanged "$proj/AGENTS.md" "$before"
  assert_file_contains "$proj/AGENTS.md" "Also read docs/house-style.md."
}

test_pristine_older_block_gets_kit_update() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0

  # Project-owned content on *both* sides of the block, so the update has to
  # thread the needle rather than just rewrite the tail of the file.
  printf 'Project note after the Genesis block.\n' >> "$proj/AGENTS.md"
  local before_outside
  before_outside=$(outside_block_digest "$proj/AGENTS.md")

  edit_kit_block "$kit" "AGENTS.md.block" "Kit block, second version."

  run_genesis "$kit" "$proj" --check
  assert_rc 4
  assert_plan "AGENTS.md" UPDATE
  assert_out_contains "Summary: UPDATE"

  run_genesis "$kit" "$proj"
  assert_rc 0
  assert_file_contains "$proj/AGENTS.md" "Kit block, second version."
  assert_block_count "$proj/AGENTS.md" 1
  assert_file_contains "$proj/AGENTS.md" "Project note after the Genesis block."
  [ "$(outside_block_digest "$proj/AGENTS.md")" = "$before_outside" ] \
    || fail "project-owned content changed during a block update" "$(cat "$proj/AGENTS.md")"
}

test_hand_edited_block_with_changed_kit_is_conflict() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0

  # Both sides move: the install point is no longer knowable, so the run must
  # fail toward leaving it alone rather than guessing which version it began at.
  hand_edit_block "$proj/AGENTS.md" "Local block edit."
  edit_kit_block "$kit" "AGENTS.md.block" "Kit block, second version."
  local before
  before=$(digest "$proj/AGENTS.md")

  run_genesis "$kit" "$proj" --check
  assert_rc 3
  assert_plan "AGENTS.md" CONFLICT

  run_genesis "$kit" "$proj"
  assert_rc 3
  assert_out_contains "Nothing written."
  assert_unchanged "$proj/AGENTS.md" "$before"
  assert_file_lacks "$proj/AGENTS.md" "Kit block, second version."
}

test_duplicate_block_markers_fail_safely() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0

  # A second copy of the block: which one is Genesis's is not decidable.
  cat "$kit/install/AGENTS.md.block" >> "$proj/AGENTS.md"
  local before
  before=$(digest "$proj/AGENTS.md")

  run_genesis "$kit" "$proj" --check
  assert_rc 3
  assert_plan "AGENTS.md" CONFLICT
  assert_out_contains "duplicated, unpaired, or out of order"

  run_genesis "$kit" "$proj"
  assert_rc 3
  assert_out_contains "Nothing written."
  assert_unchanged "$proj/AGENTS.md" "$before"
}

test_unpaired_block_marker_fails_safely() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0

  # End marker deleted: the block has no determinable extent.
  grep -v '^<!-- Genesis: managed block end -->$' "$proj/AGENTS.md" > "$proj/AGENTS.md.tmp"
  mv "$proj/AGENTS.md.tmp" "$proj/AGENTS.md"
  local before
  before=$(digest "$proj/AGENTS.md")

  run_genesis "$kit" "$proj" --check
  assert_rc 3
  assert_plan "AGENTS.md" CONFLICT

  run_genesis "$kit" "$proj"
  assert_rc 3
  assert_unchanged "$proj/AGENTS.md" "$before"
}

test_claude_md_content_outside_block_is_byte_preserved() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  printf '# Project rules\n\nKeep these exactly.\n' > "$proj/CLAUDE.md"
  commit_all "$proj" "project: add CLAUDE.md"

  run_genesis "$kit" "$proj"
  assert_rc 0
  printf '\n## Trailing project section\n\nAlso keep this.\n' >> "$proj/CLAUDE.md"
  local before_outside
  before_outside=$(outside_block_digest "$proj/CLAUDE.md")

  edit_kit_block "$kit" "CLAUDE.md.block" "Second version of the Claude block."

  run_genesis "$kit" "$proj"
  assert_rc 0
  assert_file_contains "$proj/CLAUDE.md" "Second version of the Claude block."
  assert_file_contains "$proj/CLAUDE.md" "Keep these exactly."
  assert_file_contains "$proj/CLAUDE.md" "Also keep this."
  assert_block_count "$proj/CLAUDE.md" 1
  [ "$(outside_block_digest "$proj/CLAUDE.md")" = "$before_outside" ] \
    || fail "project-owned CLAUDE.md content changed" "$(cat "$proj/CLAUDE.md")"
}

test_claude_block_still_uses_working_imports() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0

  # Phase 2 must not have replaced Claude's working @ imports.
  assert_file_contains "$proj/CLAUDE.md" "@.genesis/GENESIS.md"
  assert_file_contains "$proj/CLAUDE.md" "@.genesis/PROJECT.md"
}

test_dirty_block_source_blocks_everything() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"

  # Without a committed block source there is no history to judge the block
  # lifecycle against, so nothing may be installed from it.
  printf 'Uncommitted kit block edit.\n' >> "$kit/install/AGENTS.md.block"

  run_genesis "$kit" "$proj" --check
  assert_rc 6
  assert_plan "AGENTS.md" BLOCKED
  assert_out_contains "Summary: BLOCKED"

  run_genesis "$kit" "$proj"
  assert_rc 6
  assert_out_contains "Nothing written."
  assert_file_absent "$proj/AGENTS.md"
  assert_file_absent "$proj/CLAUDE.md"
  assert_file_absent "$proj/.genesis"
}

# ---------------------------------------------------------------------------
# Phase 2: cross-agent skill provisioning
# ---------------------------------------------------------------------------

test_fresh_install_creates_both_skill_copies() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"

  run_genesis "$kit" "$proj" --check
  assert_rc 5
  assert_plan ".claude/skills/genesis-wrap-up/SKILL.md" MISSING
  assert_plan ".agents/skills/genesis-wrap-up/SKILL.md" MISSING

  run_genesis "$kit" "$proj"
  assert_rc 0
  local claude_skill agents_skill sha
  claude_skill="$proj/.claude/skills/genesis-wrap-up/SKILL.md"
  agents_skill="$proj/.agents/skills/genesis-wrap-up/SKILL.md"
  assert_file_exists "$claude_skill"
  assert_file_exists "$agents_skill"

  # One canonical skill, two deployments: identical content, same provenance.
  assert_same_canonical_skill "$claude_skill" "$agents_skill"
  sha=$(full_sha "$kit")
  assert_file_contains "$claude_skill" "<!-- Genesis kit source: commit $sha, installed "
  assert_file_contains "$agents_skill" "<!-- Genesis kit source: commit $sha, installed "
  assert_file_lacks "$agents_skill" "GENESIS_SOURCE_PLACEHOLDER"
}

test_pre_phase2_project_gains_codex_support_safely() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0

  # Reproduce a project installed before Phase 2: Claude's surfaces exist and
  # are pristine; the Codex ones were never installed at all.
  rm -rf "$proj/.agents" "$proj/AGENTS.md"
  local claude_before block_before
  claude_before=$(digest "$proj/.claude/skills/genesis-wrap-up/SKILL.md")
  block_before=$(digest "$proj/CLAUDE.md")

  # Missing Codex support is an incomplete install, never evidence of drift.
  run_genesis "$kit" "$proj" --check
  assert_rc 5
  assert_out_contains "Summary: MISSING"
  assert_plan "AGENTS.md" MISSING
  assert_plan ".agents/skills/genesis-wrap-up/SKILL.md" MISSING
  assert_plan "CLAUDE.md" CURRENT
  assert_plan ".claude/skills/genesis-wrap-up/SKILL.md" CURRENT

  run_genesis "$kit" "$proj"
  assert_rc 0
  assert_out_contains "Summary: CURRENT"
  assert_file_exists "$proj/AGENTS.md"
  assert_file_exists "$proj/.agents/skills/genesis-wrap-up/SKILL.md"
  # The upgrade must not disturb the Claude side it found already correct.
  assert_unchanged "$proj/.claude/skills/genesis-wrap-up/SKILL.md" "$claude_before"
  assert_unchanged "$proj/CLAUDE.md" "$block_before"
  assert_same_canonical_skill \
    "$proj/.claude/skills/genesis-wrap-up/SKILL.md" \
    "$proj/.agents/skills/genesis-wrap-up/SKILL.md"
}

test_kit_update_updates_both_pristine_skill_copies() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0

  printf '\nSkill addition in kit v2.\n' >> "$kit/install/skills/genesis-wrap-up/SKILL.md"
  commit_all "$kit" "kit: v2"
  local v2
  v2=$(full_sha "$kit")

  run_genesis "$kit" "$proj" --check
  assert_rc 4
  assert_plan ".claude/skills/genesis-wrap-up/SKILL.md" UPDATE
  assert_plan ".agents/skills/genesis-wrap-up/SKILL.md" UPDATE

  run_genesis "$kit" "$proj"
  assert_rc 0
  local f
  for f in "$proj/.claude/skills/genesis-wrap-up/SKILL.md" \
           "$proj/.agents/skills/genesis-wrap-up/SKILL.md"; do
    assert_file_contains "$f" "Skill addition in kit v2."
    assert_file_contains "$f" "commit $v2,"
  done
  assert_same_canonical_skill \
    "$proj/.claude/skills/genesis-wrap-up/SKILL.md" \
    "$proj/.agents/skills/genesis-wrap-up/SKILL.md"
}

test_one_customized_skill_copy_is_preserved() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0

  # Customizing one deployment must not propagate to, or damage, the other.
  printf '\nClaude-side local customization.\n' >> "$proj/.claude/skills/genesis-wrap-up/SKILL.md"
  local claude_before agents_before
  claude_before=$(digest "$proj/.claude/skills/genesis-wrap-up/SKILL.md")
  agents_before=$(digest "$proj/.agents/skills/genesis-wrap-up/SKILL.md")

  run_genesis "$kit" "$proj" --check
  assert_rc 3
  assert_plan ".claude/skills/genesis-wrap-up/SKILL.md" LOCAL
  assert_plan ".agents/skills/genesis-wrap-up/SKILL.md" CURRENT

  run_genesis "$kit" "$proj"
  assert_rc 3
  assert_unchanged "$proj/.claude/skills/genesis-wrap-up/SKILL.md" "$claude_before"
  assert_unchanged "$proj/.agents/skills/genesis-wrap-up/SKILL.md" "$agents_before"
  assert_file_contains "$proj/.claude/skills/genesis-wrap-up/SKILL.md" \
    "Claude-side local customization."
  assert_file_lacks "$proj/.agents/skills/genesis-wrap-up/SKILL.md" \
    "Claude-side local customization."
}

test_skill_conflict_retains_transaction_safety() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0

  # One deployment conflicts; the other would have been a perfectly safe
  # UPDATE. Phase 1's transaction rule must still write neither.
  printf '\nClaude-side local customization.\n' >> "$proj/.claude/skills/genesis-wrap-up/SKILL.md"
  printf '\nSkill addition in kit v2.\n' >> "$kit/install/skills/genesis-wrap-up/SKILL.md"
  commit_all "$kit" "kit: v2"

  local claude_before agents_before
  claude_before=$(digest "$proj/.claude/skills/genesis-wrap-up/SKILL.md")
  agents_before=$(digest "$proj/.agents/skills/genesis-wrap-up/SKILL.md")

  run_genesis "$kit" "$proj" --check
  assert_rc 3
  assert_plan ".claude/skills/genesis-wrap-up/SKILL.md" CONFLICT
  assert_plan ".agents/skills/genesis-wrap-up/SKILL.md" UPDATE

  run_genesis "$kit" "$proj"
  assert_rc 3
  assert_out_contains "Nothing written."
  assert_unchanged "$proj/.claude/skills/genesis-wrap-up/SKILL.md" "$claude_before"
  assert_unchanged "$proj/.agents/skills/genesis-wrap-up/SKILL.md" "$agents_before"
  assert_file_lacks "$proj/.agents/skills/genesis-wrap-up/SKILL.md" "Skill addition in kit v2."
}

test_canonical_skill_is_tool_neutral() {
  local kit="$TEST_DIR/kit"
  new_kit "$kit"
  local src="$kit/install/skills/genesis-wrap-up/SKILL.md"

  # One logical skill deployed to both agents: its text must not name, or
  # assume the file layout of, either one.
  local hit
  hit=$(grep -nEi 'claude|codex|\.claude/|\.agents/' "$src" || true)
  [ -z "$hit" ] || fail "canonical skill is not tool-neutral" "$hit"
}

# ---------------------------------------------------------------------------
# Phase 3: what belongs in the always-loaded core vs. in a skill
# ---------------------------------------------------------------------------

test_core_keeps_always_on_invariants() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0
  local core="$proj/.genesis/GENESIS.md"

  # The rules that must constrain every task, whatever the task is. Asserted
  # semantically: the wording may improve, the requirement may not vanish.
  assert_file_contains "$core" ".genesis/PROJECT.md"
  assert_file_matches "$core" 'not a substitute|rather than (reading|a summary)|maps' \
    "summaries are maps, not substitutes for the live sources"
  assert_file_matches "$core" 'compact' "the context compaction rule"
  assert_file_matches "$core" 're-?read the live' "re-reading live sources after compaction"
  assert_file_matches "$core" 'intended result' "stating the concrete intended result"
  assert_file_matches "$core" 'no silent decisions|silent choices' "decision discipline"
  assert_file_matches "$core" 'downstream consequence' "consequence review before implementing"
  assert_file_matches "$core" 'smallest coherent change' "smallest coherent change"
  assert_file_matches "$core" 'unrelated' "preserving unrelated work"
  assert_file_matches "$core" "real verification|project's real verification" \
    "using the project's real verification"
  assert_file_matches "$core" 'proven, inferred, or still unverified' \
    "proven / inferred / unverified reporting"
  assert_file_matches "$core" 'only when authorized|only when the user has authorized' \
    "commit authorization"
  assert_file_matches "$core" 'never publish, deploy' \
    "no external side effect merely because implementation is finished"

  # Core must still name the skill that carries the end-of-work procedure,
  # and must send the agent to the installed skill file when the skill is not
  # surfaced automatically — a pointer nobody can act on is not a pointer.
  assert_file_contains "$core" "genesis-wrap-up"
  assert_file_matches "$core" 'genesis-wrap-up/SKILL\.md' \
    "where to read the wrap-up procedure when the skill does not surface"
}

test_core_does_not_duplicate_wrap_up_procedure() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0
  local core="$proj/.genesis/GENESIS.md"
  local skill="$proj/.claude/skills/genesis-wrap-up/SKILL.md"

  # The ordered end-of-work checklist lives in exactly one place. Each step
  # is checked as moved, not merely deleted: absent from core, present in the
  # installed skill.
  local step
  for step in 'adversarial' 'git status' 'git diff' 'slowed or misled'; do
    assert_file_not_matches "$core" "$step" "wrap-up step '$step' duplicated in core"
    assert_file_matches "$skill" "$step" "wrap-up step '$step' missing from the skill"
  done
  assert_file_not_matches "$core" 'honesty gate' "the skill's honesty gate duplicated in core"
  assert_file_matches "$skill" 'honesty gate' "the skill's honesty gate"

  # Core states the requirement instead, and points at the skill for the how.
  assert_file_matches "$core" 'genesis-wrap-up' "the pointer to the wrap-up skill"
}

test_core_has_no_design_history_or_machine_local_paths() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0
  local core="$proj/.genesis/GENESIS.md"

  # An installed working method is read on every task in someone else's
  # project: it must not carry a path that only exists on the kit author's
  # machine, nor Genesis's own design history.
  assert_file_not_matches "$core" '(~|/Users|/home)/' "a machine-local absolute path"
  assert_file_not_matches "$core" 'legacy' "a pointer to the legacy design"
  assert_file_not_matches "$core" 'bmad' "BMAD-specific runtime instruction"
}

test_wrap_up_skill_stays_end_of_work_scoped() {
  local kit="$TEST_DIR/kit"
  new_kit "$kit"
  local src="$kit/install/skills/genesis-wrap-up/SKILL.md"

  # Frontmatter has to stay well-formed and single-keyed for either agent to
  # discover the skill at all: one opening/closing fence, one description.
  [ "$(sed -n '1p' "$src")" = "---" ] || fail "skill does not open with frontmatter" "$(head -3 "$src")"
  local fences descriptions
  fences=$(grep -c '^---$' "$src" || true)
  descriptions=$(grep -c '^description: ' "$src" || true)
  [ "$fences" = "2" ] || fail "expected exactly 2 frontmatter fences, got $fences" "$(head -8 "$src")"
  [ "$descriptions" = "1" ] \
    || fail "expected exactly 1 single-line description key, got $descriptions" "$(head -8 "$src")"

  # It is an end-of-work skill: it must describe the moment work concludes,
  # and must not invite firing throughout ordinary implementation.
  local desc
  desc=$(grep '^description: ' "$src")
  printf '%s\n' "$desc" | grep -qEi 'conclud|ending|end-of-work|finish' \
    || fail "skill description does not name the end of work as its trigger" "$desc"
  printf '%s\n' "$desc" | grep -qEi 'not a mid-|not .* while it is under way' \
    || fail "skill description does not exclude mid-implementation use" "$desc"
}

test_wrap_up_skill_states_its_substantive_steps() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0

  # Core states the finishing *requirement* and deliberately does not repeat
  # the procedure, so the deployed skill is the only place these steps exist.
  # A step that quietly disappears from here disappears from Genesis. Asserted
  # against the installed copy: a step that does not survive installation does
  # not close out anyone's work.
  local skill="$proj/.claude/skills/genesis-wrap-up/SKILL.md"

  # Verification is the project's own, and its result has to be observed
  # rather than assumed.
  assert_text_matches "$skill" "real project verification|project.{0,3}s real verification" \
    "that the skill runs the project's own real verification"
  assert_file_contains "$skill" ".genesis/PROJECT.md"
  assert_text_matches "$skill" 'did not actually observe' \
    "that a result nobody observed may not be reported"

  # The three-way distinction, not merely "report honestly".
  assert_text_matches "$skill" 'proven[^.]{0,20}inferred[^.]{0,30}unverified' \
    "proven / inferred / unverified reporting"

  # A commit is authorized, never a consequence of having finished.
  assert_text_matches "$skill" 'only when[^.]{0,40}authoriz' \
    "that a commit happens only when the user has authorized it"
  assert_text_matches "$skill" 'never publish, deploy|publish, deploy, or push' \
    "that publishing is never a side effect of wrapping up"

  # What the closing report must actually contain. Each element separately:
  # "report honestly" with no contents is the failure this guards.
  assert_text_matches "$skill" 'what changed' "that the report says what changed"
  assert_text_matches "$skill" 'what was verified' "that the report says what was verified"
  assert_text_matches "$skill" 'remains open|remains unresolved|still (open|unresolved)' \
    "that the report says what remains unresolved"
  assert_text_matches "$skill" 'anything was committed' \
    "that the report says whether anything was committed"
}

test_wrap_up_skill_surfaces_harness_friction_without_steering() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0
  local skill="$proj/.claude/skills/genesis-wrap-up/SKILL.md"
  local core="$proj/.genesis/GENESIS.md"

  # The trigger is the working method itself getting in the way of the work —
  # the one signal about the harness that otherwise dies with the session.
  assert_text_matches "$skill" 'slowed or misled' \
    "that friction with Genesis or the project's context is reported"

  # Bound to what this session actually hit. A standing invitation to critique
  # Genesis produces opinion, and an opinion is not a sensor reading.
  assert_text_matches "$skill" 'this session' "that the report is bound to this session"
  assert_text_matches "$skill" 'not a review of genesis|not a guess at what might' \
    "that speculation about Genesis is excluded"
  assert_text_matches "$skill" 'say nothing here|nothing got in the way' \
    "that silence is correct when nothing got in the way"

  # The steering boundary. Observing a problem authorizes surfacing it and
  # asking — never changing the control that caused it.
  assert_text_matches "$skill" 'ask whether the user' \
    "that the agent asks rather than decides"
  assert_text_matches "$skill" 'do not change genesis' \
    "that the agent does not change Genesis because a problem was observed"
  assert_text_matches "$skill" 'not authorization' \
    "that encountering a problem is not authorization to fix its cause"
  assert_text_matches "$skill" 'decision[^.]{0,60}is the user' \
    "that the steering decision belongs to the user"

  # And it must not read as licence to stop self-correcting the current work.
  assert_text_matches "$skill" 'working cycle, not a change to the harness|correcting the work' \
    "that correcting the work in hand stays ordinary"

  # Task-triggered only. None of this belongs in the always-loaded file.
  assert_text_not_matches "$core" 'slowed or misled|steering' \
    "the harness-friction step leaking into the always-loaded core"
}

# ---------------------------------------------------------------------------
# Phase 4: the project-local context contract (.genesis/PROJECT.md)
# ---------------------------------------------------------------------------

test_fresh_init_installs_the_project_map() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0
  local pm="$proj/.genesis/PROJECT.md"
  assert_file_exists "$pm"

  # A fresh copy is exactly the kit's current template — no stamping, no
  # rewriting, nothing the kit will later claim ownership of.
  assert_files_identical "$pm" "$kit/install/PROJECT.md.template"

  # Every concern the contract promises has a home. Structural on purpose:
  # the wording of a heading may improve, the home may not disappear.
  assert_section "$pm" 'purpose' "purpose"
  assert_section "$pm" 'scope and boundaries|boundaries' "scope and boundaries"
  assert_section "$pm" 'architecture' "architecture"
  assert_section "$pm" 'paths' "important paths"
  assert_section "$pm" 'commands' "commands"
  assert_section "$pm" 'verification' "verification"
  assert_section "$pm" 'constraints' "constraints and conventions"
  assert_section "$pm" 'external authorit' "external authorities"
  assert_section "$pm" 'dependenc' "external dependencies and adjacent systems"
  assert_section "$pm" 'operating rules' "project-local operating rules"
  assert_section "$pm" 'git' "git and workflow conventions"

  # It has to be obvious what is authoring guidance, that an irrelevant
  # section should be deleted outright, and that none of it may be left to
  # harden into project content.
  assert_text_matches "$pm" 'authoring prompt' "that the prompts are prompts"
  assert_text_matches "$pm" 'delete the whole section' \
    "that an inapplicable section should be deleted, not left empty"
  assert_text_matches "$pm" 'delete these' "that the header guidance is itself temporary"

  # Prompts are greppable, which is what makes an unfilled section findable
  # in an adopted project.
  grep -qE '^_' "$pm" || fail "no greppable authoring prompts in the template" "$(cat "$pm")"
}

test_project_map_carries_no_live_state() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0
  local pm="$proj/.genesis/PROJECT.md"

  # The removed field, and every field that would reintroduce it under
  # another name. These are hand-maintained state with nothing keeping them
  # current; Git, the tracker, and the session carry live state instead.
  assert_text_not_matches "$pm" 'current workstream' "the removed Current workstream field"
  local field
  for field in 'current workstream' 'current status' 'current task' 'current sprint' \
               'percent complete' 'progress' 'task list' 'todo' 'status update' 'roadmap'; do
    assert_no_section "$pm" "$field" "a transient '$field' field"
  done

  # And it says where live state actually belongs, so the absence reads as a
  # decision rather than an omission someone should helpfully fix.
  assert_text_matches "$pm" 'git' "that Git carries live state"
  assert_text_matches "$pm" 'issue tracker|tracker' "that a tracker carries live state"
  assert_text_matches "$pm" 'map' "that the file is a map"
}

test_project_map_template_is_universal() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0
  local pm="$proj/.genesis/PROJECT.md"

  # The template is installed into other people's projects: it must not carry
  # a path from one machine, or the name of one person's systems. Every
  # example in it has to be a category, not an instance.
  assert_text_not_matches "$pm" '(~|/Users|/home)/' "a machine-local absolute path"
  assert_text_not_matches "$pm" '_knowledge' "a hardcoded _Knowledge path"
  local name
  for name in 'grainpress' 'obsidian' 'ghost' 'confluence' 'jira' 'figma' 'bmad'; do
    assert_text_not_matches "$pm" "$name" "a hardcoded reference to $name"
  done
}

test_project_map_separates_authorities_from_dependencies() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0
  local pm="$proj/.genesis/PROJECT.md"

  # Two different relationships to something outside the repository, and an
  # agent acts differently on each: read the authority before deciding; do
  # not assume you may change the dependency.
  assert_section "$pm" 'external authorit' "external authorities"
  assert_section "$pm" 'dependenc' "external dependencies"
  assert_text_matches "$pm" 'authoritative for' "what an authority is authoritative for"
  assert_text_matches "$pm" 'not owned by this repository|owned elsewhere' \
    "that an authority is not owned here"
  assert_text_matches "$pm" 'does not govern|not govern' \
    "that a dependency is not governed by this project"
  assert_text_matches "$pm" 'can be both' "that a system can be an authority and a dependency"

  # Pointing, not copying: the whole reason the distinction exists.
  assert_text_matches "$pm" 'never copy|point to them' \
    "that external content is pointed at, not copied in"
}

test_project_map_homes_project_local_rules() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0
  local pm="$proj/.genesis/PROJECT.md"

  # Project-specific agent/workflow rules need a legitimate home that is not
  # the project's copy of the working method — and it has to be for durable
  # rules, not this week's instructions.
  assert_section "$pm" 'operating rules' "project-local operating rules"
  assert_text_matches "$pm" 'independent review|review' "review requirements as an example"
  assert_text_matches "$pm" 'durable' "that only durable rules belong there"
  assert_text_matches "$pm" 'not the universal genesis method|genesis working method already applies' \
    "that Genesis-wide behavior does not belong in the project map"
}

test_project_map_avoids_project_hierarchy_semantics() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0
  local pm="$proj/.genesis/PROJECT.md"

  # No inheritance model has been designed yet, so the template must not imply
  # one — and must not let a listed neighbour be read as governing this
  # project.
  local word
  for word in 'parent' 'child' 'inherit' 'sub-project' 'subproject' 'hierarch' 'roll-?up' 'registry'; do
    assert_text_not_matches "$pm" "$word" "project-hierarchy vocabulary ('$word')"
  done
  assert_text_matches "$pm" 'in charge of the other|describe only this project' \
    "that naming another system implies no governance either way"
}

test_nested_project_gets_no_inherited_context() {
  local kit="$TEST_DIR/kit" outer="$TEST_DIR/outer" plain="$TEST_DIR/plain"
  new_kit "$kit"
  new_project "$outer"
  new_project "$plain"

  # An adopted project that physically contains another adopted project. If
  # any parent discovery, inheritance, or child registration had crept in,
  # this is where it would show.
  run_genesis "$kit" "$outer"
  assert_rc 0
  printf '# Outer project map\n\n## Purpose\n\nThe containing project.\n' \
    > "$outer/.genesis/PROJECT.md"
  commit_all "$outer" "outer: adopt genesis"
  local outer_before="$TEST_DIR/outer-map-before"
  cp "$outer/.genesis/PROJECT.md" "$outer_before"
  local outer_dir_before
  outer_dir_before=$(cd "$outer" && find .genesis .claude .agents -type f | sort)

  local inner="$outer/inner"
  new_project "$inner"
  run_genesis "$kit" "$inner"
  assert_rc 0
  run_genesis "$kit" "$plain"
  assert_rc 0

  # The nested project is installed exactly as a standalone one: same files,
  # and a project map that is the plain template rather than anything
  # derived from the project it happens to sit inside.
  local inner_files plain_files
  inner_files=$(cd "$inner" && find .genesis .claude .agents -type f | sort)
  plain_files=$(cd "$plain" && find .genesis .claude .agents -type f | sort)
  [ "$inner_files" = "$plain_files" ] \
    || fail "nested project received a different file set than a standalone one" \
      "$(diff <(printf '%s\n' "$plain_files") <(printf '%s\n' "$inner_files") || true)"
  assert_files_identical "$inner/.genesis/PROJECT.md" "$plain/.genesis/PROJECT.md"
  assert_files_identical "$inner/.genesis/PROJECT.md" "$kit/install/PROJECT.md.template"
  assert_file_lacks "$inner/.genesis/PROJECT.md" "The containing project."

  # And the containing project learns nothing about it: no registration, no
  # rollup, no new file anywhere in its Genesis surfaces.
  assert_files_identical "$outer/.genesis/PROJECT.md" "$outer_before"
  [ "$(cd "$outer" && find .genesis .claude .agents -type f | sort)" = "$outer_dir_before" ] \
    || fail "installing a nested project changed the containing project's Genesis files"
}

test_commands_and_verification_are_project_facts() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0
  local pm="$proj/.genesis/PROJECT.md"

  # The commands are whatever this project really has — the failure mode is
  # an agent running the command a project like this usually has.
  assert_section "$pm" 'commands' "commands"
  assert_text_matches "$pm" 'project facts, not genesis defaults|not genesis defaults' \
    "that commands are project facts rather than Genesis defaults"
  assert_text_matches "$pm" 'today' "that the commands are the ones that work now"

  # Verification is a separate question from the command list, and may be
  # deleted when the commands genuinely answer it.
  assert_section "$pm" 'verification' "verification"
  assert_text_matches "$pm" 'proves a change works' "what verification means here"
  assert_text_not_matches "$pm" 'adversarial|honesty gate' \
    "the wrap-up procedure duplicated into the project map"
}

test_filled_project_map_survives_template_change() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0

  # A project map filled in against an *older* template, including a section
  # the current template no longer ships. Migration is a deliberate human
  # edit; nothing here may do it for them, or nag by rewriting the file.
  cat > "$proj/.genesis/PROJECT.md" <<'MAP'
# Project context — legacy shape

## Purpose

An existing project, written against the previous template.

## Current workstream

Something transient that the current template no longer has a home for.

## Verification commands

- `make check`
MAP
  local snapshot="$TEST_DIR/project-map-before"
  cp "$proj/.genesis/PROJECT.md" "$snapshot"

  # The kit's template moves on underneath it.
  printf '\n## Added in kit v2\n\n_A brand new section._\n' >> "$kit/install/PROJECT.md.template"
  commit_all "$kit" "kit: redesign the project map template"

  run_genesis "$kit" "$proj" --check
  assert_rc 0
  assert_plan ".genesis/PROJECT.md" CURRENT
  assert_out_contains "project-owned"

  run_genesis "$kit" "$proj"
  assert_rc 0
  run_genesis "$kit" "$proj"
  assert_rc 0

  # Byte for byte, not merely "still has my content".
  assert_files_identical "$proj/.genesis/PROJECT.md" "$snapshot"
  assert_file_lacks "$proj/.genesis/PROJECT.md" "Added in kit v2"
  assert_file_contains "$proj/.genesis/PROJECT.md" "Current workstream"
}

test_unfilled_project_map_prompts_are_reported() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0
  local pm="$proj/.genesis/PROJECT.md"

  # A freshly created map is the template, so every authoring prompt is still
  # in it. This is the case a human most needs to see, and the one that
  # otherwise reports exactly like a finished map.
  local n
  n=$(grep -c '^_' "$pm")
  [ "$n" -gt 1 ] || fail "fixture template ships no authoring prompts to detect" "$(cat "$pm")"
  local before
  before=$(digest "$pm")

  run_genesis "$kit" "$proj" --check
  # Information, not a state and not a verdict: still CURRENT, still exit 0,
  # still described as the project's.
  assert_rc 0
  assert_plan ".genesis/PROJECT.md" CURRENT
  assert_out_contains "Summary: CURRENT"
  assert_out_contains "project-owned"
  assert_out_contains "$n possible unfilled authoring prompts detected"

  # "possible" is not decoration: the check finds prompts the template
  # shipped, and never claims the map is incomplete or wrong.
  assert_out_contains "possible unfilled"

  # A real run reports the same thing and still does not touch the file.
  assert_unchanged "$pm" "$before"
  run_genesis "$kit" "$proj"
  assert_rc 0
  assert_out_contains "$n possible unfilled authoring prompts detected"
  assert_unchanged "$pm" "$before"
}

test_authored_project_map_reports_normally() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0
  local pm="$proj/.genesis/PROJECT.md"

  # A map whose prompts have all been replaced by real content is an ordinary
  # project-owned file, and must not acquire a nag.
  cat > "$pm" <<'MAP'
# Project context

## Purpose

A real project, with every authoring prompt replaced by real content.

## Commands

- `make test`
MAP

  run_genesis "$kit" "$proj" --check
  assert_rc 0
  assert_plan ".genesis/PROJECT.md" CURRENT
  assert_out_contains "project-owned; genesis init never overwrites this"
  assert_out_lacks "possible unfilled"

  # One prompt left behind — the ordinary half-migrated case — is reported,
  # and reported as one.
  printf '\n## Verification\n\n_A section nobody got to._\n' >> "$pm"
  run_genesis "$kit" "$proj" --check
  assert_rc 0
  assert_plan ".genesis/PROJECT.md" CURRENT
  assert_out_contains "1 possible unfilled authoring prompt detected"
  assert_out_lacks "prompts detected"
}

test_core_states_the_project_map_contract() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0
  local core="$proj/.genesis/GENESIS.md"

  # Core has to say what kind of thing the project map is, so an agent knows
  # how much weight to put on it: a map, possibly incomplete or stale, whose
  # pointers outrank its summaries.
  assert_file_contains "$core" ".genesis/PROJECT.md"
  assert_text_matches "$core" 'maps|map' "that the project map is a map"
  assert_text_matches "$core" 'incomplete or out of date|incomplete or stale' \
    "that the project map may be incomplete or stale"
  assert_text_matches "$core" 'live source wins|live file it points to' \
    "that the live source outranks the summary"
  assert_text_matches "$core" 'follow its pointers|pointers' \
    "that an agent should follow the map's pointers"

  # But core must not become a second copy of the template.
  local heading
  for heading in 'external authorit' 'external dependenc' 'operating rules' \
                 'important paths' 'scope and boundaries'; do
    assert_no_section "$core" "$heading" "a project map section duplicated into core"
    assert_text_not_matches "$core" "$heading" "project map template text duplicated into core"
  done
}


# ---------------------------------------------------------------------------
# repository state check and Git hooks
# ---------------------------------------------------------------------------

test_state_check_and_hooks_are_installed_executable() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj" sha f
  new_kit "$kit"
  new_project "$proj"

  run_genesis "$kit" "$proj" --check
  assert_plan ".genesis/bin/genesis-state" MISSING
  for f in post-checkout post-merge post-commit pre-push; do
    assert_plan ".git/hooks/$f" MISSING
  done
  assert_file_absent "$proj/.genesis"
  assert_file_absent "$proj/.git/hooks/post-checkout"

  run_genesis "$kit" "$proj"
  assert_rc 0
  sha=$(full_sha "$kit")
  for f in .genesis/bin/genesis-state .git/hooks/post-checkout .git/hooks/post-merge \
           .git/hooks/post-commit .git/hooks/pre-push; do
    assert_file_exists "$proj/$f"
    [ -x "$proj/$f" ] || fail "installed file is not executable: $f"
    assert_file_contains "$proj/$f" "# Genesis kit source: commit $sha, installed "
    assert_file_lacks "$proj/$f" "GENESIS_SOURCE_PLACEHOLDER"
  done

  run_genesis "$kit" "$proj" --check
  assert_rc 0
  assert_plan ".genesis/bin/genesis-state" CURRENT
  assert_plan ".git/hooks/pre-push" CURRENT
}

test_script_stamp_supports_update_and_local_edit() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj" script
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0
  script="$proj/.genesis/bin/genesis-state"

  # A kit change to a pristine installed script is a safe update, and the
  # update keeps it executable.
  printf '# kit v2 note\n' >> "$kit/install/bin/genesis-state"
  commit_all "$kit" "kit: change state check"
  run_genesis "$kit" "$proj" --check
  assert_rc 4
  assert_plan ".genesis/bin/genesis-state" UPDATE
  run_genesis "$kit" "$proj"
  assert_rc 0
  assert_file_contains "$script" "# kit v2 note"
  assert_file_contains "$script" "# Genesis kit source: commit $(full_sha "$kit"), installed "
  [ -x "$script" ] || fail "updated script lost its executable bit"

  # A hand-edit with no kit change since is LOCAL: reported, never overwritten.
  printf '# local tweak\n' >> "$script"
  local before
  before=$(digest "$script")
  run_genesis "$kit" "$proj"
  assert_rc 3
  assert_plan ".genesis/bin/genesis-state" LOCAL
  assert_unchanged "$script" "$before"
}

test_foreign_git_hook_is_left_untouched_without_blocking() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj" hook before
  new_kit "$kit"
  new_project "$proj"
  hook="$proj/.git/hooks/post-checkout"
  printf '#!/bin/sh\necho "the project'"'"'s own hook"\n' > "$hook"
  chmod +x "$hook"
  before=$(digest "$hook")

  # Preserving a project's own hook is the intended outcome, not drift: the
  # run succeeds, and the coverage it costs is named.
  run_genesis "$kit" "$proj" --check
  assert_rc 5
  assert_plan ".git/hooks/post-checkout" FOREIGN
  assert_out_contains "Preserved: 1 existing Git hook(s) Genesis did not install: .git/hooks/post-checkout"
  run_genesis "$kit" "$proj"
  assert_rc 0
  assert_plan ".git/hooks/post-checkout" FOREIGN
  assert_out_contains "Summary: CURRENT"
  assert_out_lacks "DRIFT"
  assert_out_contains "Preserved: 1 existing Git hook(s) Genesis did not install: .git/hooks/post-checkout"
  assert_out_contains "Their Genesis warnings are not"
  assert_unchanged "$hook" "$before"
  [ -x "$hook" ] || fail "the preserved hook lost its executable bit"
  run_genesis "$kit" "$proj" --check
  assert_rc 0
  assert_out_contains "Summary: CURRENT"
  assert_out_contains "Preserved: 1 existing Git hook(s)"
  assert_unchanged "$hook" "$before"
  # Not a CONFLICT: everything else still installed.
  assert_file_exists "$proj/.genesis/GENESIS.md"
  assert_file_exists "$proj/.genesis/bin/genesis-state"
  assert_file_exists "$proj/.git/hooks/post-merge"
  # Git's own samples are never mistaken for hooks.
  assert_file_exists "$proj/.git/hooks/pre-push.sample"
}

test_checkout_of_a_stale_branch_warns() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_released_project "$proj" "$kit"
  release_past_old_branch "$proj"

  OUT=$(git -C "$proj" switch old 2>&1)
  assert_out_contains "genesis: old does not contain released origin/main"
  assert_out_contains "older versions of 1 file(s): routes.yaml"
  # The actionable instruction is the last line, so `| tail -1` keeps it.
  printf '%s\n' "$OUT" | tail -1 | grep -qF "git merge --ff-only origin/main" \
    || fail "the catch-up command is not the last line" "$OUT"

  # A file checkout changes no branch and says nothing.
  OUT=$(git -C "$proj" checkout -- README.md 2>&1)
  assert_out_lacks "genesis:"
  # Up to date: nothing to say.
  OUT=$(git -C "$proj" switch main 2>&1)
  assert_out_lacks "genesis:"
  # GENESIS_QUIET silences hooks (the release script's own merges).
  OUT=$(GENESIS_QUIET=1 git -C "$proj" switch old 2>&1)
  assert_out_lacks "genesis:"
}

# A PATH with Git and jq but no genesis command, so the hooks' fallback to
# $HOME/.local/bin/genesis — or to nothing — can be exercised.
path_without_genesis() {
  local d dirs="/usr/bin:/bin"
  for d in "$(dirname "$(command -v git)")" "$(dirname "$(command -v jq)")"; do
    dirs="$d:$dirs"
  done
  PATH="$dirs" command -v genesis >/dev/null 2>&1 && fail "genesis is in the system PATH; cannot test the fallback"
  printf '%s\n' "$dirs"
}

test_checkout_of_a_branch_from_before_genesis_still_warns() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj" bin="$TEST_DIR/bin" home="$TEST_DIR/home" bare
  new_kit "$kit"
  new_released_project "$proj" "$kit"
  # "pre" is the commit before Genesis was installed: its tree has no state
  # check, so checking it out removes the project's copy.
  git -C "$proj" branch pre HEAD~1
  export GENESIS_KIT_HOME="$kit"
  bare=$(path_without_genesis)

  # The genesis command on PATH runs the kit's copy.
  mkdir -p "$bin" && ln -s "$GENESIS_BIN" "$bin/genesis"
  set +e
  OUT=$(PATH="$bin:$bare" git -C "$proj" switch pre 2>&1); RC=$?
  set -e
  assert_rc 0
  [ ! -e "$proj/.genesis/bin/genesis-state" ] || fail "the fixture branch still has the state check"
  assert_out_contains "genesis: pre does not contain released origin/main"
  OUT=$(PATH="$bin:$bare" git -C "$proj" switch main 2>&1)
  assert_out_lacks "genesis:"

  # Not on PATH: $HOME/.local/bin/genesis.
  mkdir -p "$home/.local/bin" && ln -s "$GENESIS_BIN" "$home/.local/bin/genesis"
  OUT=$(HOME="$home" PATH="$bare" git -C "$proj" switch pre 2>&1)
  assert_out_contains "genesis: pre does not contain released origin/main"

  # pre-push reaches the fallback too, and never blocks.
  set +e
  OUT=$(HOME="$home" PATH="$bare" git -C "$proj" push -q origin pre 2>&1); RC=$?
  set -e
  assert_rc 0

  # No genesis command anywhere: the hook says the check could not run, and
  # the Git command is unaffected.
  set +e
  OUT=$(HOME="$TEST_DIR/nohome" PATH="$bare" git -C "$proj" switch main 2>&1 && \
        HOME="$TEST_DIR/nohome" PATH="$bare" git -C "$proj" switch pre 2>&1); RC=$?
  set -e
  assert_rc 0
  assert_out_contains "genesis: the state check is unavailable"
  assert_out_contains "branch state was not checked"
  set +e
  OUT=$(HOME="$TEST_DIR/nohome" PATH="$bare" git -C "$proj" push -q origin pre 2>&1); RC=$?
  set -e
  assert_rc 0
  assert_out_contains "genesis: the state check is unavailable"
  OUT=$(GENESIS_QUIET=1 HOME="$TEST_DIR/nohome" PATH="$bare" git -C "$proj" switch main 2>&1)
  assert_out_lacks "genesis:"
  OUT=$(HOME="$TEST_DIR/nohome" PATH="$bare" git -C "$proj" checkout -- README.md 2>&1)
  assert_out_lacks "genesis:"

  # The genesis command but no kit: named as unavailable, never an error.
  set +e
  OUT=$(GENESIS_KIT_HOME="$TEST_DIR/no-kit" PATH="$bin:$bare" git -C "$proj" switch -q main 2>&1 && \
        GENESIS_KIT_HOME="$TEST_DIR/no-kit" PATH="$bin:$bare" git -C "$proj" switch pre 2>&1); RC=$?
  set -e
  assert_rc 0
  assert_out_contains "the state check is unavailable"
  assert_out_contains "no Genesis kit at $TEST_DIR/no-kit"
  set +e
  OUT=$(GENESIS_KIT_HOME="$TEST_DIR/no-kit" PATH="$bin:$bare" git -C "$proj" push -q origin pre 2>&1); RC=$?
  set -e
  assert_rc 0
  assert_out_contains "the state check is unavailable"
}

test_claude_hook_warns_on_a_branch_from_before_genesis() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj" plain="$TEST_DIR/plain" elsewhere="$TEST_DIR"
  command -v jq >/dev/null 2>&1 || fail "jq is required by the Claude hook"
  new_kit "$kit"
  new_released_project "$proj" "$kit"
  git -C "$proj" branch pre HEAD~1
  GENESIS_QUIET=1 git -C "$proj" switch -q pre
  [ ! -e "$proj/.genesis/bin/genesis-state" ] || fail "the fixture branch still has the state check"
  export GENESIS_KIT_HOME="$kit"

  # Recognised by its stamped Git hooks; warned by the kit's copy.
  run_claude_hook "$(claude_event PostToolUse "$elsewhere" Bash "git -C $proj switch pre")"
  assert_rc 0
  printf '%s' "$OUT" | jq -e '.hookSpecificOutput.hookEventName == "PostToolUse"' >/dev/null \
    || fail "hook output is not PostToolUse context" "$OUT"
  assert_out_contains "pre does not contain released origin/main"
  run_claude_hook "$(claude_event SessionStart "$proj")"
  assert_out_contains "pre does not contain released origin/main"

  # A repository with its own, non-Genesis hook is not a Genesis project.
  new_project "$plain"
  printf '#!/bin/sh\nexit 0\n' > "$plain/.git/hooks/post-checkout"
  chmod +x "$plain/.git/hooks/post-checkout"
  run_claude_hook "$(claude_event PostToolUse "$elsewhere" Bash "git -C $plain switch -c x")"
  [ -z "$OUT" ] || fail "hook spoke in a repository without Genesis hooks" "$OUT"

  # No kit to fall back on: the limitation is named, never an error.
  GENESIS_KIT_HOME="$TEST_DIR/no-kit" run_claude_hook "$(claude_event PostToolUse "$elsewhere" Bash "git -C $proj switch pre")"
  assert_rc 0
  printf '%s' "$OUT" | jq -e '.hookSpecificOutput.additionalContext | test("state check is unavailable")' >/dev/null \
    || fail "the missing state check was not reported" "$OUT"
  GENESIS_KIT_HOME="$TEST_DIR/no-kit" run_claude_hook "$(claude_event SessionStart "$proj")"
  assert_rc 0
  assert_out_contains "branch state was not checked"
}

test_commit_and_release_push_warn_about_uncommitted_work() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_released_project "$proj" "$kit"
  printf 'changed\n' >> "$proj/README.md"
  printf 'new\n' > "$proj/notes.txt"
  printf 'x\n' > "$proj/other.txt"
  git -C "$proj" add other.txt

  OUT=$(git -C "$proj" commit -q -m "commit other" 2>&1)
  assert_out_contains "2 uncommitted change(s) remain outside commit"
  assert_out_contains "README.md"
  assert_out_contains "notes.txt"

  set +e
  OUT=$(git -C "$proj" push origin main 2>&1); RC=$?
  set -e
  assert_rc 0
  assert_out_contains "will not be released: README.md, notes.txt"

  # Pushing any other branch is not a release.
  OUT=$(git -C "$proj" push origin HEAD:refs/heads/feature 2>&1)
  assert_out_lacks "will not be released"
}

test_state_check_is_read_only() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj" other="$TEST_DIR/other" s
  new_kit "$kit"
  new_released_project "$proj" "$kit"
  s="$proj/.genesis/bin/genesis-state"

  # Uncommitted, staged, untracked, and a stat-dirty tracked file that a
  # refreshing `git status` would rewrite the index for.
  printf 'changed\n' >> "$proj/README.md"
  printf 'staged\n' > "$proj/staged.txt"
  git -C "$proj" add staged.txt
  printf 'new\n' > "$proj/notes.txt"
  touch "$proj/.gitignore"
  git -C "$proj" stash list > /dev/null

  # The remote moves on without this clone fetching.
  git clone -q "$proj.origin.git" "$other"
  git -C "$other" config user.email t@t.invalid
  git -C "$other" config user.name t
  printf 'elsewhere\n' > "$other/elsewhere.txt"
  commit_all "$other" "pushed elsewhere"
  git -C "$other" push -q origin main 2>/dev/null

  snapshot() {
    digest "$proj/.git/index"
    git -C "$proj" for-each-ref --format='%(refname) %(objectname)'
    git -C "$proj" stash list
    GIT_OPTIONAL_LOCKS=0 git -C "$proj" status --porcelain
  }
  local before after
  before=$(snapshot)

  (cd "$proj" && "$s" >/dev/null && "$s" --against HEAD >/dev/null && "$s" --fingerprint >/dev/null \
    && "$s" --fingerprint HEAD >/dev/null \
    && "$s" --hook post-checkout a b 1 >/dev/null && "$s" --hook session-start >/dev/null \
    && "$s" --hook agent-git switch commit push >/dev/null \
    && printf 'refs/heads/main a refs/heads/main b\n' | "$s" --hook pre-push origin url >/dev/null) \
    || fail "a state-check mode failed"

  after=$(snapshot)
  [ "$before" = "$after" ] || fail "the state check changed repository state" \
    "$(diff <(printf '%s\n' "$before") <(printf '%s\n' "$after"))"
}

test_acceptance_report_separates_reviewed_from_committed() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj" s c
  new_kit "$kit"
  new_released_project "$proj" "$kit"
  s="$proj/.genesis/bin/genesis-state"
  git -C "$proj" switch -q -c phase/x 2>/dev/null
  printf 'a\n' > "$proj/a.txt"
  commit_all "$proj" "add a" 2>/dev/null
  c=$(full_sha "$proj")

  OUT=$(cd "$proj" && "$s" --against "$c")
  assert_out_contains "matches $(short_sha "$proj") exactly"
  assert_out_contains "Working-tree fingerprint:"
  assert_out_contains "holds exactly the current working tree's content"
  # It compares with the working tree as it is now, which is not necessarily
  # what was reviewed: only the acceptance fingerprint can say that.
  assert_out_lacks "reviewed content"
  assert_out_lacks "version reviewed"

  # The reviewed version of a committed file differs from the committed one.
  printf 'a, edited after commit\n' > "$proj/a.txt"
  # The working tree also serves something the commit does not contain.
  printf 'u\n' > "$proj/unrelated.txt"
  OUT=$(cd "$proj" && "$s" --against "$c")
  assert_out_contains "the working-tree version is not the version committed"
  assert_out_contains "    a.txt"
  assert_out_contains "also serves changes that are not in"
  assert_out_contains "    unrelated.txt"
  # A working tree that matches what was reviewed is not a commit that holds it.
  assert_out_contains "does not hold the current working tree's content"
  assert_out_lacks "holds exactly"
  # Every comparison here is with the working tree as it is now.
  assert_out_lacks "reviewed content"
  assert_out_lacks "version reviewed"

  git -C "$proj" checkout -q -- a.txt
  rm "$proj/unrelated.txt"
  printf 'd\n' > "$proj/d.txt"
  commit_all "$proj" "add d after acceptance" 2>/dev/null
  OUT=$(cd "$proj" && "$s" --against "$c")
  assert_out_contains "1 commit(s) on this branch after the accepted commit"

  git -C "$proj" switch -q main 2>/dev/null
  OUT=$(cd "$proj" && "$s" --against "$c")
  assert_out_contains "does not contain the accepted commit"
}

test_fingerprint_follows_content_not_commits() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj" s fp0 fp1 fp2
  new_kit "$kit"
  new_released_project "$proj" "$kit"
  s="$proj/.genesis/bin/genesis-state"
  fp0=$(cd "$proj" && "$s" --fingerprint)

  printf 'changed\n' >> "$proj/README.md"
  printf 'new\n' > "$proj/notes.txt"
  fp1=$(cd "$proj" && "$s" --fingerprint)
  [ "$fp1" != "$fp0" ] || fail "fingerprint did not change with the working tree"

  # Committing the same content does not change what is served.
  commit_all "$proj" "commit the reviewed changes" 2>/dev/null
  fp2=$(cd "$proj" && "$s" --fingerprint)
  [ "$fp2" = "$fp1" ] || fail "fingerprint changed when unchanged content was committed ($fp1 -> $fp2)"

  # Ignored files are not served content.
  printf 'noise\n' > "$proj/debug.log"
  [ "$(cd "$proj" && "$s" --fingerprint)" = "$fp2" ] || fail "an ignored file changed the fingerprint"

  # A commit's fingerprint is its content's: equal to the working tree that
  # committing it would serve.
  [ "$(cd "$proj" && "$s" --fingerprint HEAD)" = "$fp2" ] || fail "commit and working-tree fingerprints disagree"
  [ "$(cd "$proj" && "$s" --fingerprint HEAD~1)" = "$fp0" ] || fail "an older commit's fingerprint is not its content's"
}

test_fingerprint_includes_the_executable_bit() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj" s fp0 fpx fpc
  new_kit "$kit"
  new_released_project "$proj" "$kit"
  s="$proj/.genesis/bin/genesis-state"
  printf '#!/bin/sh\n' > "$proj/run.sh"
  commit_all "$proj" "add run.sh" 2>/dev/null
  fp0=$(cd "$proj" && "$s" --fingerprint)

  # The same bytes with Git's executable bit set are different served content.
  chmod +x "$proj/run.sh"
  fpx=$(cd "$proj" && "$s" --fingerprint)
  [ "$fpx" != "$fp0" ] || fail "an executable-bit change did not change the fingerprint"
  OUT=$(cd "$proj" && "$s" --against HEAD)
  assert_out_contains "    run.sh"
  assert_out_contains "does not hold the current working tree's content"

  # Committing it gives the commit the reviewed fingerprint.
  git -C "$proj" add run.sh
  git -C "$proj" commit -q -m "make run.sh executable"
  fpc=$(cd "$proj" && "$s" --fingerprint HEAD)
  [ "$fpc" = "$fpx" ] || fail "the committed mode change does not match the reviewed one ($fpx -> $fpc)"
  [ "$(cd "$proj" && "$s" --fingerprint)" = "$fpx" ] || fail "the clean working tree's fingerprint moved"

  # A new executable file: as reviewed, then as committed.
  printf 'x\n' > "$proj/tool"; chmod +x "$proj/tool"
  fpx=$(cd "$proj" && "$s" --fingerprint)
  git -C "$proj" add tool
  git -C "$proj" commit -q -m "add tool"
  [ "$(cd "$proj" && "$s" --fingerprint HEAD)" = "$fpx" ] || fail "a new executable file's committed fingerprint differs"
}

test_claude_hook_acts_only_in_genesis_repositories() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj" plain="$TEST_DIR/plain" elsewhere="$TEST_DIR"
  command -v jq >/dev/null 2>&1 || fail "jq is required by the Claude hook"
  new_kit "$kit"
  new_released_project "$proj" "$kit"
  release_past_old_branch "$proj"
  GENESIS_QUIET=1 git -C "$proj" switch -q old
  new_project "$plain"

  # The session starts outside the repository; the command names it.
  run_claude_hook "$(claude_event PostToolUse "$elsewhere" Bash "cd $proj && git switch old 2>&1 | tail -4")"
  assert_rc 0
  printf '%s' "$OUT" | jq -e '.hookSpecificOutput.hookEventName == "PostToolUse"' >/dev/null \
    || fail "hook output is not PostToolUse context" "$OUT"
  assert_out_contains "old does not contain released origin/main"

  run_claude_hook "$(claude_event PostToolUse "$elsewhere" Bash "git -C $proj merge --ff-only develop")"
  assert_out_contains "does not contain released origin/main"

  # Not a Git operation that changes what is served: silent.
  run_claude_hook "$(claude_event PostToolUse "$elsewhere" Bash "git -C $proj status --short")"
  assert_rc 0
  [ -z "$OUT" ] || fail "hook spoke for git status" "$OUT"

  # Outside a Genesis repository: silent.
  run_claude_hook "$(claude_event PostToolUse "$elsewhere" Bash "git -C $plain switch -c x")"
  [ -z "$OUT" ] || fail "hook spoke outside a Genesis repository" "$OUT"
  run_claude_hook "$(claude_event PostToolUse "$elsewhere" Bash "ls -la")"
  [ -z "$OUT" ] || fail "hook spoke for a non-Git command" "$OUT"
  run_claude_hook "$(claude_event PostToolUse "$elsewhere" Edit "")"
  [ -z "$OUT" ] || fail "hook spoke for a non-Bash tool" "$OUT"

  # Session start: only inside a Genesis repository.
  run_claude_hook "$(claude_event SessionStart "$elsewhere")"
  [ -z "$OUT" ] || fail "session-start spoke outside a Genesis repository" "$OUT"
  run_claude_hook "$(claude_event SessionStart "$proj")"
  assert_out_contains "does not contain released origin/main"

  # Never a gate, whatever arrives on stdin.
  run_claude_hook "not json"
  assert_rc 0
}

test_init_reports_claude_hook_registration() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  export GENESIS_CLAUDE_SETTINGS="$TEST_DIR/settings.json"

  printf '{}\n' > "$GENESIS_CLAUDE_SETTINGS"
  run_genesis "$kit" "$proj"
  assert_rc 0
  assert_out_contains "Claude Code"
  assert_out_contains "not registered"

  printf '{"hooks":{"PostToolUse":[{"hooks":[{"command":"genesis hook claude"}]}]}}\n' \
    > "$GENESIS_CLAUDE_SETTINGS"
  run_genesis "$kit" "$proj" --check
  assert_rc 0
  assert_out_contains "registered in $GENESIS_CLAUDE_SETTINGS"

  # The command exactly as the README gives it: a quoted path, which the
  # JSON file stores with escaped quotes.
  printf '%s\n' '{"hooks":{"PostToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"\"$HOME/.local/bin/genesis\" hook claude","timeout":15}]}]}}' \
    > "$GENESIS_CLAUDE_SETTINGS"
  run_genesis "$kit" "$proj" --check
  assert_rc 0
  assert_out_contains "registered in $GENESIS_CLAUDE_SETTINGS"
}

test_wrap_up_skill_reports_repository_state() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj" skill
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0
  skill="$proj/.claude/skills/genesis-wrap-up/SKILL.md"
  # The closing report states the repository's real state, from the check.
  assert_text_matches "$skill" 'genesis-state' "that the report runs the state check"
  assert_text_matches "$skill" 'only in the working tree' \
    "that work existing only in the working tree is named as such"
  assert_text_matches "$skill" 'in which commit' "that the report names the commit"
  assert_text_matches "$skill" 'genesis-state --against' "that acceptance compares against the commit"
  assert_text_matches "$skill" 'fingerprint' "that acceptance includes the working-tree fingerprint"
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

  # Phase 2: agent entry points
  test_agents_md_created_in_fresh_project
  test_agents_md_existing_project_content_is_preserved
  test_repeated_init_does_not_duplicate_blocks
  test_hand_edited_block_is_not_overwritten
  test_pristine_older_block_gets_kit_update
  test_hand_edited_block_with_changed_kit_is_conflict
  test_duplicate_block_markers_fail_safely
  test_unpaired_block_marker_fails_safely
  test_claude_md_content_outside_block_is_byte_preserved
  test_claude_block_still_uses_working_imports
  test_dirty_block_source_blocks_everything

  # Phase 2: cross-agent skill provisioning
  test_fresh_install_creates_both_skill_copies
  test_pre_phase2_project_gains_codex_support_safely
  test_kit_update_updates_both_pristine_skill_copies
  test_one_customized_skill_copy_is_preserved
  test_skill_conflict_retains_transaction_safety
  test_canonical_skill_is_tool_neutral

  # Phase 3: core vs. skill separation
  test_core_keeps_always_on_invariants
  test_core_does_not_duplicate_wrap_up_procedure
  test_core_has_no_design_history_or_machine_local_paths
  test_wrap_up_skill_stays_end_of_work_scoped
  test_wrap_up_skill_states_its_substantive_steps
  test_wrap_up_skill_surfaces_harness_friction_without_steering

  # Phase 4: the project-local context contract
  test_fresh_init_installs_the_project_map
  test_project_map_carries_no_live_state
  test_project_map_template_is_universal
  test_project_map_separates_authorities_from_dependencies
  test_project_map_homes_project_local_rules
  test_project_map_avoids_project_hierarchy_semantics
  test_nested_project_gets_no_inherited_context
  test_commands_and_verification_are_project_facts
  test_filled_project_map_survives_template_change
  test_unfilled_project_map_prompts_are_reported
  test_authored_project_map_reports_normally
  test_core_states_the_project_map_contract

  # Phase 5: explicit parent/child project links
  test_project_without_links_reports_none
  test_mutual_link_is_confirmed_from_both_sides
  test_parent_listing_without_child_consent_is_unconfirmed
  test_child_consent_without_parent_listing_is_unconfirmed
  test_unreadable_link_target_is_unavailable
  test_declared_path_holding_another_project_is_mismatch
  test_moved_child_never_silently_relinks
  test_child_cannot_declare_two_parents
  test_absolute_locator_needs_no_special_semantics
  test_nesting_alone_creates_no_link
  test_removing_link_files_removes_the_relationship_cleanly
  test_genesis_init_never_writes_link_files
  test_link_model_introduces_no_status_fields
  test_linking_inherits_nothing_into_the_child
  test_core_states_link_topology_without_inheritance
  test_contradictory_self_identity_resolves_nothing
  test_duplicate_child_ids_are_refused
  test_repeated_identity_fields_fail_safely

  # Phase 6: third-party skill adoption policy
  test_core_states_skill_authority_limits

  # The suite's own coverage
  test_state_check_and_hooks_are_installed_executable
  test_script_stamp_supports_update_and_local_edit
  test_foreign_git_hook_is_left_untouched_without_blocking
  test_fingerprint_includes_the_executable_bit
  test_checkout_of_a_stale_branch_warns
  test_checkout_of_a_branch_from_before_genesis_still_warns
  test_claude_hook_warns_on_a_branch_from_before_genesis
  test_commit_and_release_push_warn_about_uncommitted_work
  test_state_check_is_read_only
  test_acceptance_report_separates_reviewed_from_committed
  test_fingerprint_follows_content_not_commits
  test_claude_hook_acts_only_in_genesis_repositories
  test_init_reports_claude_hook_registration
  test_wrap_up_skill_reports_repository_state
  test_every_defined_test_is_registered
)

# ---------------------------------------------------------------------------
# Phase 5: explicit parent/child project links
# ---------------------------------------------------------------------------

# Two adopted sibling projects, neither declaring anything about the other.
link_pair() {
  local kit="$1" parent="$2" child="$3"
  new_kit "$kit"
  new_project "$parent"
  new_project "$child"
  run_genesis "$kit" "$parent"
  assert_rc 0
  run_genesis "$kit" "$child"
  assert_rc 0
}

test_project_without_links_reports_none() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0

  # An ordinary project is the overwhelming majority case: it declares
  # nothing, is asked nothing, and neither file is created for it.
  assert_out_contains "none declared"
  assert_file_absent "$proj/.genesis/CHILDREN.md"
  assert_file_absent "$proj/.genesis/PARENT.md"
}

test_mutual_link_is_confirmed_from_both_sides() {
  local kit="$TEST_DIR/kit" parent="$TEST_DIR/parent" child="$TEST_DIR/child"
  link_pair "$kit" "$parent" "$child"

  write_children "$parent" pm alpha "../child"
  write_parent_link "$child" alpha pm "../parent"

  # Both halves declare it and the ids agree, so both sides see one link.
  run_genesis "$kit" "$parent" --check
  assert_rc 0
  assert_link "identity" "pm"
  assert_link "child alpha" "LINKED"

  run_genesis "$kit" "$child" --check
  assert_rc 0
  assert_link "identity" "alpha"
  assert_link "parent pm" "LINKED"

  # A relationship is the projects' business: it never moves the exit code.
  assert_out_contains "Summary: CURRENT"
}

test_parent_listing_without_child_consent_is_unconfirmed() {
  local kit="$TEST_DIR/kit" parent="$TEST_DIR/parent" child="$TEST_DIR/child"
  link_pair "$kit" "$parent" "$child"

  # The parent claims a child that has said nothing. Conscription by
  # assertion is exactly what mutual declaration exists to prevent.
  write_children "$parent" pm alpha "../child"

  run_genesis "$kit" "$parent" --check
  assert_rc 0
  assert_link "child alpha" "UNCONFIRMED"

  # And the named project learns nothing at all from being named.
  run_genesis "$kit" "$child" --check
  assert_rc 0
  assert_out_contains "none declared"
  assert_file_absent "$child/.genesis/PARENT.md"
}

test_child_consent_without_parent_listing_is_unconfirmed() {
  local kit="$TEST_DIR/kit" parent="$TEST_DIR/parent" child="$TEST_DIR/child"
  link_pair "$kit" "$parent" "$child"

  # The far side is a real Genesis project with a registry that simply does
  # not list this one. Consent alone is not a relationship either.
  write_children "$parent" pm other "../nowhere"
  write_parent_link "$child" alpha pm "../parent"

  run_genesis "$kit" "$child" --check
  assert_rc 0
  assert_link "parent pm" "UNCONFIRMED"
}

test_unreadable_link_target_is_unavailable() {
  local kit="$TEST_DIR/kit" parent="$TEST_DIR/parent" child="$TEST_DIR/child"
  link_pair "$kit" "$parent" "$child"

  write_children "$parent" pm alpha "../child"
  write_parent_link "$child" alpha pm "../parent"

  # A path that exists but cannot be read right now is not evidence that the
  # child is gone, and must not be reported as though it were.
  chmod 000 "$child"
  run_genesis "$kit" "$parent" --check
  chmod 755 "$child"

  assert_rc 0
  assert_link "child alpha" "UNAVAILABLE"
  assert_out_lacks "BROKEN"
}

test_declared_path_holding_another_project_is_mismatch() {
  local kit="$TEST_DIR/kit" parent="$TEST_DIR/parent" child="$TEST_DIR/child"
  link_pair "$kit" "$parent" "$child"

  write_children "$parent" pm alpha "../child"
  # The project at that path is a consenting Genesis project — just not the
  # one that was registered.
  write_parent_link "$child" someone-else pm "../parent"

  run_genesis "$kit" "$parent" --check
  assert_rc 0
  assert_link "child alpha" "MISMATCH"
  assert_out_contains 'holds project "someone-else"'
  assert_out_lacks "LINKED"
}

test_moved_child_never_silently_relinks() {
  local kit="$TEST_DIR/kit" parent="$TEST_DIR/parent" child="$TEST_DIR/child"
  link_pair "$kit" "$parent" "$child"

  write_children "$parent" pm alpha "../child"
  write_parent_link "$child" alpha pm "../parent"
  run_genesis "$kit" "$parent" --check
  assert_link "child alpha" "LINKED"

  # The registered project moves away, and an unrelated project takes its
  # place — same path, same consent, different identity. The stale locator
  # must not attach to whoever is standing there now.
  mv "$child" "$TEST_DIR/moved"
  local intruder="$TEST_DIR/child"
  new_project "$intruder"
  run_genesis "$kit" "$intruder"
  assert_rc 0
  write_parent_link "$intruder" intruder pm "../parent"

  run_genesis "$kit" "$parent" --check
  assert_rc 0
  assert_link "child alpha" "MISMATCH"
  assert_out_lacks "LINKED"

  # A locator pointing at nothing at all is broken, and is never repaired by
  # searching for the project that used to be there.
  rm -rf "$intruder"
  run_genesis "$kit" "$parent" --check
  assert_rc 0
  assert_link "child alpha" "BROKEN"
  assert_out_lacks "LINKED"

  # The report says where the child was declared to be, and nothing about
  # where a project of that name actually is now — finding that out would
  # mean scanning, and a repaired locator is a guess.
  local report
  report=$(link_report)
  case "$report" in
    *moved*) fail "the link report named the project's new location" "$report" ;;
  esac
  case "$report" in
    *"declared at ../child"*) ;;
    *) fail "the link report does not name the declared locator" "$report" ;;
  esac
}

test_child_cannot_declare_two_parents() {
  local kit="$TEST_DIR/kit" parent="$TEST_DIR/parent" child="$TEST_DIR/child"
  link_pair "$kit" "$parent" "$child"
  write_children "$parent" pm alpha "../child"

  # A second parent, however it is spelled, is not a thing a child can have.
  mkdir -p "$child/.genesis"
  cat > "$child/.genesis/PARENT.md" <<'LINK'
# Participation

```
project_id: alpha
parent_id: pm
parent_path: ../parent
```

```
project_id: alpha
parent_id: other
parent_path: ../other
```
LINK

  run_genesis "$kit" "$child" --check
  assert_rc 0
  assert_out_contains "exactly one parent"
  assert_out_lacks "LINKED"

  # The same in one block, as a repeated field, is refused too.
  cat > "$child/.genesis/PARENT.md" <<'LINK'
```
project_id: alpha
parent_id: pm
parent_path: ../parent
parent_id: other
```
LINK

  run_genesis "$kit" "$child" --check
  assert_rc 0
  assert_out_contains 'duplicate "parent_id"'
  assert_out_lacks "LINKED"

  # And an unusable declaration is never read as consent by the other side.
  run_genesis "$kit" "$parent" --check
  assert_link "child alpha" "UNCONFIRMED"
}

test_absolute_locator_needs_no_special_semantics() {
  local kit="$TEST_DIR/kit" parent="$TEST_DIR/parent"
  local child="$TEST_DIR/elsewhere/on-another-volume"
  new_kit "$kit"
  new_project "$parent"
  new_project "$child"
  run_genesis "$kit" "$parent"
  assert_rc 0
  run_genesis "$kit" "$child"
  assert_rc 0

  # A locator is a path. Nothing about the shape of it, or where it leads,
  # changes how the relationship is judged.
  write_children "$parent" pm far "$child"
  write_parent_link "$child" far pm "$parent"

  run_genesis "$kit" "$parent" --check
  assert_rc 0
  assert_link "child far" "LINKED"

  run_genesis "$kit" "$child" --check
  assert_rc 0
  assert_link "parent pm" "LINKED"
}

test_nesting_alone_creates_no_link() {
  local kit="$TEST_DIR/kit" outer="$TEST_DIR/outer"
  new_kit "$kit"
  new_project "$outer"
  run_genesis "$kit" "$outer"
  assert_rc 0

  local inner="$outer/inner"
  new_project "$inner"
  run_genesis "$kit" "$inner"
  assert_rc 0

  # One adopted project physically inside another, with no link files. The
  # containing project is not a parent and the contained one is not a child,
  # and no amount of nesting changes that.
  assert_out_contains "none declared"
  assert_file_absent "$inner/.genesis/PARENT.md"
  assert_file_absent "$outer/.genesis/CHILDREN.md"

  run_genesis "$kit" "$outer" --check
  assert_rc 0
  assert_out_contains "none declared"
  assert_out_lacks "LINKED"
  assert_out_lacks "child "
}

test_removing_link_files_removes_the_relationship_cleanly() {
  local kit="$TEST_DIR/kit" parent="$TEST_DIR/parent" child="$TEST_DIR/child"
  link_pair "$kit" "$parent" "$child"

  write_children "$parent" pm alpha "../child"
  write_parent_link "$child" alpha pm "../parent"
  run_genesis "$kit" "$parent" --check
  assert_link "child alpha" "LINKED"

  local child_map_before parent_map_before
  child_map_before=$(digest "$child/.genesis/PROJECT.md")
  parent_map_before=$(digest "$parent/.genesis/PROJECT.md")

  # Withdrawing consent deactivates the link from both sides at once, and the
  # surviving half is inert rather than authoritative.
  rm "$child/.genesis/PARENT.md"
  run_genesis "$kit" "$parent" --check
  assert_rc 0
  assert_link "child alpha" "UNCONFIRMED"

  run_genesis "$kit" "$child" --check
  assert_rc 0
  assert_out_contains "none declared"

  # Removing the other half leaves two ordinary projects, both intact.
  rm "$parent/.genesis/CHILDREN.md"
  run_genesis "$kit" "$parent" --check
  assert_rc 0
  assert_out_contains "none declared"

  assert_unchanged "$child/.genesis/PROJECT.md" "$child_map_before"
  assert_unchanged "$parent/.genesis/PROJECT.md" "$parent_map_before"
  run_genesis "$kit" "$child"
  assert_rc 0
  run_genesis "$kit" "$parent"
  assert_rc 0
}

test_genesis_init_never_writes_link_files() {
  local kit="$TEST_DIR/kit" parent="$TEST_DIR/parent" child="$TEST_DIR/child"
  link_pair "$kit" "$parent" "$child"

  write_children "$parent" pm alpha "../child"
  write_parent_link "$child" alpha pm "../parent"
  local c_before p_before
  c_before=$(digest "$parent/.genesis/CHILDREN.md")
  p_before=$(digest "$child/.genesis/PARENT.md")

  # Topology is project-authored. A writing run must leave it byte for byte
  # as the project wrote it — no reformatting, no re-stamping, no repair.
  run_genesis "$kit" "$parent"
  assert_rc 0
  run_genesis "$kit" "$child"
  assert_rc 0
  assert_unchanged "$parent/.genesis/CHILDREN.md" "$c_before"
  assert_unchanged "$child/.genesis/PARENT.md" "$p_before"

  # Nor are they ever created, so their absence always means "no relationship"
  # rather than "not filled in yet".
  local plain="$TEST_DIR/plain"
  new_project "$plain"
  run_genesis "$kit" "$plain"
  assert_rc 0
  assert_file_absent "$plain/.genesis/CHILDREN.md"
  assert_file_absent "$plain/.genesis/PARENT.md"
  assert_file_absent "$kit/install/CHILDREN.md.template"
  assert_file_absent "$kit/install/PARENT.md.template"
}

test_link_model_introduces_no_status_fields() {
  local kit="$TEST_DIR/kit" parent="$TEST_DIR/parent" child="$TEST_DIR/child"
  link_pair "$kit" "$parent" "$child"
  write_parent_link "$child" alpha pm "../parent"

  # Registration records topology. A field carrying live state is refused
  # rather than stored, so the registry cannot quietly become a tracker.
  local field
  for field in status progress phase priority health focus next_action; do
    mkdir -p "$parent/.genesis"
    cat > "$parent/.genesis/CHILDREN.md" <<LINK
\`\`\`
project_id: pm
\`\`\`

\`\`\`
id: alpha
path: ../child
$field: whatever
\`\`\`
LINK
    run_genesis "$kit" "$parent" --check
    assert_rc 0
    assert_out_contains "unrecognized field \"$field\""
    assert_out_lacks "LINKED"
  done

  # The optional pointers are not state and are not refused: they say where a
  # child's live work is, and are shown verbatim rather than interpreted.
  mkdir -p "$parent/.genesis"
  cat > "$parent/.genesis/CHILDREN.md" <<'LINK'
```
project_id: pm
```

```
id: alpha
path: ../child
tracker: the issue tracker for that repository
depends_on: some-other-child
```
LINK
  run_genesis "$kit" "$parent" --check
  assert_rc 0
  assert_link "child alpha" "LINKED"
  assert_out_contains "live work tracked in the issue tracker for that repository"
  assert_out_contains "depends on some-other-child"

  # And the always-loaded working method names no such thing either.
  local core="$parent/.genesis/GENESIS.md"
  for field in 'current focus' 'next action' 'current workstream' 'percent complete' \
               'dormant' 'roadmap'; do
    assert_text_not_matches "$core" "$field" "live-state vocabulary ('$field')"
  done
}

test_linking_inherits_nothing_into_the_child() {
  local kit="$TEST_DIR/kit" parent="$TEST_DIR/parent" child="$TEST_DIR/child"
  local plain="$TEST_DIR/plain"
  link_pair "$kit" "$parent" "$child"
  new_project "$plain"
  run_genesis "$kit" "$plain"
  assert_rc 0

  # A parent with real content of its own, including a skill it invented.
  printf '# Parent context\n\nPORTFOLIO-WIDE-RULE: never deploy on a Friday.\n' \
    > "$parent/.genesis/PROJECT.md"
  mkdir -p "$parent/skills/release-readiness"
  printf -- '---\nname: release-readiness\n---\n\nParent skill body.\n' \
    > "$parent/skills/release-readiness/SKILL.md"

  write_children "$parent" pm alpha "../child"
  write_parent_link "$child" alpha pm "../parent"

  run_genesis "$kit" "$child"
  assert_rc 0
  assert_link "parent pm" "LINKED"

  # The linked child is installed exactly as a standalone project is: same
  # files, the plain project map, and no trace of anything the parent holds.
  local child_files plain_files
  child_files=$(cd "$child" && find .genesis .claude .agents -type f ! -name PARENT.md | sort)
  plain_files=$(cd "$plain" && find .genesis .claude .agents -type f | sort)
  [ "$child_files" = "$plain_files" ] \
    || fail "a linked child received a different file set than a standalone project" \
      "$(diff <(printf '%s\n' "$plain_files") <(printf '%s\n' "$child_files") || true)"
  assert_files_identical "$child/.genesis/PROJECT.md" "$plain/.genesis/PROJECT.md"
  assert_file_lacks "$child/.genesis/PROJECT.md" "PORTFOLIO-WIDE-RULE"
  assert_file_absent "$child/.claude/skills/release-readiness/SKILL.md"
  assert_file_absent "$child/.agents/skills/release-readiness/SKILL.md"

  # An opt-in surface would be the first step toward inheritance, so a child
  # that tries to accept something is told plainly that nothing is on offer.
  mkdir -p "$child/.genesis"
  cat > "$child/.genesis/PARENT.md" <<'LINK'
```
project_id: alpha
parent_id: pm
parent_path: ../parent
accepts: release-readiness
```
LINK
  run_genesis "$kit" "$child" --check
  assert_rc 0
  assert_out_contains "nothing is inherited"
  assert_out_lacks "LINKED"
}

test_core_states_link_topology_without_inheritance() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0
  local core="$proj/.genesis/GENESIS.md"

  # Core has to carry the topology rules, because an agent needs them before
  # it knows whether this project has a link at all.
  assert_file_contains "$core" ".genesis/CHILDREN.md"
  assert_file_contains "$core" ".genesis/PARENT.md"
  assert_text_matches "$core" 'both of them declare it|both halves|mutual' \
    "that a link needs both sides"
  assert_text_matches "$core" 'project ids .*agree|ids .*agree' \
    "that the recorded ids must agree"
  assert_text_matches "$core" 'sits inside another|nesting|directory' \
    "that physical arrangement creates nothing"
  assert_text_matches "$core" 'no rule, command, constraint, authority, or skill|nothing is inherited' \
    "that nothing crosses the link"
  assert_text_matches "$core" "read that project's own|go there and read" \
    "that a child's own files must be read before acting there"

  # But the parent/child procedure must not swell the always-loaded file: the
  # cross-project sequence is stated, not enumerated as a checklist.
  assert_file_not_matches "$core" 'adversarial|honesty gate' \
    "the wrap-up procedure duplicated into core"
  local n
  n=$(awk '/^## Linked projects/ { p = 1 } p' "$core" | wc -l | tr -d ' ')
  [ "$n" -le 40 ] || fail "the linked-projects section has grown into a procedure ($n lines)"
}

test_contradictory_self_identity_resolves_nothing() {
  local kit="$TEST_DIR/kit" parent="$TEST_DIR/parent" child="$TEST_DIR/child"
  link_pair "$kit" "$parent" "$child"

  # A project that is both a child and a parent must say the same thing about
  # itself in both files. Here it does not.
  write_parent_link "$child" alpha pm "../parent"
  write_children "$child" contradiction grandchild "../nowhere"
  write_children "$parent" pm alpha "../child"

  # On its own run: reported as a contradiction, and no link is resolved in
  # either direction — neither value is adopted as the project's identity.
  run_genesis "$kit" "$child" --check
  assert_rc 0
  assert_out_contains "must agree in both files"
  assert_out_contains 'says "alpha"'
  assert_out_contains 'says "contradiction"'
  assert_out_lacks "LINKED"

  local report
  report=$(link_report)
  case "$report" in
    *"-> alpha"*|*"-> contradiction"*)
      fail "an ambiguous identity was adopted anyway" "$report" ;;
  esac
  case "$report" in
    *"parent pm"*) fail "a link was resolved from an ambiguous identity" "$report" ;;
  esac

  # And from the far side: a stranger must not settle the contradiction by
  # picking whichever of the two files happens to suit the link it wants.
  run_genesis "$kit" "$parent" --check
  assert_rc 0
  assert_link "child alpha" "UNCONFIRMED"
  assert_out_contains "no single identity"
  assert_out_lacks "LINKED"

  # Made consistent, the same two files link normally.
  write_children "$child" alpha grandchild "../nowhere"
  run_genesis "$kit" "$parent" --check
  assert_rc 0
  assert_link "child alpha" "LINKED"
}

test_duplicate_child_ids_are_refused() {
  local kit="$TEST_DIR/kit" parent="$TEST_DIR/parent" child="$TEST_DIR/child"
  link_pair "$kit" "$parent" "$child"
  write_parent_link "$child" alpha pm "../parent"

  # One id listed twice makes "the child called alpha" ambiguous, so the
  # registry is refused whole rather than resolved to one of the entries.
  write_children "$parent" pm alpha "../child" alpha "../elsewhere"

  run_genesis "$kit" "$parent" --check
  assert_rc 0
  assert_out_contains 'child "alpha" is listed more than once'
  assert_out_lacks "LINKED"
  local report
  report=$(link_report)
  case "$report" in
    *"child alpha"*) fail "an ambiguous child entry was resolved anyway" "$report" ;;
  esac

  # The same holds when the duplicate entries point at the same place: the
  # ambiguity is in the registry, not in where the paths lead.
  write_children "$parent" pm alpha "../child" alpha "../child"
  run_genesis "$kit" "$parent" --check
  assert_rc 0
  assert_out_contains 'listed more than once'
  assert_out_lacks "LINKED"

  # Distinct ids at the same path are not ambiguous and are left alone.
  write_children "$parent" pm alpha "../child" beta "../child"
  run_genesis "$kit" "$parent" --check
  assert_rc 0
  assert_link "child alpha" "LINKED"
  assert_link "child beta" "MISMATCH"
}

test_repeated_identity_fields_fail_safely() {
  local kit="$TEST_DIR/kit" parent="$TEST_DIR/parent" child="$TEST_DIR/child"
  link_pair "$kit" "$parent" "$child"
  write_parent_link "$child" alpha pm "../parent"
  mkdir -p "$parent/.genesis"

  # Two identity blocks. Neither is "the" identity, so the file is refused.
  cat > "$parent/.genesis/CHILDREN.md" <<'LINK'
```
project_id: first-name
```

```
project_id: second-name
```

```
id: alpha
path: ../child
```
LINK
  run_genesis "$kit" "$parent" --check
  assert_rc 0
  assert_out_contains "exactly one identity block"
  assert_out_lacks "LINKED"
  local report
  report=$(link_report)
  case "$report" in
    *first-name*|*second-name*)
      fail "one of two competing identities was adopted" "$report" ;;
  esac

  # The same field repeated inside one block is caught earlier, by the parser.
  cat > "$parent/.genesis/CHILDREN.md" <<'LINK'
```
project_id: first-name
project_id: second-name
```

```
id: alpha
path: ../child
```
LINK
  run_genesis "$kit" "$parent" --check
  assert_rc 0
  assert_out_contains 'duplicate "project_id"'
  assert_out_lacks "LINKED"
  report=$(link_report)
  case "$report" in
    *first-name*|*second-name*)
      fail "a repeated identity field resolved to one of its values" "$report" ;;
  esac

  # A child's own identity is held to the same rule.
  cat > "$child/.genesis/PARENT.md" <<'LINK'
```
project_id: alpha
project_id: beta
parent_id: pm
parent_path: ../parent
```
LINK
  run_genesis "$kit" "$child" --check
  assert_rc 0
  assert_out_contains 'duplicate "project_id"'
  assert_out_lacks "LINKED"

  # An unusable identity is never read as consent by the other side either.
  write_children "$parent" pm alpha "../child"
  run_genesis "$kit" "$parent" --check
  assert_rc 0
  assert_link "child alpha" "UNCONFIRMED"
  assert_out_lacks "LINKED"
}

# ---------------------------------------------------------------------------
# Phase 6: third-party skill adoption policy
#
# The policy is documentation and human procedure; `genesis init` gains no
# behavior from it. The one thing it puts into the always-loaded working
# method is the invariant below, and that is what this guards.
# ---------------------------------------------------------------------------

test_core_states_skill_authority_limits() {
  local kit="$TEST_DIR/kit" proj="$TEST_DIR/proj"
  new_kit "$kit"
  new_project "$proj"
  run_genesis "$kit" "$proj"
  assert_rc 0
  # Asserted against the installed copy, not the kit source: a rule that does
  # not survive installation does not constrain anyone's work. Matched on the
  # whitespace-collapsed text, since each statement wraps across lines.
  local core="$proj/.genesis/GENESIS.md"

  # A skill contributes procedure. It is not a channel for acquiring
  # authority, however imperatively an outside author wrote it.
  assert_text_matches "$core" \
    'skills?[^.]{0,40}(carries|carry|supplies|supply|provides?|holds?)[^.]{0,20}procedure,? (but )?not authority' \
    "that a skill supplies procedure rather than authority"

  # Authority is the method, the project map *and the live sources it names*,
  # then skills — the map's own pointers are authority too, not just the map.
  assert_text_matches "$core" \
    'live sources[^.]{0,60}authoritative' \
    "that project-declared live sources are part of that authority"

  # A skill may add to what binds the work; it may never subtract from it.
  assert_text_matches "$core" \
    'cannot[^.]{0,60}(widen|relax|weaken|loosen|overrule)' \
    "that a skill cannot widen a permission or relax a constraint"
  assert_text_matches "$core" \
    'constraints only accumulate|nothing lower (loosens|relaxes|weakens)' \
    "that constraints only accumulate"

  # The failure mode this exists to prevent is the quiet one: an agent
  # reconciling a skill against a rule it contradicts, and saying nothing.
  assert_text_matches "$core" \
    'rather than (quietly|silently) reconciling|(surface|report|name)[^.]{0,60}collides with' \
    "that a collision is surfaced rather than silently reconciled"

  # Core states the rule and stops there: the adoption procedure itself is
  # not always-on work, and must not migrate into the always-loaded file.
  assert_text_not_matches "$core" \
    'SKILLS\.md|third-party|adoption review' \
    "the adoption procedure leaking into the always-loaded core"
}

# ---------------------------------------------------------------------------
# the suite's own coverage
# ---------------------------------------------------------------------------

test_every_defined_test_is_registered() {
  # A test function that nobody added to ALL_TESTS never runs, and says
  # nothing at all when it stops running. The suite is a sensor like every
  # other one here: it has to fail loudly rather than quietly shrink.
  #
  # Deterministic and Bash-native: the shell is asked what it has defined, and
  # that is compared against the registry. No file parsing, no globbing, and
  # no discovery mechanism that would make the registry redundant — the
  # explicit list stays the thing that decides what runs.
  local defined registered missing unknown
  defined=$(declare -F | awk '$3 ~ /^test_/ { print $3 }' | sort)
  registered=$(printf '%s\n' "${ALL_TESTS[@]}" | sort)

  missing=$(comm -23 <(printf '%s\n' "$defined") <(printf '%s\n' "$registered"))
  [ -z "$missing" ] \
    || fail "test functions are defined but not registered in ALL_TESTS" "$missing"

  unknown=$(comm -13 <(printf '%s\n' "$defined") <(printf '%s\n' "$registered"))
  [ -z "$unknown" ] \
    || fail "ALL_TESTS names tests that are not defined" "$unknown"
}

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
