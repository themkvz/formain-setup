# Skills

Shared skills live in `skills/<name>/SKILL.md`. `bootstrap.sh` links each one as `x-<name>` into `~/.claude/skills/` and `~/.agents/skills/`. Antigravity gets a full copy in `~/.gemini/config/skills/x-<name>/` so its file reader can access the skill and references. After upgrading, run `/skills reload` in an existing Antigravity session.

Examples below use slash commands. **User-invoked only** describes the policy for Claude Code and Codex.

| Client | Run a skill | Discovery |
| --- | --- | --- |
| [Claude Code](https://code.claude.com/docs/en/skills) | `/x-ship-check` | `disable-model-invocation: true` prevents automatic invocation. |
| [Codex](https://developers.openai.com/codex/skills/) | `$x-ship-check` | `agents/openai.yaml` sets `policy.allow_implicit_invocation: false`. Doctor checks for this setting on manual skills. |
| [Antigravity CLI](https://antigravity.google/docs/skills/) | `/x-ship-check` | Antigravity can select skills by description. Google does not document Claude’s manual-only flag. Keep approval requirements in the workflow. |

Stack-specific skills are manual too. Their hint lives in the project that uses the stack, not in global context (see the BFF hint below).

## `x-preferred-stack`

Provides preferred defaults when project does not already establish another choice.

Examples:

* TypeScript
* Bun
* Biome
* React
* React Router
* Tailwind CSS
* shadcn/ui
* Zustand
* TanStack Query
* Hono / Elysia
* Drizzle ORM
* PostgreSQL / MySQL / SQLite

Priority:

```text
existing project
→ project instructions/spec
→ x-preferred-stack
→ ecosystem defaults
```

Existing project architecture always wins.

## `x-find-docs`

Uses Context7 CLI for current framework/library/API documentation.

Use when implementation depends on version-specific behavior, configuration, migrations, setup, or library-specific debugging.

```bash
ctx7 library <name> "<query>"
ctx7 docs <library-id> "<query>"
```

## `x-bff-api-architecture-flow`

User-invoked only. Chooses authentication architecture for React Router v7+ Framework Mode BFFs, external REST/Spring Boot/Elysia APIs, Valkey-backed web sessions, PostgreSQL-backed refresh tokens, and Expo mobile clients.

Covers three modes:

```text
external API, one token
API with access + refresh tokens
own full-stack monorepo
```

Constant across all three: API tokens stay server-side, the browser holds only an opaque session ID, `401` ends the session and `403` does not.

Use when implementing login, registration, session handling, access/refresh tokens, retry behavior, logout, token storage, or authorization boundaries.

## `x-bff-api-client`

User-invoked only. Wires the server-side API client inside a React Router v7+ Framework Mode BFF.

```text
createApiClient()   per-request factory
apiClientContext    React Router context
requireSession      middleware builds client, sets context
<domain>.server.ts  one thin fn per endpoint
route loader        reads client from context
```

The route never builds a client and never sees a token, so auth headers, `401` handling, correlation IDs, timeouts, and logging stay in one file.

Use when adding an API call to a loader, action, or resource route, adding an endpoint wrapper, creating a protected or guest route layout, writing auth middleware, or testing a wrapper or loader.

### BFF project hint

Paste into the `AGENTS.md` of a React Router BFF project, so the agent suggests these skills there:

```md
## Skills

Before work on auth, sessions, tokens, or the server-side API client, suggest
`/x-bff-api-architecture-flow` (auth design) or `/x-bff-api-client` (API client wiring),
and run it only after the user approves.
```

## `x-create-issue`

For both tracker skills, a direct user command authorizes the requested action on the specified target. An agent reading the skill or delegating work can only prepare a draft unless the user authorized publication.

User-invoked only. Creates short, finishable issues from the current conversation: one outcome each, with criteria that can all be met. Separate outcomes become independent related issues, and an unknown solution becomes an investigation with one question. Uses a connected tracker MCP integration or an installed, authenticated CLI, and matches an explicit format, an applicable issue template, or recent relevant issues before using its fallback format.

The fallback body fits the work: a short problem statement and Acceptance criteria for features, tasks, and investigations, What happened, Expected, and Environment for bugs, with no default Context. It fills tracker fields from the tracker's metadata, using only existing values, and sets native relations (parent, blocks, relates to, duplicate) and attachments.

It supports Linear, Jira, Azure DevOps, GitHub, GitLab, and other configured trackers. If no publishing tool is available, it returns each title and body ready to paste.

## `x-issue-comment`

User-invoked only. Posts one short, factual comment per tracker issue, limited to that issue's outcome. Work outside it is reported to the user as a possible separate issue. Uses Changes, Checks, and optional Notes, with Context only when the comment covers part of the issue or the issue text is out of date.

```text
/x-issue-comment        concise comment
/x-issue-comment qa     comment with detailed, reproducible checks
```

Checks distinguish observed results from suggested QA steps. Empty Context, Checks, and Notes are omitted. Uses the same tracker and tool detection as `x-create-issue`; prints the comment ready to paste if no tool is available.

## `x-unslop`

User-invoked only. Removes AI writing patterns from issue text, comments, and other technical text without changing facts, quotes, code, or structure. Returns only the edited text, or the text unchanged when it breaks no rule. `x-create-issue` and `x-issue-comment` apply it by path before they post. Rule numbers are stable ids: 3 to 33 follow cursor pstack `unslop`, 40 and up are local.

## `x-design-patterns`

Finds the design pattern that fits a concrete situation, or rejects one when a plain TypeScript feature suffices. Catalog and rationale follow refactoring.guru; examples are rewritten as idiomatic TypeScript (functions, closures, discriminated unions) with the class form noted where it earns its place.

```text
SKILL.md                 symptom → pattern table, rules, anti-signals
references/<pattern>.md  intent, use when, do not use when, TS example, pitfalls, related
```

Use when structuring new code, refactoring conditionals, duplication, or coupling, reviewing an abstraction, or when a pattern is named.

## `x-write-tests`

Best practices for writing, structuring, reviewing, and pruning test cases across unit, integration, E2E, and Robot Framework suites.

Applies a behavior-first gate both when writing new tests and when pruning existing ones: keep only tests anchored to intended behavior (rejecting tests tied to removed code, platform/type guarantees, private implementation details, duplicates, or test-only production hooks). Covers isolated repeatable test data without hardcoded secrets, scoped setup/teardown with safe cleanup, real outcome assertions, semantic locators, and `.robot` formatting rules.

Automatically invoked when writing, updating, or pruning tests.

## `x-dockerfile`

Writes, optimizes, and reviews Dockerfiles and `.dockerignore` files for BuildKit layer caching, minimal invalidation, small runtime images, and production security.

In review mode, it reports impact-ranked findings with `file:line` references and waits for approval before editing. In write or optimize mode, it inspects the project runtime, lockfiles, native addons, build gates, and writable paths, then applies edits and verifies them.

It covers `# syntax=docker/dockerfile:1`, parallel `deps` and `prod-deps` stages, BuildKit cache mounts, staged `COPY`, late `ARG` declarations, clean runtime stages, PID 1 signal handling, `127.0.0.1` native healthchecks, and non-root ownership. Stack templates live in `references/stacks.md` for Bun with Node, Bun, Node.js, Python with `uv`, Go, and static SPAs.

Automatically invoked when creating, editing, or auditing a Dockerfile or `.dockerignore`.

## `x-playwright-cli`

Provides browser automation for frontend validation:

* navigation
* forms
* interactions
* console errors
* network failures
* screenshots
* user flows
* interactive checks in a headed browser with a task-specific persistent profile
* screenshots, video, and traces as evidence for approving UI changes

Auto-named output goes to the temp folder set in `~/.playwright/cli.config.json` by bootstrap, and only evidence files go into the project's `.playwright-cli/proof/`.

For sign-in, CAPTCHA, Cloudflare challenges and other manual steps, QA opens a visible Playwright window. Complete the step there and tell the agent when you finish. The agent resumes in the same window. A 403 without a challenge requires authorized access.

Paused checks keep the window open. On completion or cancellation, QA closes its browser and deletes the new task profile unless you requested reuse. Existing profiles are preserved. To resume a retained profile, run `playwright-cli -s=<name> open --headed --persistent "<url>"` from the original working directory.

Attaching to a running browser (`attach --cdp=chrome`, extension) is a last resort, only when you ask for it or a profile cannot work.

The agent reports available updates. It upgrades the CLI only on request.

The upstream section from `## Quick start` and all references match [Playwright 1.66.0](https://github.com/microsoft/playwright/releases/tag/v1.66.0). The [standalone CLI](https://github.com/microsoft/playwright-cli/releases) has its own release cycle. Version 0.1.26 bundles a prerelease of Playwright 1.66.0 and can show snapshot revisions such as `r1`.

To compare with the latest stable Playwright after upgrading the CLI, run these commands from the repository root.

```bash
bun add -g @playwright/cli@latest
tmp="$(mktemp -d)"
archive="$(npm pack playwright-core@latest --silent --ignore-scripts --pack-destination "$tmp")"
tar -xzf "$tmp/$archive" -C "$tmp" package/lib/tools/skills/playwright-cli
src="$tmp/package/lib/tools/skills/playwright-cli"
diff -ru skills/playwright-cli "$src"
```

Keep `name: x-playwright-cli`, the local description and `allowed-tools`, and the `Local rules` section.

## `x-review`

Request a read-only code review. By default it covers staged, unstaged and relevant untracked changes. Specify a base for committed branch work. A fresh reviewer can check non-trivial changes independently. The report identifies inline reviews, ranks concrete findings by severity and lists unverified areas. No fixes or tracker writes.

```text
/x-review
/x-review path src/billing
/x-review base main focus on backwards compatibility
```

## `x-handoff`

Use `/x-handoff` to save a concise local note before changing sessions. In Codex, use `$x-handoff`. In the next client, open the same worktree and run `/x-handoff resume` or `$x-handoff resume`. The agent checks the branch, commit, files and prior results before continuing. A note cannot authorize external actions.

One note per worktree lives at `git rev-parse --git-path formain-handoff.md`. It stays outside the tracked files and does not travel with a clone. If the client cannot write Git metadata, copy the sanitized note returned in chat into the next session.

## `x-ship-check`

User-invoked only. Final pre-launch verification for any product type: website, web app, internal tool, backend/API, worker, CLI, or mobile app. Detects the product type, runs the project's own checks, walks the matching checklists, and reports findings with evidence and a ship verdict. Changes nothing.

```text
/x-ship-check
/x-ship-check api https://staging.example.com
```

Report sections: Performance, Security, Best practices, UX, Maintainability, plus "Needs confirmation" for what the repo cannot prove (DNS, backups, store settings). Checklists live in `references/` (core, web, backend, mobile) and load by product type.

## `x-untangle-codebase`

User-invoked only. A structural refactor of the whole codebase, or of one area per run when the codebase is big (it proposes areas ranked by churn, co-change, and size). Asks whether to also prune comments and tests, records a baseline of the project's checks, then lists every hidden link, needless link, surplus piece, and special case in `.untangle/decision-log.md`, with each redesign fix above the problems it solves. Stops for approval of the plan: fixes grouped into batches, highest leverage first, with fixes that touch a public API, data format, or dependency marked `[contract]`. Then fixes the approved batches, searches the scope again (with subagents when it is too big for one context), and repeats until nothing worth fixing is left in scope. Each batch ends with green checks, so a run can stop there; running the skill again resumes from the log. Never commits.

```text
/x-untangle-codebase
/x-untangle-codebase src/billing
```

`scripts/cochange.sh` prints git churn and files that change together; `references/tooling.md` lists skeleton and import-graph commands per ecosystem.

## `x-toloka`

User-invoked only. An experiment, separate from the shared agents. Runs one task unattended: the lead agent agrees on acceptance criteria with you, a model from one vendor writes the code in a separate worktree, and a model from a different vendor verifies it. The two steps repeat until the criteria pass or 3 rounds fail. Takes a plain request, a spec file, an OpenSpec change or an issue. Uses tools that start other agents, such as Paseo, when the session has them, and the `codex`, `agy` and `claude` CLIs otherwise.

Running it approves commits to a `toloka/<slug>` branch and a push of that branch for that run, which overrides the approval rules in `GLOBAL.md`. It never merges, opens a PR, deploys or force-pushes. Notes stay in `.toloka/`, ignored by git. The report counts real defects only the verifier caught, so you can decide whether the second vendor is worth its cost.

```text
/x-toloka openspec/changes/user-auth
/x-toloka add rate limiting to the login endpoint verifier=claude
```

## `x-wait-what`

User-invoked only. Re-explains the last message as a smart caveman: short line, 3–6 steps, why, next action. Keeps real terms and `path:line` references. Runs at low effort to save tokens. Pass the confusing part to narrow it.

```text
/x-wait-what
```

## `x-ask-skill`

Triggers on its own, or run it directly. Reads the current session and recommends the best-fitting skill: shared `x-*` skills first (including manual-only ones the agent cannot see), other installed skills only when they fit better. Returns the pick, the exact command with arguments filled from context, at most one alternative, or "no skill needed". Never runs the pick without a yes. Pass a short problem to steer it.

When it triggers on its own, it adds at most one `Tip:` line with the command, does not interrupt the task, and does not repeat a suggestion in the same session. When you add a manual-only skill, add its situation to the `x-ask-skill` description, or the agent will not know when to suggest it.

```text
/x-ask-skill
```

## `x-design-system-board`

User-invoked only. Generates a design system documentation board (sections DS-00 to DS-05) with dark-theme, tech-blue defaults. Pass product, theme, or brand color to override the defaults.

```text
/x-design-system-board
```

## `x-init`

User-invoked only. Generates or refreshes a `docs/` handoff set for agents and humans (inspired by [orbit's `.ai/`](https://github.com/coollabsio/orbit/tree/main/.ai)): `README.md` index, `PROJECT_OVERVIEW.md`, `ARCHITECTURE.md`, `FEATURES.md`, `DEVELOPMENT.md`, `THREAT_MODEL.md` (repos with auth, sensitive data, payments, or untrusted input), `UI_CONVENTIONS.md` (UI repos), and `lessons.md`. Keeps and links existing docs instead of overwriting them. Writes a minimal root `AGENTS.md` (with a `CLAUDE.md -> AGENTS.md` symlink) that points to `docs/README.md` and asks agents to log dated lessons, and adds a `## Docs` link to the root `README.md`. Offers a short optional `verify` skill that shows agents how to start the app and check a change. Verifies every claim against the code and waits for `OK` before writing files.

```text
/x-init
/x-init src/apps/web
```

## `x-init-cleanup`

User-invoked only. Audits `CLAUDE.md`, `CLAUDE.local.md`, `AGENTS.md`, and `GEMINI.md` across seven layers in one pass. Marks stack/version inventories, `src/` trees, and stale or historical docs as `CUT`, keeps required verification gates, 1-line cross-cutting house constraints, and compact `[file.md](docs/...)` on-demand doc pointers, moves task-specific rules and docs into drafted topic skills, consolidates duplicate root files (including `@AGENTS.md`-only `CLAUDE.md`) into `AGENTS.md` with a `CLAUDE.md -> AGENTS.md` symlink, and waits for `OK` before editing files. Pass `--global` to include global context files.

```text
/x-init-cleanup
/x-init-cleanup --global
```
