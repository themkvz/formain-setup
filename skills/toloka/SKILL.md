---
name: x-toloka
description: "Experiment: run one task unattended from spec to a pushed branch. A model from one vendor writes the code, and a model from a different vendor verifies it. The two steps repeat until the acceptance criteria pass or 3 rounds fail. Use only on explicit request."
argument-hint: "<task, spec path or issue> [builder=codex] [verifier=agy]"
disable-model-invocation: true
---

# Toloka

Toloka (толока) is a Ukrainian word for neighbors who meet to finish one big job together.

- **Lead:** you, the agent that reads this skill. You write the criteria and briefs, start the workers, commit, and decide whether the work passes. You never write the code.
- **Builder:** the worker that writes the code and tests.
- **Verifier:** the worker that checks the builder's commit. It never checks its own code.
- **Vendor:** the company that makes the model, such as OpenAI, Anthropic or Google.
- **Round:** one build, one commit and one verification.

## Permissions

The user starts this skill by hand. For this run only, this section replaces the approval, delegation and retry rules in the global instructions.

You may do these without asking:

- Create a worktree and a `toloka/<slug>` branch, commit to that branch, and push it when the run passes.
- Send the task and the repository code to the builder's and verifier's vendors.
- Make design decisions that the spec leaves open. Record each decision with the options you rejected.

Never do these:

- Change files in the user's checkout, except the notes in `.toloka/`. Never touch the user's uncommitted changes.
- Push any other branch, force-push, merge, open a PR, deploy or publish.
- Run migrations or destructive commands against a database, server or service that other people use.
- Copy `.env` files into the worktree or put secrets in a brief. If a check needs them, report it as unverified.
- Retry a denied action in another form. If the run needs the denied action, stop and report it.
- Start a worker in a mode that skips permission checks, such as bypass or full access.

Project instructions about code, tests and style still apply.

## 1. Agree on the acceptance criteria

The task can be plain text, a spec file, an OpenSpec change or an issue. Turn it into numbered acceptance criteria. A command or an observation must be able to prove each one.

For each criterion, state which inputs it covers and which it does not. Without that limit, the verifier can keep failing the work on rarer and rarer inputs.

If a missing answer would change the result, ask all your questions now in one message. After this step, do not ask again. Make the decision yourself, or stop and report.

If the task is one small edit, tell the user that toloka costs more than it gives, and stop.

## 2. Set up

```bash
git worktree add ../<repo>-toloka-<slug> -b toloka/<slug>
```

1. Create the branch from the current commit. Run git in the worktree as `git -C <worktree> ...`, because some agent CLIs refuse `cd <worktree> && git commit`.
2. Create `.toloka/<slug>/` in the user's checkout, and put `*` in `.toloka/.gitignore`. Save every brief and reply there. Keep the criteria, decisions and the result of each round in `run.md`.
3. Install dependencies in the worktree. Run the project's checks (tests, lint, types, build) once and record which ones already fail.
4. Choose the builder and the verifier.

If the notes folder and the branch already exist, read `run.md` and continue from the last recorded step.

How to choose the workers:

- The builder's model and the verifier's model must come from **different vendors**. Compare models, not CLIs: `agy` can also run Claude models.
- Use the workers the user named. Otherwise, build with Codex and verify with a Gemini model through `agy`. If one of them is unavailable, use Claude in its place.
- If only one vendor is available, use it for both workers, and say in the report that the verifier was not from a different vendor.

## 3. Start a worker

Start a new session for every brief. Do not resume an old one. The branch and the notes folder hold everything the next worker needs. Run each worker in the background and stop it after 30 minutes.

**If the session has tools that start other agents**, such as Paseo, use them. Open the worktree as a workspace, start the worker there with the brief, and wait for the notification that it finished. If the worker asks for a permission, allow only what the Permissions section allows.

**Otherwise, use the CLIs.** Run them from the worktree:

```bash
codex exec -s workspace-write -o <reply> - < <brief>
agy --mode auto --sandbox -p "$(cat <brief>)" < /dev/null > <reply>
claude -p --permission-mode auto < <brief> > <reply>
```

You can use another agent CLI if it runs unattended without skipping permission checks.

If a worker stops on a quota, login or timeout error, send the same brief to another vendor's model. The builder and the verifier must still come from different vendors. If no such model is left, stop and report.

## 4. Build and verify

Split a big task into parts that can each be verified. Finish one part before you start the next. For each part:

1. **Build.** Send the builder brief.
2. **Commit.** Read the diff. If it contains changes outside the task, send the builder a new brief to remove them. Run the project's checks, then commit.
3. **Verify.** Send the verifier brief for that commit. Do not include the builder's reply or your own opinion. Do not commit files that the verifier leaves in the worktree.
4. **Decide.** Read the verdict on the last line of the verifier's reply:
   - `FAIL`: reproduce each finding. If a finding breaks a criterion on an input the criterion covers, send it to the builder with the steps to reproduce, and start the next round. Record all other findings for the report.
   - `BLOCKED`: the verifier could not run a check. Run that check yourself and record the output.
   - `PASS`: accept it only if every criterion has evidence and the project's checks show no new failure.

Stop after 3 failed rounds on the same part. Never weaken a criterion or a test to get a pass.

### Builder brief

```text
You are the builder. You run unattended and nobody can answer questions. When
something is unclear, make the smallest reasonable choice and list it in your reply.
The user has already approved this work, so do not wait for approval.
Do not commit, push, start other agents or edit files outside this folder.

Task: <the task, or the current part of it>
Acceptance criteria: <numbered list, with the inputs each one covers>
Read first: <files and project instructions>
Checks to run: <commands>
Findings to fix: <from round 2 on: each confirmed finding with steps to reproduce>

Make the smallest change that meets the criteria. Add tests for new behavior.
Reply with the files you changed, the checks you ran with their results, and
the choices you made.
```

### Verifier brief

```text
You are the verifier. Another agent wrote this change. Assume it is wrong until
you prove that it works. You run unattended and nobody can answer questions.
Do not edit project files, commit, push or start other agents.

Change to verify: git diff <commit before the run>..<commit to verify>
Acceptance criteria: <numbered list, with the inputs each one covers>
Checks to run: <commands>

Run the code for every criterion. Also try edge cases that the tests skip.
Mark each criterion PASS, FAIL or BLOCKED, and show the command and its output.
Use BLOCKED when you cannot run the check, and say why.
A FAIL needs steps to reproduce and an input that the criterion covers.
List problems outside the criteria as notes, not as FAIL.
The last line must be exactly VERDICT: PASS, VERDICT: FAIL or VERDICT: BLOCKED.
```

## 5. Finish

If every part passes and the repository has a remote, push the branch. If there is no remote, leave the branch local. If the run stopped before a pass, do not push. Keep the worktree in all cases and give the user the command that removes it.

Report:

- **Result:** passed or stopped, with the branch and commit.
- **Criteria:** each criterion with its evidence.
- **Rounds:** who built, who verified and what the verifier found in each round.
- **Caught by the verifier:** the real defects that the builder and the project's checks missed, and the number of false findings. If there are no real defects, write "none". The user needs this to decide whether to keep toloka.
- **Decisions:** each decision with the options you rejected.
- **Gaps:** what was not verified.
- **Time:** how long the run took.
