#!/usr/bin/env bash

set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEST_HOME="$(mktemp -d)"
trap 'rm -rf "$TEST_HOME"' EXIT

mkdir -p "$TEST_HOME/.ai"
cp -R "$REPO/GLOBAL.md" "$REPO/bootstrap.sh" "$REPO/agents" "$REPO/skills" "$REPO/scripts" "$TEST_HOME/.ai/"

INSTALL_DIR="$TEST_HOME/.config/formain-setup"

CHECKS=0

pass() {
  CHECKS=$((CHECKS + 1))
  printf '✓ %s\n' "$1"
}

die() {
  printf '✗ %s\n' "$1" >&2
  exit 1
}

assert_link() {
  local target="$1" expected="$2"

  [[ -L "$target" ]] || die "Not a symlink: $target"
  [[ "$(readlink "$target")" == "$expected" ]] || die "$target does not point to $expected"
}

assert_gemini_skill() {
  local target="$1" expected="$2"
  [[ -d "$target" && ! -L "$target" && -f "$target/.formain-managed" ]] || die "Not a managed Gemini skill: $target"
  diff -rq -x .formain-managed "$expected" "$target" >/dev/null || die "Gemini skill differs: $target"
}

assert_managed_install() {
  local dir="$1"

  [[ -d "$dir" && ! -L "$dir" ]] || die "Not a real directory: $dir"
  [[ -f "$dir/.formain-managed" ]] || die "Missing .formain-managed marker in $dir"
}

echo "==> Dry run changes nothing"

before="$(find "$TEST_HOME" | sort)"
env HOME="$TEST_HOME" DRY_RUN=1 "$TEST_HOME/.ai/bootstrap.sh" >/dev/null
[[ "$before" == "$(find "$TEST_HOME" | sort)" ]] || die "Dry run changed files"
pass "dry run wrote nothing"

echo "==> Bootstrap creates links and keeps a backup"

chmod -x "$TEST_HOME/.ai/scripts/sync-gemini-agents.sh" "$TEST_HOME/.ai/scripts/sync-codex-agents.sh"
mkdir -p "$TEST_HOME/.codex/agents" "$TEST_HOME/.gemini/config/agents/builder" "$TEST_HOME/.gemini/config/skills"
ln -s "$INSTALL_DIR/skills/handoff" "$TEST_HOME/.gemini/config/skills/x-handoff"
mkdir -p "$TEST_HOME/.gemini/config/skills/x-foreign"
echo keep > "$TEST_HOME/.gemini/config/skills/x-foreign/SKILL.md"
echo "old instructions" > "$TEST_HOME/.codex/AGENTS.md"
echo "custom gemini builder" > "$TEST_HOME/.gemini/config/agents/builder/agent.md"
echo "custom codex builder" > "$TEST_HOME/.codex/agents/builder.toml"
env HOME="$TEST_HOME" "$TEST_HOME/.ai/bootstrap.sh" >/dev/null

[[ -x "$TEST_HOME/.ai/scripts/sync-gemini-agents.sh" && -x "$TEST_HOME/.ai/scripts/sync-codex-agents.sh" ]] ||
  die "bootstrap.sh did not make sync scripts executable"

assert_managed_install "$INSTALL_DIR"
assert_link "$TEST_HOME/.claude/CLAUDE.md" "$INSTALL_DIR/GLOBAL.md"
assert_link "$TEST_HOME/.codex/AGENTS.md" "$INSTALL_DIR/GLOBAL.md"
assert_link "$TEST_HOME/.gemini/GEMINI.md" "$INSTALL_DIR/GLOBAL.md"
pass "global context links"

[[ "$(cat "$TEST_HOME/.codex/AGENTS.md.backup")" == "old instructions" ]] || die "Backup missing"
[[ "$(cat "$TEST_HOME/.gemini/config/agents/builder/agent.md.backup")" == "custom gemini builder" ]] || die "Gemini agent backup missing"
[[ "$(cat "$TEST_HOME/.codex/agents/builder.toml.backup")" == "custom codex builder" ]] || die "Codex agent backup missing"
pass "existing files backed up"

pw_config="$TEST_HOME/.playwright/cli.config.json"
grep -q '"outputDir"' "$pw_config" || die "Playwright CLI config has no outputDir"
pass "Playwright CLI config written"

for skill in "$TEST_HOME"/.ai/skills/*/; do
  name="$(basename "$skill")"
  [[ -d "$INSTALL_DIR/skills/$name" ]] || die "Missing compiled skill: $name"
  for dir in .claude/skills .agents/skills; do
    assert_link "$TEST_HOME/$dir/x-$name" "$INSTALL_DIR/skills/$name"
  done
  assert_gemini_skill "$TEST_HOME/.gemini/config/skills/x-$name" "$INSTALL_DIR/skills/$name"
done
[[ -f "$TEST_HOME/.gemini/config/skills/x-playwright-cli/references/session-management.md" ]] || die "Gemini skill references missing"
[[ "$(cat "$TEST_HOME/.gemini/config/skills/x-foreign/SKILL.md")" == keep ]] || die "Foreign Gemini skill changed"
pass "skill links and Gemini copies"

for agent in "$TEST_HOME"/.ai/agents/*.md; do
  name="$(basename "$agent")"
  agent_id="${name%.md}"
  [[ -f "$INSTALL_DIR/agents/$name" ]] || die "Missing compiled agent: $name"
  assert_link "$TEST_HOME/.claude/agents/$name" "$INSTALL_DIR/agents/$name"
  [[ -s "$TEST_HOME/.gemini/config/agents/$agent_id/agent.md" && ! -L "$TEST_HOME/.gemini/config/agents/$agent_id/agent.md" ]] || die "Missing Gemini agent: $agent_id/agent.md"
  [[ -s "$TEST_HOME/.codex/agents/$agent_id.toml" ]] || die "Missing Codex agent: $agent_id.toml"
  if grep -q '^sandbox_mode[[:space:]]*=' "$TEST_HOME/.codex/agents/$agent_id.toml"; then
    die "Codex agent specifies obsolete sandbox_mode: $agent_id"
  fi
done
grep -q '^tools:.*invoke_subagent' "$TEST_HOME/.gemini/config/agents/qa-lead/agent.md" || die "Gemini qa-lead cannot start subagents"
pass "agent links, Gemini agents, and Codex agents synced even without initial +x"

echo "==> Bootstrap is safe to run twice"

pw_before="$(cat "$pw_config")"
before="$(find "$TEST_HOME/.gemini/config/skills" -type f -exec cksum {} \; | sort)"
env HOME="$TEST_HOME" DRY_RUN=1 "$TEST_HOME/.ai/bootstrap.sh" >/dev/null
[[ "$before" == "$(find "$TEST_HOME/.gemini/config/skills" -type f -exec cksum {} \; | sort)" ]] || die "Dry run changed Gemini skills"
env HOME="$TEST_HOME" "$TEST_HOME/.ai/bootstrap.sh" >/dev/null
assert_managed_install "$INSTALL_DIR"
assert_link "$TEST_HOME/.claude/CLAUDE.md" "$INSTALL_DIR/GLOBAL.md"
[[ "$(cat "$TEST_HOME/.codex/AGENTS.md.backup")" == "old instructions" ]] || die "Backup changed"
[[ "$(cat "$TEST_HOME/.gemini/config/agents/builder/agent.md.backup")" == "custom gemini builder" ]] || die "Gemini backup changed"
[[ "$(cat "$TEST_HOME/.codex/agents/builder.toml.backup")" == "custom codex builder" ]] || die "Codex backup changed"
[[ "$(cat "$pw_config")" == "$pw_before" ]] || die "Playwright CLI config changed"
pass "second run"

echo "==> Bootstrap prunes leftovers and keeps foreign files"

ln -s "$TEST_HOME/.ai/skills/gone" "$TEST_HOME/.claude/skills/x-gone"
ln -s "$TEST_HOME/.ai/agents/gone.md" "$TEST_HOME/.claude/agents/gone.md"
ln -s "$TEST_HOME/elsewhere" "$TEST_HOME/.claude/skills/foreign"
mkdir -p "$TEST_HOME/.gemini/config/agents/gone" "$TEST_HOME/.gemini/config/agents/mine"
printf '%s\n' "<!-- Generated by ~/.ai/scripts/sync-gemini-agents.sh. Do not edit. -->" > "$TEST_HOME/.gemini/config/agents/gone/agent.md"
printf '%s\n' "<!-- Generated by ~/.ai/scripts/sync-gemini-agents.sh. Do not edit. -->" > "$TEST_HOME/.gemini/config/agents/builder.md"
printf '%s\n' "# Generated by ~/.ai/scripts/sync-codex-agents.sh. Do not edit." > "$TEST_HOME/.codex/agents/gone.toml"
echo "mine" > "$TEST_HOME/.gemini/config/agents/mine/agent.md"
echo "mine flat" > "$TEST_HOME/.gemini/config/agents/mine.md"
echo 'name = "mine"' > "$TEST_HOME/.codex/agents/mine.toml"

env HOME="$TEST_HOME" "$TEST_HOME/.ai/bootstrap.sh" >/dev/null

[[ ! -L "$TEST_HOME/.claude/skills/x-gone" ]] || die "Dangling skill link not pruned"
[[ ! -L "$TEST_HOME/.claude/agents/gone.md" ]] || die "Dangling Claude agent link not pruned"
[[ ! -e "$TEST_HOME/.gemini/config/agents/gone" ]] || die "Orphan Gemini agent dir not pruned"
[[ ! -e "$TEST_HOME/.gemini/config/agents/builder.md" ]] || die "Legacy flat Gemini agent not pruned"
[[ ! -e "$TEST_HOME/.codex/agents/gone.toml" ]] || die "Orphan Codex agent not pruned"
[[ -L "$TEST_HOME/.claude/skills/foreign" ]] || die "Foreign dangling link was removed"
[[ -f "$TEST_HOME/.gemini/config/agents/mine/agent.md" ]] || die "Foreign Gemini agent was removed"
[[ -f "$TEST_HOME/.gemini/config/agents/mine.md" ]] || die "Foreign flat Gemini file was removed"
[[ -f "$TEST_HOME/.codex/agents/mine.toml" ]] || die "Foreign Codex agent was removed"
pass "leftovers pruned and foreign files kept"

echo "==> Sync scripts validate frontmatter and handle empty agents/"

mkdir -p "$TEST_HOME/bad-home/.ai/agents"
cat > "$TEST_HOME/bad-home/.ai/agents/bad.md" <<'EOF'
---
name: bad
description: "quoted"
---
Body
EOF
if env HOME="$TEST_HOME/bad-home" AI_HOME="$TEST_HOME/bad-home/.ai" "$TEST_HOME/.ai/scripts/sync-codex-agents.sh" >/dev/null 2>&1; then
  die "sync-codex-agents.sh accepted quoted description"
fi
if env HOME="$TEST_HOME/bad-home" AI_HOME="$TEST_HOME/bad-home/.ai" "$TEST_HOME/.ai/scripts/sync-gemini-agents.sh" >/dev/null 2>&1; then
  die "sync-gemini-agents.sh accepted quoted description"
fi

mkdir -p "$TEST_HOME/bad-fm-home/.ai/agents"
cat > "$TEST_HOME/bad-fm-home/.ai/agents/nofm.md" <<'EOF'
description: plain line without frontmatter
Body
EOF
if env HOME="$TEST_HOME/bad-fm-home" AI_HOME="$TEST_HOME/bad-fm-home/.ai" "$TEST_HOME/.ai/scripts/sync-gemini-agents.sh" >/dev/null 2>&1; then
  die "sync-gemini-agents.sh accepted missing frontmatter"
fi
if env HOME="$TEST_HOME/bad-fm-home" AI_HOME="$TEST_HOME/bad-fm-home/.ai" "$TEST_HOME/.ai/scripts/sync-codex-agents.sh" >/dev/null 2>&1; then
  die "sync-codex-agents.sh accepted missing frontmatter"
fi

cat > "$TEST_HOME/bad-fm-home/.ai/agents/nofm.md" <<'EOF'
---
name: unclosed
description: unclosed frontmatter
Body
EOF
if env HOME="$TEST_HOME/bad-fm-home" AI_HOME="$TEST_HOME/bad-fm-home/.ai" "$TEST_HOME/.ai/scripts/sync-gemini-agents.sh" >/dev/null 2>&1; then
  die "sync-gemini-agents.sh accepted unclosed frontmatter"
fi
if env HOME="$TEST_HOME/bad-fm-home" AI_HOME="$TEST_HOME/bad-fm-home/.ai" "$TEST_HOME/.ai/scripts/sync-codex-agents.sh" >/dev/null 2>&1; then
  die "sync-codex-agents.sh accepted unclosed frontmatter"
fi

cat > "$TEST_HOME/bad-fm-home/.ai/agents/nofm.md" <<'EOF'
---
name: badmodel
description: Invalid Gemini model ID
gemini-model: gemini-4-hydrogen-high
---
Body
EOF
if env HOME="$TEST_HOME/bad-fm-home" AI_HOME="$TEST_HOME/bad-fm-home/.ai" "$TEST_HOME/.ai/scripts/sync-gemini-agents.sh" >/dev/null 2>&1; then
  die "sync-gemini-agents.sh accepted invalid gemini-model"
fi
pass "unsupported and missing frontmatter rejected"

mkdir -p "$TEST_HOME/empty-home/.ai/agents"
env HOME="$TEST_HOME/empty-home" AI_HOME="$TEST_HOME/empty-home/.ai" "$TEST_HOME/.ai/scripts/sync-gemini-agents.sh" >/dev/null ||
  die "sync-gemini-agents.sh failed on empty agents/"
env HOME="$TEST_HOME/empty-home" AI_HOME="$TEST_HOME/empty-home/.ai" "$TEST_HOME/.ai/scripts/sync-codex-agents.sh" >/dev/null ||
  die "sync-codex-agents.sh failed on empty agents/"
pass "sync scripts succeed with empty agents/"

echo "==> Doctor reports no failures"

env HOME="$TEST_HOME" PATH="/usr/bin:/bin" "$TEST_HOME/.ai/scripts/doctor.sh" > "$TEST_HOME/doctor.log" ||
  { cat "$TEST_HOME/doctor.log"; die "doctor.sh failed"; }
grep -q '^Failures: 0$' "$TEST_HOME/doctor.log" || die "doctor.sh reported failures"
pass "doctor"

rm -rf "$TEST_HOME/.gemini/config/skills/x-handoff"
ln -s "$INSTALL_DIR/skills/handoff" "$TEST_HOME/.gemini/config/skills/x-handoff"
if env HOME="$TEST_HOME" PATH="/usr/bin:/bin" "$TEST_HOME/.ai/scripts/doctor.sh" > "$TEST_HOME/doctor-legacy-skill.log"; then
  die "doctor.sh accepted old Gemini skill symlink"
fi
env HOME="$TEST_HOME" "$TEST_HOME/.ai/bootstrap.sh" >/dev/null
assert_gemini_skill "$TEST_HOME/.gemini/config/skills/x-handoff" "$INSTALL_DIR/skills/handoff"
pass "doctor rejects and bootstrap migrates old Gemini skill link"

echo "==> Doctor reports overrides and unavailable tools accurately"

printf ' \n\t\n' > "$TEST_HOME/.codex/AGENTS.override.md"
env HOME="$TEST_HOME" PATH="/usr/bin:/bin" "$TEST_HOME/.ai/scripts/doctor.sh" > "$TEST_HOME/doctor-whitespace.log" || die "doctor.sh failed"
if grep -q 'AGENTS.override.md shadows' "$TEST_HOME/doctor-whitespace.log"; then
  die "doctor.sh warned on whitespace-only override"
fi
printf 'custom instructions\n' > "$TEST_HOME/.codex/AGENTS.override.md"
mkdir -p "$TEST_HOME/bin"
cat > "$TEST_HOME/bin/agy" <<'EOF'
#!/usr/bin/env bash
echo 'agy error' >&2
exit 1
EOF
cat > "$TEST_HOME/bin/claude" <<'EOF'
#!/usr/bin/env bash
if [[ "$1" == "--version" ]]; then echo 'startup warning' >&2; echo 'test version'; exit 0; fi
if [[ "$1" == plugin && "$2" == validate ]]; then exit 1; fi
exit 0
EOF
cat > "$TEST_HOME/bin/rtk" <<'EOF'
#!/usr/bin/env bash
if [[ "$1" == init ]]; then echo '[ok] Hook: rtk hook claude'; fi
EOF
chmod +x "$TEST_HOME/bin/agy" "$TEST_HOME/bin/claude" "$TEST_HOME/bin/rtk"
env HOME="$TEST_HOME" PATH="$TEST_HOME/bin:/usr/bin:/bin" "$TEST_HOME/.ai/scripts/doctor.sh" > "$TEST_HOME/doctor-tools.log" || die "doctor.sh failed"
grep -q '^! Codex AGENTS.override.md shadows' "$TEST_HOME/doctor-tools.log" || die "doctor.sh missed override"
grep -q '^! Could not list agy agents$' "$TEST_HOME/doctor-tools.log" || die "doctor.sh missed agy error"
grep -q '^! agy installed but version unavailable$' "$TEST_HOME/doctor-tools.log" || die "doctor.sh missed version error"
grep -q '^! Claude component validation failed' "$TEST_HOME/doctor-tools.log" || die "doctor.sh missed Claude validation error"
grep -q '^! RTK Claude hook is on' "$TEST_HOME/doctor-tools.log" || die "doctor.sh missed RTK Claude hook"
grep -q '^✓ claude: test version$' "$TEST_HOME/doctor-tools.log" || die "doctor.sh confused stderr with version"
if grep -Eq '^! agy did not load agent:|^✓ agy: agy error' "$TEST_HOME/doctor-tools.log"; then
  die "doctor.sh misreported agy error"
fi
cat > "$TEST_HOME/bin/agy" <<'EOF'
#!/usr/bin/env bash
if [[ "$1" == agents ]]; then echo builder; else echo 'test version'; fi
EOF
cat > "$TEST_HOME/bin/rtk" <<'EOF'
#!/usr/bin/env bash
if [[ "$1" == init ]]; then echo '[--] Hook: not found'; fi
EOF
env HOME="$TEST_HOME" PATH="$TEST_HOME/bin:/usr/bin:/bin" "$TEST_HOME/.ai/scripts/doctor.sh" > "$TEST_HOME/doctor-agents.log" || die "doctor.sh failed"
grep -q '^✓ agy loads agent: builder$' "$TEST_HOME/doctor-agents.log" || die "doctor.sh missed loaded agent"
grep -q '^! agy did not load agent: debugger$' "$TEST_HOME/doctor-agents.log" || die "doctor.sh missed absent agent"
grep -q '^✓ RTK Claude hook is off' "$TEST_HOME/doctor-agents.log" || die "doctor.sh warned without RTK Claude hook"
rm "$TEST_HOME/.codex/AGENTS.override.md"
pass "doctor reports override and tool errors"

echo "==> Doctor compares generated agents by content"

touch -t 200001010000 \
  "$TEST_HOME/.gemini/config/agents/builder/agent.md" \
  "$TEST_HOME/.codex/agents/builder.toml"
env HOME="$TEST_HOME" PATH="/usr/bin:/bin" "$TEST_HOME/.ai/scripts/doctor.sh" > "$TEST_HOME/doctor-mtime.log" ||
  { cat "$TEST_HOME/doctor-mtime.log"; die "doctor.sh failed after mtime change"; }
if grep -Eq '^! .*builder(/agent\.md|\.toml)' "$TEST_HOME/doctor-mtime.log"; then
  cat "$TEST_HOME/doctor-mtime.log"
  die "doctor.sh warned on unchanged content with old mtime"
fi
pass "old mtime does not warn"

printf '\n# edited\n' >> "$TEST_HOME/.gemini/config/agents/builder/agent.md"
printf '\n# edited\n' >> "$TEST_HOME/.codex/agents/builder.toml"
env HOME="$TEST_HOME" PATH="/usr/bin:/bin" "$TEST_HOME/.ai/scripts/doctor.sh" > "$TEST_HOME/doctor-edited.log" ||
  { cat "$TEST_HOME/doctor-edited.log"; die "doctor.sh failed after content edit"; }
grep -q '^! Gemini agent out of date:' "$TEST_HOME/doctor-edited.log" ||
  { cat "$TEST_HOME/doctor-edited.log"; die "doctor.sh missed edited Gemini agent"; }
grep -q '^! Codex agent out of date:' "$TEST_HOME/doctor-edited.log" ||
  { cat "$TEST_HOME/doctor-edited.log"; die "doctor.sh missed edited Codex agent"; }
pass "edited content warns for Gemini and Codex"

echo "==> Local overlays link, sync, pass doctor, and prune on removal"

mkdir -p "$TEST_HOME/.ai/skills.local/local-only" "$TEST_HOME/.ai/skills.local/ask-skill" "$TEST_HOME/.ai/agents.local"
cat > "$TEST_HOME/.ai/skills.local/local-only/SKILL.md" <<'EOF'
---
name: x-local-only
description: Local skill for testing
---
Body
EOF
cat > "$TEST_HOME/.ai/skills.local/ask-skill/SKILL.md" <<'EOF'
---
name: x-ask-skill
description: Local override skill for testing
---
Body
EOF
cat > "$TEST_HOME/.ai/agents.local/local-agent.md" <<'EOF'
---
name: local-agent
description: Local agent for testing
tools: Read
codex-sandbox: workspace-write
---
Local agent body
EOF
cat > "$TEST_HOME/.ai/agents.local/verifier.md" <<'EOF'
---
name: verifier
description: Local override verifier
tools: Read
---
Local verifier body
EOF

env HOME="$TEST_HOME" "$TEST_HOME/.ai/bootstrap.sh" >/dev/null
env HOME="$TEST_HOME" "$TEST_HOME/.ai/bootstrap.sh" >/dev/null

for dir in .claude/skills .agents/skills; do
  assert_link "$TEST_HOME/$dir/x-local-only" "$INSTALL_DIR/skills/local-only"
  assert_link "$TEST_HOME/$dir/x-ask-skill" "$INSTALL_DIR/skills/ask-skill"
done
assert_gemini_skill "$TEST_HOME/.gemini/config/skills/x-local-only" "$INSTALL_DIR/skills/local-only"
assert_gemini_skill "$TEST_HOME/.gemini/config/skills/x-ask-skill" "$INSTALL_DIR/skills/ask-skill"
grep -q 'Local override skill for testing' "$INSTALL_DIR/skills/ask-skill/SKILL.md" ||
  die "Compiled ask-skill not overridden by skills.local"
assert_link "$TEST_HOME/.claude/agents/local-agent.md" "$INSTALL_DIR/agents/local-agent.md"
assert_link "$TEST_HOME/.claude/agents/verifier.md" "$INSTALL_DIR/agents/verifier.md"
grep -q 'Local override verifier' "$INSTALL_DIR/agents/verifier.md" ||
  die "Compiled verifier not overridden by agents.local"
[[ -s "$TEST_HOME/.gemini/config/agents/local-agent/agent.md" && ! -L "$TEST_HOME/.gemini/config/agents/local-agent/agent.md" ]] ||
  die "Missing local Gemini agent"
[[ -s "$TEST_HOME/.codex/agents/local-agent.toml" ]] || die "Missing local Codex agent"
if grep -q '^sandbox_mode[[:space:]]*=' "$TEST_HOME/.codex/agents/local-agent.toml"; then
  die "Local agent emitted obsolete sandbox_mode"
fi
grep -q 'Local override verifier' "$TEST_HOME/.gemini/config/agents/verifier/agent.md" ||
  die "Gemini verifier not overridden by agents.local"
grep -q 'Local override verifier' "$TEST_HOME/.codex/agents/verifier.toml" ||
  die "Codex verifier not overridden by agents.local"

env HOME="$TEST_HOME" PATH="/usr/bin:/bin" "$TEST_HOME/.ai/scripts/doctor.sh" > "$TEST_HOME/doctor-local.log" ||
  { cat "$TEST_HOME/doctor-local.log"; die "doctor.sh failed with local overlays"; }
grep -q '^Failures: 0$' "$TEST_HOME/doctor-local.log" || die "doctor.sh reported failures with local overlays"
grep -q '^! local-agent.md uses obsolete codex-sandbox' "$TEST_HOME/doctor-local.log" || die "doctor.sh missed obsolete local sandbox"
pass "local overlays compiled, linked, synced, not pruned, and pass doctor"

rm -rf "$TEST_HOME/.ai/skills.local" "$TEST_HOME/.ai/agents.local"
env HOME="$TEST_HOME" "$TEST_HOME/.ai/bootstrap.sh" >/dev/null

for dir in .claude/skills .agents/skills; do
  [[ ! -L "$TEST_HOME/$dir/x-local-only" ]] || die "Removed local skill not pruned from $dir"
  assert_link "$TEST_HOME/$dir/x-ask-skill" "$INSTALL_DIR/skills/ask-skill"
done
[[ ! -e "$TEST_HOME/.gemini/config/skills/x-local-only" ]] || die "Removed Gemini skill not pruned"
assert_gemini_skill "$TEST_HOME/.gemini/config/skills/x-ask-skill" "$INSTALL_DIR/skills/ask-skill"
[[ ! -d "$INSTALL_DIR/skills/local-only" ]] || die "Removed compiled local skill not pruned"
if grep -q 'Local override skill for testing' "$INSTALL_DIR/skills/ask-skill/SKILL.md"; then
  die "Compiled ask-skill was not restored to base after skills.local removal"
fi
[[ ! -L "$TEST_HOME/.claude/agents/local-agent.md" ]] || die "Removed local Claude agent not pruned"
[[ ! -f "$INSTALL_DIR/agents/local-agent.md" ]] || die "Removed compiled local agent not pruned"
if grep -q 'Local override verifier' "$INSTALL_DIR/agents/verifier.md"; then
  die "Compiled verifier was not restored to base after agents.local removal"
fi
[[ ! -e "$TEST_HOME/.gemini/config/agents/local-agent" ]] || die "Removed local Gemini agent not pruned"
[[ ! -e "$TEST_HOME/.codex/agents/local-agent.toml" ]] || die "Removed local Codex agent not pruned"
assert_link "$TEST_HOME/.claude/agents/verifier.md" "$INSTALL_DIR/agents/verifier.md"
pass "local overlays pruned and base targets restored after removal"

echo "==> Uninstall previews, then restores the pre-install state"

mkdir -p "$TEST_HOME/elsewhere-real"
ln -s "$TEST_HOME/elsewhere-real" "$TEST_HOME/.claude/skills/uninstall-foreign"
echo "mine" > "$TEST_HOME/.claude/skills/uninstall-mine"
printf '%s\n' "<!-- Generated by ~/.ai/scripts/sync-gemini-agents.sh. Do not edit. -->" > "$TEST_HOME/.gemini/config/agents/legacy.md"

before="$(find "$TEST_HOME" | sort)"
env HOME="$TEST_HOME" DRY_RUN=1 "$TEST_HOME/.ai/scripts/uninstall.sh" >/dev/null
[[ "$before" == "$(find "$TEST_HOME" | sort)" ]] || die "Uninstall dry run changed files"
assert_link "$TEST_HOME/.claude/CLAUDE.md" "$INSTALL_DIR/GLOBAL.md"
pass "uninstall dry run changed nothing"

env HOME="$TEST_HOME" "$TEST_HOME/.ai/scripts/uninstall.sh" >/dev/null

for dir in .claude/skills .claude/agents .gemini/config/skills .agents/skills .agent/skills; do
  for link in "$TEST_HOME/$dir"/*; do
    [[ -L "$link" ]] || continue
    [[ "$(readlink "$link")" != "$INSTALL_DIR/"* && "$(readlink "$link")" != "$TEST_HOME/.ai/"* ]] ||
      die "Managed link remains: $link"
  done
done
[[ ! -L "$INSTALL_DIR" && ! -e "$INSTALL_DIR" ]] ||
  die "Compiled setup remains"
[[ ! -e "$TEST_HOME/.gemini/config/skills/x-handoff" ]] || die "Managed Gemini skill remains"
[[ "$(cat "$TEST_HOME/.gemini/config/skills/x-foreign/SKILL.md")" == keep ]] || die "Foreign Gemini skill removed"
for file in .claude/CLAUDE.md .codex/AGENTS.md .gemini/GEMINI.md .copilot/copilot-instructions.md; do
  [[ ! -L "$TEST_HOME/$file" ]] || die "Link remains: $TEST_HOME/$file"
done

for agent in "$TEST_HOME"/.ai/agents/*.md; do
  agent_id="$(basename "$agent" .md)"
  [[ "$agent_id" != builder ]] || continue
  [[ ! -e "$TEST_HOME/.codex/agents/$agent_id.toml" ]] || die "Generated Codex agent remains: $agent_id"
  [[ ! -e "$TEST_HOME/.gemini/config/agents/$agent_id" ]] || die "Generated Gemini agent remains: $agent_id"
done

[[ ! -L "$TEST_HOME/.codex/AGENTS.md" && "$(cat "$TEST_HOME/.codex/AGENTS.md")" == "old instructions" ]] ||
  die "Original AGENTS.md not restored"
[[ "$(cat "$TEST_HOME/.gemini/config/agents/builder/agent.md")" == "custom gemini builder" ]] ||
  die "Custom Gemini builder not restored"
[[ "$(cat "$TEST_HOME/.codex/agents/builder.toml")" == "custom codex builder" ]] ||
  die "Custom Codex builder not restored"
[[ -L "$TEST_HOME/.claude/skills/uninstall-foreign" ]] || die "Foreign symlink was removed"
[[ -f "$TEST_HOME/.claude/skills/uninstall-mine" ]] || die "Unmarked file was removed"
[[ ! -e "$TEST_HOME/.agents" ]] || die "Empty .agents folder left behind"
[[ ! -e "$TEST_HOME/.gemini/config/agents/legacy.md" ]] || die "Legacy flat Gemini agent remains"
[[ ! -e "$pw_config" ]] || die "Generated Playwright config remains"
[[ ! -e "$TEST_HOME/.playwright" ]] || die "Empty .playwright folder left behind"
pass "uninstall removes links and generated agents, restores backups, keeps foreign files"

echo "==> Foreign Playwright config is kept"

foreign_home="$TEST_HOME/foreign-home"
mkdir -p "$foreign_home/.playwright"
cp -R "$TEST_HOME/.ai" "$foreign_home/.ai"
echo '{"outputDir": "/custom"}' > "$foreign_home/.playwright/cli.config.json"
env HOME="$foreign_home" "$foreign_home/.ai/bootstrap.sh" >/dev/null
[[ "$(cat "$foreign_home/.playwright/cli.config.json")" == '{"outputDir": "/custom"}' ]] ||
  die "bootstrap.sh changed foreign Playwright config"
env HOME="$foreign_home" "$foreign_home/.ai/scripts/uninstall.sh" >/dev/null
[[ -f "$foreign_home/.playwright/cli.config.json" ]] || die "uninstall.sh removed foreign Playwright config"
pass "foreign Playwright config kept"

echo "==> Custom clone path with spaces survives clone deletion and standalone doctor/uninstall"

CLONE_HOME="$TEST_HOME/clone-home"
mkdir -p "$TEST_HOME/custom dir/formain-setup" "$CLONE_HOME"
cp -R "$REPO/GLOBAL.md" "$REPO/bootstrap.sh" "$REPO/agents" "$REPO/skills" "$REPO/scripts" "$REPO/docs" \
  "$TEST_HOME/custom dir/formain-setup/"
mkdir -p "$TEST_HOME/custom dir/formain-setup/skills/temp-skill"
cat > "$TEST_HOME/custom dir/formain-setup/skills/temp-skill/SKILL.md" <<'EOF'
---
name: x-temp-skill
description: Temporary skill for standalone test
---
Body
EOF

env HOME="$CLONE_HOME" "$TEST_HOME/custom dir/formain-setup/bootstrap.sh" >/dev/null
assert_managed_install "$CLONE_HOME/.config/formain-setup"
[[ -f "$CLONE_HOME/.config/formain-setup/docs/skills.md" ]] || die "docs/skills.md was not compiled"

rm -rf "$TEST_HOME/custom dir"
[[ -f "$CLONE_HOME/.claude/CLAUDE.md" && -f "$CLONE_HOME/.claude/skills/x-unslop/SKILL.md" && -f "$CLONE_HOME/.claude/skills/x-temp-skill/SKILL.md" && -f "$CLONE_HOME/.claude/agents/builder.md" ]] ||
  die "Symlinks broke after deleting Git clone"

env HOME="$CLONE_HOME" PATH="/usr/bin:/bin" "$CLONE_HOME/.config/formain-setup/scripts/doctor.sh" > "$TEST_HOME/doctor-standalone.log" ||
  { cat "$TEST_HOME/doctor-standalone.log"; die "standalone doctor.sh failed after clone deletion"; }
grep -q '^Failures: 0$' "$TEST_HOME/doctor-standalone.log" || die "standalone doctor.sh reported failures"

env HOME="$CLONE_HOME" "$CLONE_HOME/.config/formain-setup/scripts/uninstall.sh" >/dev/null
[[ ! -L "$CLONE_HOME/.config/formain-setup" && ! -e "$CLONE_HOME/.config/formain-setup" ]] ||
  die "Compiled setup remained after standalone uninstall"
[[ ! -e "$CLONE_HOME/.gemini/config/skills/x-unslop" ]] || die "Gemini skill remained after standalone uninstall"
for file in .claude/CLAUDE.md .codex/AGENTS.md .gemini/GEMINI.md; do
  [[ ! -L "$CLONE_HOME/$file" ]] || die "Global link remained after standalone uninstall: $file"
done
for dir in .claude/skills .claude/agents .gemini/config/skills .agents/skills; do
  for link in "$CLONE_HOME/$dir"/*; do
    [[ ! -L "$link" ]] || die "Managed link remained after standalone uninstall: $link"
  done
done
pass "custom clone with spaces compiled, survived clone deletion, and passed standalone doctor/uninstall"

echo "==> Doctor warns on out-of-date compiled files and clears after re-bootstrap"

OOD_HOME="$TEST_HOME/ood-home"
mkdir -p "$OOD_HOME/repo"
cp -R "$REPO/GLOBAL.md" "$REPO/bootstrap.sh" "$REPO/agents" "$REPO/skills" "$REPO/scripts" "$REPO/docs" \
  "$OOD_HOME/repo/"
env HOME="$OOD_HOME" "$OOD_HOME/repo/bootstrap.sh" >/dev/null

printf '\n# updated\n' >> "$OOD_HOME/repo/GLOBAL.md"
printf '\nupdated\n' >> "$OOD_HOME/repo/skills/unslop/SKILL.md"
printf '\nupdated\n' >> "$OOD_HOME/repo/agents/builder.md"
printf '\nupdated\n' >> "$OOD_HOME/repo/docs/skills.md"
printf '\n# updated\n' >> "$OOD_HOME/repo/scripts/uninstall.sh"
rm "$OOD_HOME/.config/formain-setup/scripts/doctor.sh"

env HOME="$OOD_HOME" PATH="/usr/bin:/bin" "$OOD_HOME/repo/scripts/doctor.sh" > "$TEST_HOME/doctor-ood.log" ||
  { cat "$TEST_HOME/doctor-ood.log"; die "doctor.sh failed when compiled setup was out of date"; }
grep -q '^! Compiled GLOBAL.md out of date' "$TEST_HOME/doctor-ood.log" ||
  { cat "$TEST_HOME/doctor-ood.log"; die "doctor.sh missed out-of-date GLOBAL.md"; }
grep -q '^! Compiled skill out of date: unslop' "$TEST_HOME/doctor-ood.log" ||
  { cat "$TEST_HOME/doctor-ood.log"; die "doctor.sh missed out-of-date skill"; }
grep -q '^! Compiled agent out of date: builder.md' "$TEST_HOME/doctor-ood.log" ||
  { cat "$TEST_HOME/doctor-ood.log"; die "doctor.sh missed out-of-date agent"; }
grep -q '^! Compiled docs missing or out of date' "$TEST_HOME/doctor-ood.log" ||
  { cat "$TEST_HOME/doctor-ood.log"; die "doctor.sh missed out-of-date docs"; }
grep -q '^! Compiled script missing or out of date: uninstall.sh' "$TEST_HOME/doctor-ood.log" ||
  { cat "$TEST_HOME/doctor-ood.log"; die "doctor.sh missed out-of-date script"; }
grep -q '^! Compiled script missing or out of date: doctor.sh' "$TEST_HOME/doctor-ood.log" ||
  { cat "$TEST_HOME/doctor-ood.log"; die "doctor.sh missed missing script"; }

env HOME="$OOD_HOME" "$OOD_HOME/repo/bootstrap.sh" >/dev/null
env HOME="$OOD_HOME" PATH="/usr/bin:/bin" "$OOD_HOME/repo/scripts/doctor.sh" > "$TEST_HOME/doctor-refreshed.log" ||
  { cat "$TEST_HOME/doctor-refreshed.log"; die "doctor.sh failed after re-bootstrap"; }
if grep -q 'out of date' "$TEST_HOME/doctor-refreshed.log"; then
  cat "$TEST_HOME/doctor-refreshed.log"
  die "doctor.sh still warned out of date after re-bootstrap"
fi
grep -q '^Failures: 0$' "$TEST_HOME/doctor-refreshed.log" || die "doctor.sh reported failures after re-bootstrap"
pass "out-of-date warnings detected and cleared on re-bootstrap"

echo "==> Legacy ~/.ai and intermediate ~/.config/formain-setup symlink upgrade cleanly"

UPG_HOME="$TEST_HOME/upgrade-home"
mkdir -p "$UPG_HOME/.ai" "$UPG_HOME/.config" "$UPG_HOME/.claude/skills" "$UPG_HOME/.codex/agents" "$UPG_HOME/.gemini/config/agents/builder"
cp -R "$REPO/GLOBAL.md" "$REPO/bootstrap.sh" "$REPO/agents" "$REPO/skills" "$REPO/scripts" \
  "$UPG_HOME/.ai/"
ln -s "$UPG_HOME/.ai" "$UPG_HOME/.config/formain-setup"
ln -s "$UPG_HOME/.ai/GLOBAL.md" "$UPG_HOME/.claude/CLAUDE.md"
ln -s "$UPG_HOME/.config/formain-setup/GLOBAL.md" "$UPG_HOME/.codex/AGENTS.md"
ln -s "$UPG_HOME/.ai/skills/old" "$UPG_HOME/.claude/skills/x-old"
printf '%s\n' "# Generated by ~/.ai/scripts/sync-codex-agents.sh. Do not edit." > "$UPG_HOME/.codex/agents/builder.toml"
printf '%s\n' "<!-- Generated by ~/.ai/scripts/sync-gemini-agents.sh. Do not edit. -->" > "$UPG_HOME/.gemini/config/agents/builder/agent.md"

env HOME="$UPG_HOME" "$UPG_HOME/.ai/bootstrap.sh" >/dev/null

assert_managed_install "$UPG_HOME/.config/formain-setup"
[[ -f "$UPG_HOME/.ai/GLOBAL.md" && -d "$UPG_HOME/.ai/skills/unslop" ]] ||
  die "Source files inside ~/.ai were damaged when replacing ~/.config/formain-setup symlink"
[[ ! -e "$UPG_HOME/.claude/CLAUDE.md.backup" ]] || die "Spurious backup created for CLAUDE.md"
[[ ! -e "$UPG_HOME/.codex/AGENTS.md.backup" ]] || die "Spurious backup created for AGENTS.md"
[[ ! -e "$UPG_HOME/.codex/agents/builder.toml.backup" ]] || die "Spurious backup created for builder.toml"
[[ ! -e "$UPG_HOME/.gemini/config/agents/builder/agent.md.backup" ]] || die "Spurious backup created for Gemini builder"
[[ ! -e "$UPG_HOME/.config/formain-setup.backup" ]] || die "Spurious backup created for formain-setup symlink"
[[ ! -L "$UPG_HOME/.claude/skills/x-old" ]] || die "Dangling legacy skill x-old not pruned"

rm -rf "$UPG_HOME/.ai"
env HOME="$UPG_HOME" PATH="/usr/bin:/bin" "$UPG_HOME/.config/formain-setup/scripts/doctor.sh" > "$TEST_HOME/doctor-upgrade.log" ||
  { cat "$TEST_HOME/doctor-upgrade.log"; die "standalone doctor.sh failed after upgrade and ~/.ai removal"; }
grep -q '^Failures: 0$' "$TEST_HOME/doctor-upgrade.log" || die "doctor.sh reported failures after upgrade"
pass "legacy and symlinked ~/.config/formain-setup upgrade succeeded cleanly"

echo "==> Guards refuse to overwrite a git repo or run from inside ~/.config/formain-setup"

GUARD_HOME="$TEST_HOME/guard-git-home"
mkdir -p "$GUARD_HOME/.config/formain-setup/.git"
echo "keep" > "$GUARD_HOME/.config/formain-setup/keep.txt"
if env HOME="$GUARD_HOME" "$TEST_HOME/.ai/bootstrap.sh" >/dev/null 2>&1; then
  die "bootstrap.sh overwrote git repo at INSTALL_DIR"
fi
[[ -d "$GUARD_HOME/.config/formain-setup/.git" && "$(cat "$GUARD_HOME/.config/formain-setup/keep.txt")" == "keep" ]] ||
  die "bootstrap.sh modified git repo at INSTALL_DIR"

GUARD_HOME2="$TEST_HOME/guard-self-home"
mkdir -p "$GUARD_HOME2/.config/formain-setup"
cp -R "$REPO/GLOBAL.md" "$REPO/bootstrap.sh" "$REPO/agents" "$REPO/skills" "$REPO/scripts" \
  "$GUARD_HOME2/.config/formain-setup/"
if env HOME="$GUARD_HOME2" "$GUARD_HOME2/.config/formain-setup/bootstrap.sh" >/dev/null 2>&1; then
  die "bootstrap.sh ran from inside INSTALL_DIR"
fi
[[ -f "$GUARD_HOME2/.config/formain-setup/GLOBAL.md" ]] || die "bootstrap.sh deleted files when invoked from INSTALL_DIR"
pass "guards refused unsafe INSTALL_DIR overwrites"

printf '\nAll %d checks passed.\n' "$CHECKS"
