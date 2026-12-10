---
name: x-dockerfile
description: >-
  Write, optimize, and review Dockerfiles and .dockerignore files for BuildKit layer caching,
  minimal invalidation, small runtime images, and production security. Use automatically whenever
  creating, editing, or auditing a Dockerfile or .dockerignore.
argument-hint: "[Dockerfile path or focus]"
---

# Dockerfile

Optimize Dockerfiles for fast BuildKit cache hits, small runtime images, clean signal handling, and least-privilege production security.

## Modes

Choose a mode from user intent:

- **Review or audit.** Inspect `Dockerfile`, `.dockerignore`, and the build context. Report findings grouped by `High`, `Medium`, and `Low` impact with `file:line` references and concrete fixes. Wait for approval before editing.
- **Write or optimize.** Inspect the project runtime, lockfile, native addons, build scripts, env vars, health endpoint, writable paths, and update automation. Apply edits directly while preserving ports, env vars, build args, and the healthcheck contract, then verify.

## 1. BuildKit and layer caching

Minimize layer invalidation and maximize parallel execution:

- **Syntax directive.** Start every Dockerfile with `# syntax=docker/dockerfile:1`.
- **Volatility order.** Put stable layers before frequently changed layers: base image, OS packages, dependency manifests, dependency install, source code, and build.
- **Parallel stages.** Split independent work into parallel stages such as `deps` and `prod-deps` so BuildKit runs them concurrently. Never install dev and prod dependencies serially in one stage.
- **Cache mounts.** Use `RUN --mount=type=cache,target=...` for package managers including `bun`, `npm`, `pnpm`, `pip`, `uv`, `go`, `cargo`, `apt`, and `apk`. Add `sharing=locked` on `apt` and `apk` caches to prevent lock races. Set distinct `id=` values when a host builds across different libc targets, such as `glibc` and `musl`, or different toolchains.
- **Strict `.dockerignore`.** Pair every Dockerfile with `.dockerignore`. Exclude `.git`, `node_modules`, build outputs, `.env*`, docs, markdown files, tests, `e2e`, coverage, IDE folders, and agent folders such as `.claude`, `.agents`, `.gemini`, `.playwright-cli`, and `openspec`.
- **Staged `COPY` around gates.** Prefer targeted `COPY` over blanket `COPY . .` when the build runs checks. For example, copy config files and `src/`, run `typecheck` and tests, then copy `public/`, `content/`, or static assets before running `build` so static edits skip test layers.
- **Late `ARG` declarations.** Declare `ARG` right before the `RUN` that uses it. Changing an `ARG` invalidates every following layer in that stage. Never put secrets in `ARG` or `ENV`.
- **Independent runtime copies.** Use `COPY --link` when copying artifacts into a clean runtime stage so copies do not depend on parent layer filesystems. Check ownership and permissions when combining `--link` with `--chown` or existing target directories.
- **Heredocs.** Use `RUN <<EOF` for multi-line shell steps instead of dense `&& \` chains when it improves readability. Start every heredoc script with `set -eu` so a failed command stops the layer.

## 2. Multi-stage and minimal runtime

Keep the final image small, clean, and signal-safe:

- **Clean runtime base.** Start the final stage from a clean runtime image with `FROM <runtime-image> AS runtime`. Never inherit from a shared `base` stage that carries build tools, lockfiles, or extra runtimes such as a `bun` binary in a Node image.
- **Match libc.** Match `glibc` `-slim` or `musl` `-alpine` between the dependency-install stage and the runtime stage when native addons or compiled bindings exist.
- **Strip runtime bloat.** Remove unused package managers such as `npm`, `npx`, `yarn`, and `corepack` in Node runtimes. Run `apk upgrade --no-cache` or remove `/var/lib/apt/lists/*` in the same `RUN`, or use `distroless` or `scratch` for static binaries.
- **PID 1 and signals.** Use exec-form `CMD ["binary", ...]` directly on the server binary or entrypoint. Avoid shell form such as `CMD node ...` and package-manager wrappers such as `bun run start` or `npm start`; they spawn child processes and can swallow `SIGTERM`.
- **Native healthchecks.** Prefer runtime-native probes such as `node -e "fetch(...)"` or `bun -e "fetch(...)"` over installing `curl` or `wget`. Target `127.0.0.1` instead of `localhost` to avoid IPv6 resolution failures in Alpine and Node, and check status code or response body.

## 3. Security and supply chain

Enforce deterministic builds and least privilege:

- **Base image pinning.** Pin explicit version or patch tags such as `oven/bun:1.4.5-alpine` or `node:26.0-alpine` to keep builds and cache keys stable. Add immutable `@sha256:...` digests when Renovate, Dependabot, or compliance rules manage updates; skip raw digest pins in unautomated repos so OS security patches do not freeze.
- **Non-root user.** Run the final container as non-root with `USER node`, `USER bun`, or a numeric UID:GID such as `10001:10001` or `65532:65532`.
- **Least-privilege ownership.** Keep `build/`, `public/`, and `node_modules/` owned by `root` so the runtime user cannot modify them. Only `chown` directories the process writes to at runtime, such as `mkdir -p /app/data && chown node:node /app/data` before `USER`, so named volumes inherit ownership.
- **Deterministic installs.** Enforce lockfiles with `--frozen-lockfile`, `npm ci`, or `uv sync --frozen`. Add `--ignore-scripts` when package lifecycle scripts are not required.
- **Build-time secrets.** Mount secrets with `RUN --mount=type=secret,id=...` instead of passing them through `ARG`, `ENV`, or `COPY` of `.env` or token files. Validate required non-secret build `ARG`s with `test -n "$VAR"` before the build runs.

## 4. Stack references

Read `references/stacks.md` for stack-specific templates covering Bun with Node, Bun, Node.js, Python with `uv`, Go, Static/SPA, and a `.dockerignore` baseline.

## 5. Verification and done checklist

Run static checks after editing:

- `docker buildx build --check .` or `docker build --check .`
- `hadolint Dockerfile` when installed

When a Docker daemon is available and the user requests or allows a build:

- Build the image and verify the container starts and passes its healthcheck.
- Edit one source file and rebuild to confirm dependency layers show `CACHED`.
- Inspect image size and layers with `docker images` and `docker history <image>`.
- Scan for vulnerabilities with `trivy image <image>` or `docker scout cves <image>` when installed.

### Done checklist

- `# syntax=docker/dockerfile:1` is at line 1 and `.dockerignore` excludes VCS, deps, secrets, tests, docs, and agent dirs.
- Independent installs run in parallel stages with BuildKit cache mounts and lockfile-strict flags.
- `COPY` is staged around test and typecheck gates and `ARG` declarations sit right before the consuming `RUN`.
- Final runtime stage uses a clean, libc-matched base with no build tools or unused package managers.
- Runtime runs as non-root with root-owned code, `chown` limited to runtime-writable paths, exec-form `CMD`, and a `127.0.0.1` native healthcheck.
- No secrets appear in `ARG`, `ENV`, or image layers.
