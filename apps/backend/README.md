# apps/backend — Nex sync API

Node.js + PostgreSQL REST/JSON API for cross-device sync. It is built and
tested — device auth (`/auth`), the sync exchange (`/sync`), read routes
(`/notes`, `/tags`), feedback (`/feedback`) and health checks
(`/health`, `/health/live`, `/health/ready`) — and CI runs the live
SyncClient against it with PostgreSQL. The Android pairing screen is available in the regular app. Sync requires
explicit pairing and a compatible test server.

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

## Android text sync beta

- Use a dedicated test database and synthetic data. Start the backend with
  `NEX_ENABLE_TEXT_SYNC_BETA=1` in a non-production environment. Serve it through
  HTTPS with a certificate the Android test devices trust.
- For the first device, provision a test library in `users` and a short-lived
  one-use code in `pairing_codes` (SHA-256 of a random 32-byte base64url code).
  An already-paired phone can issue the next code from the app. Devices use
  separate expiring tokens. Disconnect requests revocation on the server and
  clears the token locally even when offline.
- Open **Settings → Data and backup → Device sync beta** in the regular
  Android app. No special client build is needed. The same local library can pair again to the same test
  library and HTTPS address after disconnect. The server keeps text-sync
  deletion markers without note contents so stale uploads cannot bring deleted
  notes back after re-pairing.
- For the local integration suite, use the synthetic device fixtures from
  CI's sync matrix. Set `NEX_TEST_MODE=1` only on the disposable matrix server
  so the suite can reset its fixture library. Run
  `RUN_SYNC_MATRIX=1 RUN_TEXT_SYNC_MATRIX=1 dart test --concurrency=1 test/sync_matrix_test.dart test/text_sync_matrix_test.dart`
  in `packages/data` with `SYNC_BASE_URL`, `SYNC_TOKEN_DEVICE_A`,
  `SYNC_TOKEN_DEVICE_B` and the server's `SYNC_PAGE_SIZE` set.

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
