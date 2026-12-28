---
name: x-issue-comment
description: Post a short, factual comment on a Linear, Jira, Azure DevOps, GitHub, GitLab, or other tracker issue. Use `qa` to include detailed, reproducible checks in the same format.
argument-hint: "[qa] [issue keys or URLs] [preview URL] [focus]"
disable-model-invocation: true
effort: medium
---

# Issue Comment

Draft one comment per issue about the work done. Post only when the user explicitly authorizes the comment and target. The user directly invoking this skill to post grants that authorization. Delegation or automatic skill use alone does not. Do not ask again when authorization is already clear.

Readers are product managers, leads, developers, and QA, who give a comment a few seconds. It says what changed for the product and what, if anything, the reader must do. Implementation details belong in the PR.

## Process

1. **Scope.** Arguments win over inference. They may contain `qa`, issue keys or URLs, a preview or staging URL, and a focus (for example, "only the export fix").
2. **Issue.** Find it in this order: the arguments, the conversation, an issue key in the branch name (`ENG-123`, `PROJ-45`, `AB#123`, `123-fix-login`), recent commit messages. If none is found or the signals conflict, ask.
3. **Tracker and tool.** Infer the tracker from, in order: the user's words, project instructions (`CLAUDE.md`, `AGENTS.md`), the issue key format, then the git remote host. An issue key beats the remote host. Prefer a connected MCP tool; otherwise an installed, authenticated CLI (a Linear CLI, `acli`/`jira`, `az boards`, `gh issue comment`, `glab issue note`). Check a CLI's `--help` before the first call. Only add a comment: do not change the issue's status, assignee, or labels.
4. **Read the issue.** Fetch its title, description, and acceptance criteria, and skim recent comments. Use its terms and language. Do not repeat what the issue or earlier comments already say.
5. **Gather the facts.** Start from the conversation. Fill gaps from the branch: `git log <base>..HEAD --oneline`, `git diff <base>...HEAD --stat`, and the full diff only where the behavior change is unclear. Find the base from the PR, or `main`/`master`. For `qa`, look at what else uses the changed code to pick regression checks.
6. **Keep it finite.** Cover only this issue's outcome. For several issues, give each its own part of the work and do not repeat one comment across them. Each request to the reader is one action with a clear end: an answer, a decision, or an expected result. Leave work outside this issue out of the comment. Tell the user about it in your reply and offer a separate related issue with `/x-create-issue`.
7. **Write** the comment in the format below, in the tracker's native format (Jira may need wiki markup or ADF; Azure DevOps comments are HTML). With a CLI, pass the body through a file or heredoc so newlines and backticks survive. Edit it with `~/.agents/skills/x-unslop/SKILL.md` (read it by path). Check that every claim is supported and that limits, negations, numbers, and units are intact.
8. **Report or post.** Without authorization, return the proposed comment and target. When authorized, post it and return the issue key, title, and comment URL (or issue URL). If no authenticated tool exists, name the MCP or CLI needed and print the comment ready to paste.

## Format

Use these labels and order. Omit any section with nothing to say; most comments need only **Changes**.

```markdown
**Context**
<One short sentence. Only when the comment covers part of the issue or the issue text is out of date.>

**Changes**
- <Product behavior that changed.>

**Checks**
- <Observed check and result, if useful.>
- To check: <Reproducible action and expected result, if the reader must do it.>

**Notes**
- <A limit, prerequisite, or decision the reader must act on, or an evidence or QA environment link.>
```

The `qa` argument asks for detailed checks in this same structure: include the role, data, action, and expected result needed to repeat each step, with targeted edge cases and regression checks when useful.

Example:

```markdown
**Changes**
- CSV export includes archived orders in the selected date range.

**Checks**
- To check: Export a range with an archived order. Confirm the CSV includes it.
```

## Writing rules

- One fact per bullet, one sentence where possible. Outside `qa` mode, keep only what a reader with a few seconds needs, and always keep a required action or limit.
- Leave out code details unless the reader must act on them, such as a migration, flag, or breaking API change.
- In every language and in `qa` mode, omit raw command lists, environment inventories, and skipped or pending checks (`Перевірено: tests/ts/check`, `Not checked on staging`). If a remaining check needs the reader, write it as `To check`.
- Omit branch, commit, push, deployment, and workflow status (`Not deployed`, `Not committed`).
- No greetings, closers, praise, invented abbreviations (cfg, impl, fn), or arrows.
- Preserve safety instructions, for example: "Back up first. Then run migration: it drops the column."
- Never include secrets, tokens, `.env` values, personal data, customer names, or internal hostnames (issue links and URLs the user gave are fine).
