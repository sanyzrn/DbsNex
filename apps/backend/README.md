# apps/backend — Nex sync API

Node.js + PostgreSQL REST/JSON API for cross-device sync. It is built and
tested — device auth (`/auth`), the sync exchange (`/sync`), read routes
(`/notes`, `/tags`), feedback (`/feedback`) and health checks
(`/health`, `/health/live`, `/health/ready`) — and CI runs the live
SyncClient against it with PostgreSQL. It is **not deployed and has no
pairing flow in the app yet**; that is release 2.0's work (Phase 2,
04-architecture.md → Sequencing, and items 9–12 in `docs/11-roadmap-2.0.md`).

## Run locally

Use Node.js 26 LTS (26.13 or newer within major 26) with npm. The backend CI,
Docker build/runtime and Node type definitions use the same major. The
standalone feedback worker retains its own Node 22 tooling.

```bash
cp .env.example .env
npm ci --engine-strict
npm run dev        # http://localhost:4000/health
```

A local PostgreSQL instance is expected at `DATABASE_URL`. If it is not
running, the API still starts and `/health` reports `"database": "down"` —
reads fail open (06-development.md → Error Handling).

## Verify

```bash
npm run typecheck
npm run typecheck:eslint-ts
npm run lint
npm test
npm run build
```

## TypeScript toolchain

`typescript` is intentionally aliased to `@typescript/typescript6`: ESLint's
TypeScript parser uses this JavaScript compiler. `@typescript/native` is aliased
to `typescript` 7 and supplies the `tsc` executable used by build/typecheck.
Keep the aliases distinct when updating dependencies; changing either may change
the emitted server build. CI checks both compilers with `typecheck` and
`typecheck:eslint-ts`. Node types follow the Node 26 runtime in the Dockerfile. Upgrade the runtime,
CI, engine range and type definitions together; do not merge standalone major
updates to `@types/node`. CI also verifies the production Alpine image,
including its migration entry point and PostgreSQL readiness.
