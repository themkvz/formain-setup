# Agents

Canonical agent definitions live in `agents/*.md`.

## Choosing agents

The main agent decides which questions need more evidence. These examples illustrate the choices.

| Task | Useful work | When to stop |
| --- | --- | --- |
| Correct a docs link | Check the target inline | The link resolves |
| Fix a clipped mobile menu | QA checks the affected viewport and keyboard behavior | The menu works and the evidence covers the brief |
| Fix a calculation bug | Reproduce it, then add a regression test with the fix | The failing case and affected tests pass |
| Change access rules | Check allowed and denied cases. Request security review for changed trust boundaries | Tests and review cover the relevant permissions |

Use the [completion criteria](../GLOBAL.md#verification) that match the requested outcome. A successful build alone cannot confirm a UI change or a performance improvement. If an environment blocks an important check, report what remains unknown. Request [a code review](skills.md#x-review) for a second opinion or [save a handoff](skills.md#x-handoff) to pause.

For substantial work, expect a short plan and updates when results change the next step. Once scope is agreed, the main agent can repair regressions and repeat affected checks. It stops early if progress stalls, with a maximum of three attempts at the same fix. New scope, external actions and explicit review checkpoints stay with you.

## Debugger

Investigates failures and traces symptoms to root cause before recommending smallest fix.

## Security Reviewer

Reviews changed attack surface for concrete security vulnerabilities and trust-boundary problems. Uses the project's `docs/THREAT_MODEL.md`, when present, for scope, invariants and accepted risks.

## Builder

Implements a decided change (approved spec, known-cause fix, mechanical multi-file edit) on Sonnet at medium effort, then stops. Claude tools are limited to Read, Glob, Grep, Edit, Write, Bash, and Skill.

## Verifier

Checks unresolved runtime behavior and adds tests for coverage gaps. Reports reproducible failures without editing implementation code.

## Project Manager

Compares issues with code and git history. Proposes updates based on evidence and leaves behavior checks to QA.

## QA Assistant

Verifies the requested behavior and labels each criterion Done, Missing, Differs or Not covered. Identifies the evidence for each result.

Both tracker agents report by default. Asking QA to verify an issue does not authorize a comment, checkbox change or status transition. Explicit permission to post a comment covers that comment alone.

QA and Verifier follow the [interactive browser workflow](skills.md#x-playwright-cli) for sign-in and manual challenges. QA waits for the handoff to finish before updating the tracker.

Project Manager and QA Assistant read `~/.agents/skills/x-issue-comment/SKILL.md` (and `~/.agents/skills/x-create-issue/SKILL.md` for the project manager) by path, because those skills set `disable-model-invocation`. Those skills read `~/.agents/skills/x-unslop/SKILL.md` by path in the same way.

## QA Lead

Runs a launch QA round when you ask for it. Five `qa-assistant` agents act as different first-time users (impatient, skeptic, mobile on slow 3G, literal non-native speaker, breaker) and go from the landing page to the first success in a real browser. The lead merges their screenshots and notes into one list ranked by how many users hit each problem, fixes it in one pass and sends five new users through the same flow.

It edits code but never commits. Prices, legal text, product promises, dependencies, migrations and public API or auth changes come back to you as proposals. Point it at an app that runs locally from the repository. It asks before touching production, because the users create accounts and submit junk.

```text
Use qa-lead on http://localhost:3000. First success: the user sends an invoice.
```

A full run starts ten or more agents. Claude Code [lets a subagent start its own subagents](https://code.claude.com/docs/en/sub-agents#let-subagents-spawn-their-own-subagents) unless `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` is `1`. The Antigravity generator maps `Agent` to `invoke_subagent`. Codex documents a limit on concurrent agents (`agents.max_concurrent_threads_per_session`) but not nesting. Where the lead cannot start agents, it walks each user itself, one at a time.

## Client formats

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
| `browser-autopilot` | `haiku` / low | `gpt-6.1-terra` / low | `flash_lite` |
| `builder` | `sonnet` / medium | `gpt-6.1-terra` / high | `flash` |
| `project-manager`, `qa-assistant` | `haiku` / high | `gpt-6.1-terra` / high | `flash` |
| `debugger` | `opus` / medium | `gpt-6.3-astra` / medium | `inherit` |
| `security-reviewer` | `opus` / medium | `gpt-6.3-astra` / high | `inherit` |
| `qa-lead`, `verifier` | `opus` / medium | `gpt-6.2-sol` / high | `inherit` |

[Antigravity subagents](https://antigravity.google/docs/subagents/) select a tier. Use `inherit` to follow the session model, or `flash` or `pro` to request a tier. The generator also accepts `flash_lite`, validated with `agy` 1.5.32. Session flags such as `--model` and `--effort` apply to the CLI session.
