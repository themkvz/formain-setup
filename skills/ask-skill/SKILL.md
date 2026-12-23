---
name: x-ask-skill
description: >-
  Recommend the installed skill that fits the current situation, including manual-only x-* skills
  the agent cannot see. Use automatically, once per situation, when the user starts or reaches a
  stage a dedicated skill may cover and has not named one: setting up or trimming agent docs,
  designing auth or an API client, creating or commenting on tracker issues, cleaning up AI-sounding
  text, reviewing a finished change, preparing a launch, restructuring a messy codebase, building a
  design system, pausing or resuming work, or not understanding the last answer. Also use when the
  user asks which skill to use. Skip small direct tasks and work a loaded skill already covers.
argument-hint: "[problem, optional]"
allowed-tools: Bash(head -n 20 ~/.agents/skills/x-*/SKILL.md) Read(~/.agents/skills/x-*/**) Read(~/.config/formain-setup/docs/skills.md)
---

# Ask Skill

Pick the skill that best fits what the user is doing right now. Recommend only; never run the picked skill until the user says yes.

Two modes:

- **Asked:** the user ran this skill or asked which skill to use. Follow every step and answer in the full shape.
- **Automatic:** you loaded it without being asked about skills. Do the user's task as usual and add at most one suggestion line. Never pause the task, ask a question, or mention that you checked.

## 1. Understand the situation

The input is the session, not a task name. Read the recent conversation: what was asked, what was done, what files and tools are involved, where the work stands (planning, building, debugging, reviewing, shipping, reporting). If the user typed text after the command, treat it as the problem they want solved and weigh it over older history. In asked mode with an empty session and no text, ask one short question about what they are trying to do.

## 2. Collect the skills

Shared skills are the user's own setup and come first. `bootstrap.sh` links active shared skills, including `skills.local` overrides, under `~/.agents/skills/x-*`. Read their frontmatter:

```bash
head -n 20 ~/.agents/skills/x-*/SKILL.md
```

If shell access outside the active workspace is blocked by a sandbox, read `~/.config/formain-setup/docs/skills.md` and `SKILL.md` files via file-read tools instead of running `head`.

Descriptions can span several lines (`description: >`), so read up to the second `---`; if a file's output has no second `---`, Read that file. Skip `x-ask-skill` itself. The installed name is the frontmatter `name` (`x-<dir>`).

Note `disable-model-invocation: true`: Claude Code hides these skills from automatic selection. Codex uses `policy.allow_implicit_invocation: false` in `agents/openai.yaml`. Do not assume Antigravity honors either setting. Note `argument-hint` for the command line.

Other installed skills (plugins, `anthropic-skills:*`, `expo:*`, built-ins) come from the skill list already in your context. Consider them only when no shared skill fits well, or when one is clearly better for this situation.

## 3. Choose

Match on what the skill does against where the work stands, not on shared keywords. A skill that reports on finished work fits after building, not before. Prefer the narrowest skill that covers the need. If nothing fits better than doing the work directly, say so: a forced pick wastes the user's time.

## 4. Answer

Use `$x-<name>` in Codex and `/x-<name>` in Claude Code or Antigravity. Preserve the native invocation for other installed skills.

### Automatic mode

End the reply to the user's task with one line:

```markdown
**Tip:** `<client command> <arguments filled from context>`: <why it helps now>
```

- If the skill would replace the work itself, not follow it, put the line before you start, then continue without waiting.
- Say nothing when no skill clearly fits, when the skill triggers on its own (load it instead), or when you already suggested it or the user ignored or declined it in this session.

### Asked mode

Use this shape:

```markdown
**Pick:** `x-<name>`: <one line why it fits this session>
**Run:** `<client command> <arguments filled from context>`
**Alt:** `<name>`: <when to choose it instead>
**Run it?**
```

- **Run:** fill the arguments from the session (issue key, URL, path) when known; otherwise keep the `argument-hint` placeholder. For a skill without `disable-model-invocation`, add "(also triggers on its own)".
- **Alt:** at most one line; omit when there is no real alternative. A non-shared skill goes here unless it clearly beats every shared one.
- Nothing fits: replace Pick/Run with `**No skill needed:** <one line why>` and offer to do the work directly.
