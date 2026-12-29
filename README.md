# Formain Setup

A unified configuration system for AI coding agents, shared skills, and development workflows.

Write your agent instructions, skills, and subagents once in this repository, and install them in Claude Code, Codex CLI, and Google Antigravity CLI (`agy`, Gemini).

**Who it's for:** developers who use more than one AI coding agent and want the same baseline behavior in all of them without copying files between tool folders.

## Key features

* **One global instruction file.** `GLOBAL.md` is compiled into `~/.config/formain-setup/` and linked as `CLAUDE.md`, `AGENTS.md`, and `GEMINI.md`.
* **Shared skills.** Skills under `skills/`, covering docs lookup, test authoring, BFF authentication, design patterns, browser checks, release checks, issue tracking, codebase refactoring, and more. See [docs/skills.md](docs/skills.md).
* **Shared subagents.** Builder, debugger, project manager, QA assistant, QA lead, security reviewer, and verifier. See [docs/agents.md](docs/agents.md).
* **Codex agent generation.** Markdown agents are converted to the TOML format Codex needs.
* **Safe bootstrap.** A dry-run mode, plus backups of files it replaces.
* **Health check.** `doctor.sh` checks the compiled setup, links, skills, agents, script syntax, JSON/TOML configs, and installed CLIs.
* **Smoke test and CI.** `scripts/test.sh` runs bootstrap, sync, and doctor against a throwaway home folder. GitHub Actions runs it on Linux and macOS.

## SDLC coverage

The main agent selects work by risk and available evidence. A small fix can stay inline. A visual change may need only QA. For larger tasks, you see the plan, meaningful progress and verification results. See [how agents work together](docs/agents.md#choosing-agents).

| Stage | Agents | Skills | Responsibility |
| --- | --- | --- | --- |
| Plan & scope | — *(main agent)* | `x-init`, `x-init-cleanup`, `x-create-issue` | Generate project docs, set up or trim repo context files, clarify specs, scope work, and create issues. |
| Track & route | `project-manager` | `x-create-issue`, `x-issue-comment`, `x-unslop` | Route issues, check blockers, keep tracker status in sync with code, post concise updates. |
| Design | — *(main agent)* | `x-preferred-stack`, `x-design-patterns`, `x-bff-api-architecture-flow`, `x-design-system-board` | Pick stack defaults, structure code and auth flows, outline UI design tokens. |
| Build & fix | `builder`, `debugger` | `x-bff-api-client`, `x-find-docs`, `x-write-tests`, `x-dockerfile`, `x-untangle-codebase` | Implement specs, find root causes, check current docs, write behavior-first tests, optimize Dockerfiles, untangle codebase structure. |
| Browser | `browser-autopilot` | `x-playwright-cli` | Fill forms, operate sites and read dashboards in reusable headed sessions. |
| Verify & QA | `verifier`, `qa-assistant`, `qa-lead` | `x-write-tests`, `x-playwright-cli`, `x-issue-comment`, `x-unslop` | Run features, add edge-case tests, verify UI flows in a real browser, run first-time-user rounds before launch, post QA comments. |
| Review & ship | Main or independent reviewer, `security-reviewer` | `x-review`, `x-ship-check` | Review the diff, assess security risk or check release readiness. |
| Pause & resume | Main | `x-handoff` | Save task context locally and check it against the worktree before continuing. |

## Architecture

```mermaid
flowchart LR
  subgraph repo["Repository (any folder)"]
    G["GLOBAL.md"]
    S["skills/*/ + skills.local/*/"]
    A["agents/*.md + agents.local/*.md"]
  end

  C["~/.config/formain-setup/<br/>(compiled)"]

  G -- copy --> C
  S -- compile --> C
  A -- compile --> C

  C -- symlink --> CL["~/.claude/CLAUDE.md"]
  C -- symlink --> CX["~/.codex/AGENTS.md"]
  C -- symlink --> GM["~/.gemini/GEMINI.md"]

  C -- "symlink as x-*" --> SK["~/.claude/skills/<br/>~/.agents/skills/"]
  S -- "copy as x-*" --> GS["~/.gemini/config/skills/"]

  C -- symlink --> AG["~/.claude/agents/"]
  A -- "sync-gemini-agents.sh" --> GA["~/.gemini/config/agents/*/agent.md"]
  A -- "sync-codex-agents.sh" --> CT["~/.codex/agents/*.toml"]
```

This repository is the source of truth. `bootstrap.sh` compiles `GLOBAL.md`, winning skills, agents, docs, and helper scripts into `~/.config/formain-setup/` and installs client links and copies. Moving or deleting the Git clone never breaks your setup. Re-run `./bootstrap.sh` after editing files in the repository.

### Notable decisions

* **Antigravity gets local skill copies.** Antigravity can deny reads when a symlink resolves into `~/.config`. Bootstrap replaces its managed skill links with full directories under `~/.gemini/config/skills/`, including references. Claude Code and Codex keep their symlinks.
* **Antigravity and Codex agents are generated.** Antigravity expects native tool names in a YAML list and rejects Claude model tiers, so `scripts/sync-gemini-agents.sh` writes `~/.gemini/config/agents/<name>/agent.md`. Codex needs TOML, so `scripts/sync-codex-agents.sh` turns the description, body, and `codex-*` frontmatter keys of each `agents/*.md` into `~/.codex/agents/<name>.toml`. [Codex subagents](https://learn.chatgpt.com/docs/agent-configuration/subagents) inherit the parent session’s sandbox and approvals. Start a read-only session when review work must stay read-only.
* **Small global context.** `GLOBAL.md` only holds behavior useful in nearly every session: scope, evidence-first investigation, minimal changes, verification, safety, and concise communication. Framework and project knowledge lives in skills or in each project.
* **Skills load on demand.** Most skills require explicit invocation in Claude Code and Codex. See [skill discovery and invocation](docs/skills.md) for client differences.
* **Safety lives in tool permissions, not prompts.** Rules such as "approval before push" and "no force push or `git reset --hard`" belong in each tool's permission settings. This repository doesn't manage those settings.
* **CLIs over context-heavy MCP servers.** It uses the Context7 CLI and Playwright CLI instead of their MCP servers.
* **Token-efficient tooling.** RTK compresses shell output in Codex, and the Ponytail Claude plugin encourages smaller implementations. Keep the RTK hook off in Claude Code: it rewrites commands after auto mode reviews them, so [auto mode can refuse them](https://code.claude.com/docs/en/errors#hook-changed-input-after-review). `doctor.sh` checks for Ponytail and warns if the RTK Claude hook is on.
* **Project knowledge stays in the project.** Architecture, commands, and specs belong in each repository (for example via OpenSpec), not in global config.

## Compatibility

What `bootstrap.sh` sets up for each tool:

* **Claude Code:** `~/.claude/CLAUDE.md`, `~/.claude/skills/x-*`, `~/.claude/agents/*.md`
* **Codex CLI:** `~/.codex/AGENTS.md`, `~/.codex/agents/*.toml` (generated)
* **Google Antigravity CLI (`agy`):** `~/.gemini/GEMINI.md`, `~/.gemini/config/skills/x-*`, `~/.gemini/config/agents/*/agent.md` (generated)
* **Shared skills:** Codex and recent Antigravity releases also scan `~/.agents/skills/x-*`.

Requirements:

* Bash, Git, and a system that supports symlinks.
* Optional, for `doctor.sh`: `jq` (JSON checks), and Python 3.11+ (`tomllib`, for TOML checks).
* Optional, used by some skills: `ctx7` (Context7 CLI), `playwright-cli`, and `rtk`.

The scripts have been run on Linux with Bash 5.2 and on macOS with the system Bash 3.2. Windows isn't supported natively, because bootstrap relies on Bash and symlinks in your home folder.

## Quick start

Clone the repository into `~/.ai`, or any folder you prefer, then run commands from inside it:

```bash
git clone https://github.com/themkvz/formain-setup.git ~/.ai
cd ~/.ai
```

Preview what bootstrap would change (nothing is written):

```bash
DRY_RUN=1 ./bootstrap.sh
```

Apply:

```bash
./bootstrap.sh
```

Check the result:

```bash
./scripts/doctor.sh
```

Run the doctor from the clone to detect stale instructions, agents, skills, docs and installed helper scripts. Re-run `./bootstrap.sh` to refresh them. The standalone doctor can only inspect the installed copy.

A healthy setup ends with `Failures: 0`. Review warnings even when the checks pass. A global Codex override can hide the shared instructions, and a CLI can fail to load valid files.

| Client | How to check the active setup |
| --- | --- |
| Claude Code | Use [`/memory`](https://code.claude.com/docs/en/memory) to inspect loaded instructions. Run `claude plugin validate ~/.config/formain-setup --strict` to check compiled skills and agents. Plugin directory submission checks do not apply to this local setup. |
| Codex CLI | Run `codex doctor` for client health. Check [instruction precedence](https://developers.openai.com/codex/guides/agents-md/) if `~/.codex/AGENTS.override.md` exists or you set a custom `CODEX_HOME`. Bootstrap uses the default paths. |
| Antigravity CLI | Run `agy agents` to list discovered agents. Use `/skills reload` after changing skills. The generator targets Antigravity, not the separate Gemini CLI agent format. |

What bootstrap does with files that already exist:

* **An existing `CLAUDE.md`, `AGENTS.md`, `GEMINI.md`, or agent file** is moved to `<file>.backup` (or `<file>.backup.<timestamp>` if a backup exists) before the link is created.
* **Unmanaged skill directories** are left alone. Bootstrap refreshes marked Antigravity copies from the winning source. Keep edits in `skills/` or `skills.local/`.
* **Existing symlinks** are replaced except for unrelated Antigravity skill links.
* **Dangling symlinks and marked generated agent files** whose source was removed are pruned; foreign links and unmarked files are left alone.

Bootstrap doesn't touch tool permissions, credentials, authentication, or other local-only settings.

## Uninstall

Preview what uninstall would remove or restore (nothing is written):

```bash
DRY_RUN=1 ./scripts/uninstall.sh
```

Apply:

```bash
./scripts/uninstall.sh
```

It removes only symlinks managed by this setup, marked Antigravity skill copies, the compiled `~/.config/formain-setup/` directory, and generated agent files that carry the sync marker. Each removed item is replaced by its `<file>.backup` original, if one exists. Foreign links and unmarked files are never touched, and the repository clone is not deleted. Timestamped `<file>.backup.<timestamp>` files are left in place and listed at the end for manual review. Both `~/.config/formain-setup/scripts/doctor.sh` and `~/.config/formain-setup/scripts/uninstall.sh` work standalone even without the Git clone.

Rollback: run `uninstall.sh` to remove the links, then run `bootstrap.sh` again to reinstall.

## Usage

* Global instructions: edit `GLOBAL.md` in the repository and re-run `./bootstrap.sh`.
* Skills: run `/x-ship-check` in Claude Code or Antigravity and `$x-ship-check` in Codex. Full list: [docs/skills.md](docs/skills.md).
* Agents: run `./bootstrap.sh` to refresh all three clients. For just the generated Antigravity and Codex files, run:

  ```bash
  ./scripts/sync-gemini-agents.sh
  ./scripts/sync-codex-agents.sh
  ```
* Local overlays: put private or machine-specific overrides in `skills.local/<name>/SKILL.md` and `agents.local/<name>.md` (both gitignored; matching names override `skills/` and `agents/`), then re-run `./bootstrap.sh`.
* Standalone scripts: `~/.config/formain-setup/scripts/doctor.sh` and `~/.config/formain-setup/scripts/uninstall.sh` work standalone even without the Git clone.

## Repository layout

```text
formain-setup/
├── GLOBAL.md                     global instructions for every tool
├── bootstrap.sh                  creates links and generated config
├── agents/                       shared subagents (Markdown + frontmatter)
├── agents.local/                 gitignored local subagent overlays
├── skills/<name>/SKILL.md        shared skills, some with references/
├── skills.local/                 gitignored local skill overlays
├── scripts/
│   ├── lib.sh                    shared paths, markers, and helpers (sourced)
│   ├── doctor.sh                 health check
│   ├── test.sh                   smoke test in a throwaway home folder
│   ├── uninstall.sh              removes links and generated agents, restores backups
│   ├── sync-gemini-agents.sh     agents/*.md → ~/.gemini/config/agents/<name>/agent.md
│   └── sync-codex-agents.sh      agents/*.md → ~/.codex/agents/*.toml
└── docs/                         skill and agent reference
```

## Testing

CI runs syntax checks and the smoke test on Linux and macOS, and ShellCheck on Linux, for pushes to `main` and pull requests. Before committing, run the smoke test. It uses a temporary home folder and never touches your real one:

```bash
./scripts/test.sh
```

```bash
DRY_RUN=1 ./bootstrap.sh
```

```bash
./scripts/doctor.sh
```

`doctor.sh` writes nothing outside a temporary folder that it removes. It reads your config and runs `--version`, `claude plugin list`, `rtk init --show`, and `rtk gain` for the CLIs that are installed.

## Contributing

Issues and pull requests are welcome. Keep changes small and in line with the decisions above:

* Put new specialized knowledge in a skill (`skills/<name>/SKILL.md`), not in `GLOBAL.md`.
* Add a new skill or agent to [docs/skills.md](docs/skills.md) or [docs/agents.md](docs/agents.md).
* Run the checks under [Testing](#testing).
* Never commit credentials, tokens, `.env` values, or machine-specific paths.

## Credits

This setup is inspired by the work of:

* [Poteto](https://github.com/poteto), author of [pstack](https://github.com/cursor/plugins/tree/main/pstack). `x-unslop` follows its `unslop` rules.
* [Matt Pocock](https://github.com/mattpocock)
* [Thariq Shihipar](https://github.com/ThariqS)
* [Boris Cherny](https://github.com/bcherny)
* [Andrej Karpathy](https://github.com/karpathy)
* [Andras Bacsai](https://github.com/andrasbacsai)
* [Refactoring.Guru](https://refactoring.guru/design-patterns), whose pattern catalog `x-design-patterns` uses.

## License

[MIT](LICENSE), except `skills/playwright-cli/`, which is copied from `@playwright/cli` and keeps its [Apache-2.0](skills/playwright-cli/LICENSE) license.
