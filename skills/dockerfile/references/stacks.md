# Stack Dockerfile recipes

Production templates. Adjust ports, entrypoints, and health paths to match the project. The image tags are examples and go out of date: use the project's versions, or look up a currently supported release and pin it.

## Bun builder and Node.js runtime for SSR

Uses parallel `deps` and Alpine-matched `prod-deps` stages, staged `COPY` around the test gate, a late `ARG`, and a clean Node runtime.

```dockerfile
# syntax=docker/dockerfile:1

FROM oven/bun:1.4.5-alpine AS deps
WORKDIR /app
COPY package.json bun.lock ./
RUN --mount=type=cache,id=bun-alpine,target=/root/.bun/install/cache \
  bun install --frozen-lockfile --ignore-scripts

FROM oven/bun:1.4.5-alpine AS prod-deps
WORKDIR /app
COPY package.json bun.lock ./
# Remove --ignore-scripts only if dependencies compile native addons on install.
RUN --mount=type=cache,id=bun-alpine,target=/root/.bun/install/cache \
  bun install --frozen-lockfile --production --ignore-scripts

FROM deps AS build
COPY tsconfig.json react-router.config.ts vite.config.ts ./
COPY src/ ./src/
RUN bun run typecheck && bun test

COPY public/ ./public/
ARG PUBLIC_APP_URL
RUN <<EOF
set -eu
test -n "$PUBLIC_APP_URL"
bun run build
EOF

FROM node:26.0-alpine AS runtime
WORKDIR /app
ENV NODE_ENV=production

RUN <<EOF
set -eu
apk upgrade --no-cache
rm -rf /usr/local/lib/node_modules/npm /usr/local/bin/npm /usr/local/bin/npx \
  /opt/yarn* /usr/local/bin/yarn /usr/local/bin/yarnpkg \
  /usr/local/lib/node_modules/corepack /usr/local/bin/corepack
mkdir -p /app/data
chown node:node /app/data
EOF

COPY --link --from=prod-deps /app/node_modules ./node_modules
COPY --link --from=build /app/build ./build
COPY --link --from=build /app/package.json ./

USER node
EXPOSE 3000
HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
  CMD ["node", "-e", "fetch('http://127.0.0.1:3000/health').then((r) => process.exit(r.ok ? 0 : 1)).catch(() => process.exit(1))"]

CMD ["node", "./build/server/index.js"]
```

Create writable volume directories such as `/app/data` for SQLite or uploads and `chown` them before `USER` so Docker named volumes inherit non-root ownership.

## Bun all-in-one

```dockerfile
# syntax=docker/dockerfile:1

FROM oven/bun:1.4.5-alpine AS deps
WORKDIR /app
COPY package.json bun.lock ./
RUN --mount=type=cache,id=bun-alpine,target=/root/.bun/install/cache \
  bun install --frozen-lockfile --ignore-scripts

FROM oven/bun:1.4.5-alpine AS prod-deps
WORKDIR /app
COPY package.json bun.lock ./
RUN --mount=type=cache,id=bun-alpine,target=/root/.bun/install/cache \
  bun install --frozen-lockfile --production --ignore-scripts

FROM deps AS build
COPY tsconfig.json ./
COPY src/ ./src/
RUN bun test && bun build ./src/index.ts --outdir ./dist --target bun

FROM oven/bun:1.4.5-alpine AS runtime
WORKDIR /app
ENV NODE_ENV=production
RUN apk upgrade --no-cache

COPY --link --from=prod-deps /app/node_modules ./node_modules
COPY --link --from=build /app/dist ./dist
COPY --link --from=build /app/package.json ./

USER bun
EXPOSE 3000
HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
  CMD ["bun", "-e", "fetch('http://127.0.0.1:3000/health').then((r) => process.exit(r.ok ? 0 : 1)).catch(() => process.exit(1))"]

CMD ["bun", "./dist/index.js"]
```

## Node.js with `pnpm` or `npm`

### `pnpm`

```dockerfile
# syntax=docker/dockerfile:1

FROM node:26.0-alpine AS base
# Node.js 25+ images do not include Corepack.
RUN npm install -g corepack && corepack enable

FROM base AS deps
WORKDIR /app
COPY package.json pnpm-lock.yaml ./
RUN --mount=type=cache,id=pnpm-alpine,target=/root/.local/share/pnpm/store \
  pnpm install --frozen-lockfile --ignore-scripts

FROM base AS prod-deps
WORKDIR /app
COPY package.json pnpm-lock.yaml ./
RUN --mount=type=cache,id=pnpm-alpine,target=/root/.local/share/pnpm/store \
  pnpm install --frozen-lockfile --prod --ignore-scripts

FROM deps AS build
COPY tsconfig.json ./
COPY src/ ./src/
RUN pnpm run typecheck && pnpm test && pnpm run build

FROM node:26.0-alpine AS runtime
WORKDIR /app
ENV NODE_ENV=production

RUN <<EOF
set -eu
apk upgrade --no-cache
rm -rf /usr/local/lib/node_modules/npm /usr/local/bin/npm /usr/local/bin/npx \
  /opt/yarn* /usr/local/bin/yarn /usr/local/bin/yarnpkg \
  /usr/local/lib/node_modules/corepack /usr/local/bin/corepack
EOF

COPY --link --from=prod-deps /app/node_modules ./node_modules
COPY --link --from=build /app/dist ./dist
COPY --link --from=build /app/package.json ./

USER node
EXPOSE 3000
HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
  CMD ["node", "-e", "fetch('http://127.0.0.1:3000/health').then((r) => process.exit(r.ok ? 0 : 1)).catch(() => process.exit(1))"]

CMD ["node", "./dist/index.js"]
```

### `npm` install stages

Replaces the `deps` and `prod-deps` stages above.

```dockerfile
FROM node:26.0-alpine AS deps
WORKDIR /app
COPY package.json package-lock.json ./
RUN --mount=type=cache,id=npm-alpine,target=/root/.npm \
  npm ci --ignore-scripts

FROM node:26.0-alpine AS prod-deps
WORKDIR /app
COPY package.json package-lock.json ./
RUN --mount=type=cache,id=npm-alpine,target=/root/.npm \
  npm ci --omit=dev --ignore-scripts
```

## Python with `uv`

```dockerfile
# syntax=docker/dockerfile:1

FROM python:3.13-slim AS builder
COPY --from=ghcr.io/astral-sh/uv:0.6.14 /uv /uvx /bin/
WORKDIR /app
ENV UV_COMPILE_BYTECODE=1 UV_LINK_MODE=copy

RUN --mount=type=cache,target=/root/.cache/uv \
    --mount=type=bind,source=uv.lock,target=uv.lock \
    --mount=type=bind,source=pyproject.toml,target=pyproject.toml \
    uv sync --frozen --no-install-project --no-dev

COPY pyproject.toml uv.lock ./
COPY src/ ./src/
RUN --mount=type=cache,target=/root/.cache/uv \
  uv sync --frozen --no-dev --no-editable

FROM python:3.13-slim AS runtime
WORKDIR /app
ENV PATH="/app/.venv/bin:$PATH" PYTHONUNBUFFERED=1

RUN <<EOF
set -eu
apt-get update
apt-get upgrade -y --no-install-recommends
rm -rf /var/lib/apt/lists/*
groupadd --system --gid 10001 app
useradd --system --uid 10001 --gid app --no-create-home app
EOF

COPY --link --from=builder /app/.venv /app/.venv

USER 10001:10001
EXPOSE 8000
HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
  CMD ["python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health')"]

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
```

## Go

```dockerfile
# syntax=docker/dockerfile:1

FROM golang:1.27-alpine AS builder
WORKDIR /src

COPY go.mod go.sum ./
RUN --mount=type=cache,target=/go/pkg/mod \
  go mod download

COPY . .
RUN --mount=type=cache,target=/go/pkg/mod \
    --mount=type=cache,target=/root/.cache/go-build \
    CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o /out/server ./cmd/server

FROM gcr.io/distroless/static-debian12:nonroot AS runtime
COPY --link --from=builder /out/server /server

USER nonroot:nonroot
EXPOSE 8080
ENTRYPOINT ["/server"]
```

If you need `scratch` instead of `distroless`, copy `/etc/ssl/certs/ca-certificates.crt` from the builder stage for outbound TLS and set `USER 65532:65532`.

## Static / SPA

```dockerfile
# syntax=docker/dockerfile:1

FROM oven/bun:1.4.5-alpine AS build
WORKDIR /app
COPY package.json bun.lock ./
RUN --mount=type=cache,id=bun-alpine,target=/root/.bun/install/cache \
  bun install --frozen-lockfile --ignore-scripts

COPY . .
RUN bun run build

FROM nginxinc/nginx-unprivileged:1.27-alpine AS runtime
COPY --link --from=build /app/dist /usr/share/nginx/html
COPY --link nginx.conf /etc/nginx/conf.d/default.conf

EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1:8080/health || exit 1
```

## `.dockerignore` baseline template

```gitignore
# VCS
.git
.gitignore
.gitattributes

# Dependencies & caches
node_modules
.venv
__pycache__
*.pyc
.pytest_cache
.mypy_cache
.ruff_cache
.turbo
.vite

# Build outputs
dist
build
out
.next
.react-router
coverage

# Secrets & local env
.env
.env.*
*.pem
*.key

# Docker & compose
Dockerfile*
.dockerignore
compose*.yaml
docker-compose*

# Tests & docs
**/*.test.*
**/*.spec.*
tests
e2e
playwright-report
test-results
*.md
docs

# IDE & OS
.vscode
.idea
.DS_Store
Thumbs.db

# AI agent artifacts
.claude
.agents
.gemini
.playwright-cli
openspec
```
