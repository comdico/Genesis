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
  for step in 'adversarial' 'git status' 'git diff'; do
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
  test_core_states_the_project_map_contract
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
