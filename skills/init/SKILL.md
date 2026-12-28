---
name: x-init
description: "Generate or refresh a project docs/ handoff set for agents and humans (overview, architecture, features, development, threat model, UI conventions, lessons), then link it from a minimal AGENTS.md (with CLAUDE.md symlink) and the root README. Replaces built-in /init."
argument-hint: "[path or rules, optional]"
disable-model-invocation: true
effort: high
---

# Init

Set up a repo so a new agent (or maintainer) can start fast:

- `docs/` holds the project knowledge, read on demand.
- Root `AGENTS.md` stays minimal and points to `docs/README.md`. `CLAUDE.md -> AGENTS.md` lets Claude Code, Codex, and Antigravity share it.
- Root `README.md` links the same index for humans.

Never generate `/init`-style summaries into `AGENTS.md`.

## Principles

- `AGENTS.md` loads on every turn. Keep only undiscoverable global rules, mandatory verification gates, 1-line cross-cutting house constraints, and the docs pointer. Everything else goes to `docs/`.
- Agents do not scan `docs/` on their own. Markdown links (`[file.md](docs/file.md) — when to read`) are lazy pointers: 0 tokens until opened. Never use `@path` imports for docs; Claude Code and Gemini inline them on every turn.
- Docs state what the code cannot show quickly: product rules, data and auth flow, boundaries, invariants, why a choice was made, and traps. Skip package and version inventories, `tsconfig` aliases, full folder trees, and generic coding advice.
- Every claim must be verified against code, config, or the user. Mark unknowns as `TODO(verify): <question>` instead of guessing.
- Docs describe the current state. History belongs in git, not in the docs.
- Write short declarative sentences. Name modules, files, and commands exactly. A doc with only the sections that have real content beats a complete template.

## Doc set

Target folder is `docs/` in the target root. Create only the files that have real content.

| File | Content | Create when |
| --- | --- | --- |
| `README.md` | Index: one line per doc in reading order with when to read it, a 1-paragraph current status, and the first commands (install, dev, verify). Lists other existing docs under `## Other docs`. | Always |
| `PROJECT_OVERVIEW.md` | Product purpose and users, domain terms, roles, main routes or entry points, runtime shape (small text diagram), top-level layout (one line per top folder), and product rules to preserve. | Always |
| `ARCHITECTURE.md` | Composition of backend and frontend, request, data, and auth flow, persistence, external services, boundaries (who may import or call what), generated code, and key shared modules. | Repo has more than a trivial script |
| `FEATURES.md` | Behavior per product area: what the user can do, states, permissions, edge cases, and known gaps. Split into `docs/features/<area>.md` with an index section when it passes ~400 lines. | App with user-facing features |
| `DEVELOPMENT.md` | Requirements, setup, env vars (names only, never values), dev, build, and test commands, the verification gate, test layout, DB and migration workflow, and release or deploy steps. | Always |
| `THREAT_MODEL.md` | Assets to protect, who can reach the system and with what role, trust boundaries and untrusted inputs, invariants every change must keep (for example, "every query filters by tenant"), accepted risks with the reason, and what is out of scope. | Repo has auth, sensitive data, payments, or untrusted input that reaches a server or shell |
| `UI_CONVENTIONS.md` | Design system and tokens, layout and component rules, forms, motion, accessibility, and copy or locale rules. | Repo has a UI |
| `lessons.md` | Dated project-specific traps and corrections, grouped by topic: `- <rule> (<why or incident>, YYYY-MM-DD)`. Seed it with traps found during init. | Always |

Threat model rules:

- Keep the name `THREAT_MODEL.md`. GitHub shows `docs/SECURITY.md` as the public vulnerability reporting policy. Link an existing `SECURITY.md` and never replace it.
- List a risk as accepted only when the user confirms it. Otherwise mark it `TODO(verify)`.
- Never write an unfixed vulnerability into the doc. Report it to the user in chat.

## Process

1. **Resolve the target.** Use the argument path or the repo root. In a monorepo, run per app only when the user names it. Otherwise document the whole repo and note per-app sections.
2. **Inventory existing context.** Read `AGENTS.md`, `CLAUDE.md`, `CLAUDE.local.md`, `GEMINI.md`, `.claude/CLAUDE.md`, root `README.md`, and every file in `docs/`. Classify each existing doc:
   - **Refresh:** an x-init doc from the set above. Update it against the code. Do not recreate it.
   - **Keep and link:** an active guide or a product, business, or spec doc (any language). List it in `docs/README.md` under `## Other docs`. Never overwrite or rename it.
   - **Skip:** historical plans, audits, changelogs, and dated reports. Do not link them, and do not delete them.
3. **Study the repo.** Read manifests and task runners (`package.json`, `Makefile`, `justfile`, `pyproject.toml`, `Cargo.toml`, `go.mod`, `docker-compose*`, CI workflows, hooks such as `.husky/` or `lefthook.yml`), env examples, entry points, routing, data and API layers, auth, migrations, tests, and local skills (`.agents/skills/`, `.claude/skills/`). Trace one real request or user flow end to end. Collect traps for `lessons.md`: generated files not to edit, commands that wipe data, ports, required wrappers, and backend-specific SQL.
4. **Ask once for human-only facts.** Unless the arguments already give them, ask one short question for facts the repo does not show: product purpose and users if unclear, environment quirks (OS, WSL, Docker, VPN), off-limits commands or services, team conventions, known traps, and, when a threat model applies, who the realistic attackers are and which risks are accepted. Tell the user they can reply `none`.
5. **Plan `AGENTS.md`.**
   - **No context file:** draft a minimal `AGENTS.md` with the shape below.
   - **Existing `AGENTS.md`:** add only the `docs/README.md` pointer line from the shape below if it is missing. When a section duplicates a new doc (architecture, folder trees, feature descriptions), propose moving it into that doc and leaving the pointer. Full trimming stays with `/x-init-cleanup`.
   - **Separate `CLAUDE.md`:** if `CLAUDE.md` is empty, a broken symlink, or only `@AGENTS.md`, plan `CLAUDE.md -> AGENTS.md`. If it has unique content, tell the user to run `/x-init-cleanup` and do not touch it.
6. **Plan the root `README.md` change.** Add or update a short `## Docs` section that links `docs/README.md`. If no `README.md` exists, propose a minimal one (name, 1-sentence purpose, quick start, docs link). Never rewrite other README sections.
7. **Offer a verify skill (optional).** If the repo has something to run and no `verify` skill yet, draft a short one with the shape below. Skip it for libraries whose tests already cover everything, or when the user does not want it.
8. **Preview and wait for approval.** Show the preview format below. Write nothing until the user says `OK`.
9. **Write.** Write the docs, then `AGENTS.md`, the symlink (`ln -s AGENTS.md CLAUDE.md`), the README change, and the verify skill if approved. Check that every relative link and every path named in the docs exists. Report files written, line counts, and open `TODO(verify)` items. Never commit.

## AGENTS.md shape

```markdown
# <Project> agent instructions

<1-sentence domain summary, only if the repo name does not make it obvious>

Read [README.md](docs/README.md) first: it lists the project docs in reading order.

## Rules

- <mandatory verification gate, e.g. "Before finishing: `bun run typecheck && bun run lint && bun run test`">
- <1-line cross-cutting house constraint>
- Read [lessons.md](docs/lessons.md) before you change <risky areas>. After a user correction or a non-obvious trap, add a dated lesson there.
```

Keep it under ~30 lines. Do not repeat doc content or a doc link that a skill already routes.

## Verify skill shape

It tells an agent how to start the app and see a change work. Keep it a guide, not a gate: about 15 lines, one main flow, no checklists. Save it as `.agents/skills/verify/SKILL.md` with a symlink `.claude/skills/verify -> ../../.agents/skills/verify`.

```markdown
---
name: verify
description: Start <app> and check that a change works in the running app. Use after changing behavior; skip for docs, comments, and small config edits.
---

# Verify

1. Start: `<command>`, then open `<URL or entry point>`. Reuse a running server.
2. Check the part you changed. If unsure, walk the main flow: <one line>.
3. It works when <what you should see>.

Test data or login: <where to find it, never the values>.
If something cannot run here, say what was not checked and carry on.
```

Use only commands you found in the repo. Mark a start command you did not run as `TODO(verify)`.

## Preview format

````markdown
**Target:** `<root>`

## Docs plan

| File | Action | Sections | ~Lines | Main sources |
| --- | --- | --- | --- | --- |
| `docs/README.md` | create / refresh | <headings> | <n> | <files read> |
| `docs/BRIEF.md` | keep, link | — | — | existing |

## AGENTS.md

```markdown
<full new AGENTS.md, or the diff for an existing one>
```

Symlink: `CLAUDE.md -> AGENTS.md` (<create / exists / skipped: reason>)

## README.md

```diff
<Docs section diff>
```

## Verify skill

```markdown
<full SKILL.md, or "skipped: reason">
```

## Open questions

- <TODO(verify) items that the user can answer now>

**Write these files? Reply OK.**
````
