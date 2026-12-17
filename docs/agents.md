# Agents

Canonical agent definitions live in `agents/*.md`.

## Debugger

Investigates failures and traces symptoms to root cause before recommending smallest fix.

## Security Reviewer

Reviews changed attack surface for concrete security vulnerabilities and trust-boundary problems.

## Builder

Implements a decided change (approved spec, known-cause fix, mechanical multi-file edit) on Haiku at high effort, then stops. Spawned proactively; limited to Read, Glob, Grep, Edit, Write, Bash, and Skill.

## Verifier

Runs the feature, adds edge-case tests at medium effort, reports problems without changing code.

## Project Manager

Routes issues, checks blockers, and keeps tracker issues in sync with the code: reads issues, compares them with code and git history, posts updates, ticks criteria that have evidence, sets status (Done only on request), creates issues on request. Does not plan features or test behavior.

## QA Assistant

Verifies an issue's change, or a changed UI behavior from a brief, in the browser, by tests, and by code. Reports Done / Missing / Differs / Not covered, posts the evidence comment, ticks verified criteria, and sets the confirmed status.

QA and Verifier follow the [interactive browser workflow](skills.md#x-playwright-cli) for sign-in and manual challenges. QA waits for the handoff to finish before updating the tracker.

Project Manager and QA Assistant read `~/.agents/skills/x-issue-comment/SKILL.md` (and `~/.agents/skills/x-create-issue/SKILL.md` for the project manager) by path, because those skills set `disable-model-invocation`. Those skills read `~/.agents/skills/x-unslop/SKILL.md` by path in the same way.

Claude Code reads the [Markdown agent definitions](https://code.claude.com/docs/en/sub-agents) directly. The `tools` and `disallowedTools` fields apply to Claude. Antigravity gets translated tools. Codex does not import those lists.

Antigravity requires native tool names in a YAML list and rejects Claude model tiers, generated from every `agents/*.md` with:

```bash
./scripts/sync-gemini-agents.sh
```

Codex requires TOML definitions, generated from every `agents/*.md` (description and `codex-*` keys come from the frontmatter) with:

```bash
./scripts/sync-codex-agents.sh
```

[Codex subagents](https://learn.chatgpt.com/docs/agent-configuration/subagents) inherit permissions, approval settings, and MCP servers from the parent. A read-only role description cannot prevent writes. Use `codex --sandbox read-only` for an enforced read-only filesystem review. Use a parent session with workspace writes for implementation or test edits.

**Upgrading local agents.** Remove `codex-sandbox` from `agents.local/*.md` and rerun `./bootstrap.sh`. The generator no longer emits `sandbox_mode`. If an older client enforced that field, set the parent sandbox before upgrading.

## Model settings

Use `model` and `effort` for Claude Code, `codex-model` and `codex-effort` for Codex, and `gemini-model` for Antigravity. Claude aliases can resolve to different versions over time.

Current picks:

| Agents | Claude | Codex | Antigravity |
| --- | --- | --- | --- |
| `builder`, `project-manager`, `qa-assistant` | `haiku` / high | `gpt-6.1-terra` / high | `flash` |
| `debugger`, `security-reviewer`, `verifier` | `opus` / medium | `gpt-6.2-sol` / high | `inherit` |

[Antigravity subagents](https://antigravity.google/docs/subagents/) select a tier. Use `inherit` to follow the session model, or `flash` or `pro` to request a tier. The generator also accepts `flash_lite`, validated with `agy` 1.5.32. Session flags such as `--model` and `--effort` apply to the CLI session.
