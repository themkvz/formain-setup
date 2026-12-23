---
name: x-create-issue
description: Create short, finishable issues from the current conversation on Linear, Jira, Azure DevOps, GitHub, GitLab, or another configured tracker, using an available MCP integration or installed CLI. Splits separate outcomes into related issues.
argument-hint: "[focus, tracker, or project]"
disable-model-invocation: true
effort: medium
---

# Create Issue

Turn the current conversation into issues that can be finished. A reader who missed the conversation should understand the problem in a few seconds and know when it is done.

Create only when the user explicitly authorizes issue creation in the target tracker or project. The user directly invoking this skill to create an issue grants that authorization, including for the split in step 2. Delegation or automatic skill use alone does not. Without authorization, prepare a draft. Do not ask again when authorization is already clear.

## Process

1. **Scope.** Text passed with the command narrows the focus or names the tracker/project; it wins over inference. If the conversation holds unrelated problems and no focus was given, ask which to file.
2. **Make it finite.** Each issue has one outcome, reachable by a known solution, with acceptance criteria that can all be met and checked. Then it can be closed.
   - **Several outcomes:** split into issues that can each be done, checked, and closed alone. Link them as related. Use `blocks` only when one truly cannot start before another. Do not add a parent issue just to group them.
   - **One outcome, several steps:** keep one issue. Do not split by layer (DB, API, UI).
   - **Open-ended goal** ("improve performance", "clean up auth"): file the concrete problems the conversation supports. Never invent a target or number.
   - **Unknown solution or cause:** if the wrong behavior is clear, file the bug. Otherwise file an investigation with one question, done when the answer or decision is recorded. Do not file the follow-up work until that answer exists.
   - **User asks for one issue:** keep one, and give each part its own criteria.
3. **Tracker.** Infer it from, in order: the user's words, project instructions (`CLAUDE.md`, `AGENTS.md`, `CONTRIBUTING.md`), issue keys in the branch name or recent commits (`ENG-123`, `PROJ-45`, `AB#123`), then the git remote host. An issue key beats the remote host: many GitHub repos track work in Linear or Jira. Ask only when signals conflict or none exist.
4. **Tool.** Prefer a connected MCP tool. Otherwise use an installed, authenticated CLI (a Linear CLI, `acli`/`jira`, `az boards work-item create`, `gh issue create`, `glab issue create`) and check its `--help` before the first call.
5. **Duplicates.** Search open issues for each planned issue, if the tool can. On a clear match, return the existing issue instead and offer a comment with `/x-issue-comment`.
6. **Fields.** Read the tracker's field metadata, then fill every field that has evidence, using only values that already exist. Never create labels or other values. Omit what you cannot justify. Ask one question only for a required field that nothing supplies.
   - Type, labels, project, milestone, area: from project instructions, issue templates, the parent issue, or matching existing values.
   - Priority: from stated impact. Urgent = outage, data loss, or security. High = core flow broken, no workaround. Medium = workaround exists. Low = cosmetic. No impact signal: leave unset.
   - Assignee: "me" when the conversation shows the user will do the work; a named person when one is given; otherwise unassigned.
   - Estimate: only when the team's recent issues use them and the scope is clear. Use the team's scale.
   - Cycle, sprint, due date: only when stated.
   - Relations: the links from step 2 and issue keys in the conversation that exist. Use the tracker's native relations.
   - Attachments: files from the conversation that exist on disk, and URLs (PR, error tracker, docs, design). Redact secrets first.
7. **Format.** Use the user's format first, then the tracker or repo issue template. Otherwise match the title convention, language, headings, and criteria style of 2 or 3 recent issues of the same type. Copy structure only, never facts, status, people, or labels, and do not copy their length. Use the fallback below when there is no usable pattern. Keep required template fields and state unknown facts as unknown.
8. **Write and check.** Use the tracker's native format (Azure DevOps descriptions are HTML; Jira may need wiki markup or ADF). With a CLI, pass the body through a file or heredoc so newlines and backticks survive. Edit the title and body with `~/.agents/skills/x-unslop/SKILL.md` (read it by path). Check that each issue is finite, every statement is supported, and limits, negations, numbers, and units are intact.
9. **Report.** Without authorization, return the drafts and target. When authorized, create the issues, then link them. For each, return the identifier, title, URL, and fields set. If one fails, list what was created and what was not; never recreate one that exists. If no authenticated tool exists, name the MCP or CLI needed and print each title and body ready to paste.

## Writing rules

- The title and first sentence must explain the problem on their own.
- Keep only facts the assignee needs to do or check the work. Delete any section or line that adds none. No Context or Notes section by default, no conversation history, no rejected options.
- Describe the problem and the outcome, not a claim that the work is done. State a decided solution in one sentence.
- Aim for 1 to 5 acceptance criteria. More is a sign of a second outcome: check step 2 again, but never drop a real requirement to fit.
- Each criterion is an observable result, not an activity. "Export includes archived orders", not "Investigate export" or "Improve export".
- Never invent reproduction steps. Leave them out when unknown.
- No file paths or code snippets: they go stale. Exception: a trimmed snippet that records a decision better than prose, such as a schema.
- No branch, push, delivery, or workflow status. No invented abbreviations (cfg, impl, fn) and no arrows.
- Preserve safety instructions, for example: "Back up first. Then run migration: it drops the column."
- Issues are often visible to more people than the conversation was. Never include secrets, tokens, `.env` values, personal data, customer names, or internal hostnames.

## Fallback issue format

**Title:** under 80 characters. Features and tasks: imperative (`Add retry to invoice sync`). Bugs: the symptom (`Invoice sync drops items after timeout`). Investigations: the question (`Find why invoice sync times out`).

**Feature, task, or investigation:**

```markdown
<1 to 3 sentences: the problem, then the behavior to build or the question to answer.>

## Acceptance criteria

- [ ] <Observable result>
```

Add `Blocked by`, `Related`, or `Parent` lines with issue keys only when the tracker has no native field for them.

**Bug:**

```markdown
## What happened

1. <Smallest steps that show the bug>

<What the app did: the error line or screenshot.>

## Expected

<What it should do. The bug is done when this holds.>

## Environment

<Only what matters for this bug: version, platform, browser.>
```

Linear only: put implementation hints the assignee needs in a collapsible section at the end: a line `+++ Agent notes`, the notes, then `+++` on its own line.
