import assert from "node:assert/strict";
import { describe, it } from "node:test";
import type pg from "pg";

process.env.DATABASE_URL ??=
  "postgresql://user:pass@127.0.0.1:5432/nex-migrate-test";

const { migrate } = await import("./migrate.ts");

describe("migrate", () => {
  it("runs 0010_text_sync_tombstone_backfill.sql on a database that already applied 0009", async () => {
    const alreadyApplied = [
      "0001_init.sql",
      "0002_server_updated_at.sql",
      "0003_tenancy.sql",
      "0004_sync_cursor.sql",
      "0005_tag_identity.sql",
      "0006_shared_sync_sequence.sql",
      "0007_device_token_expiry.sql",
      "0008_note_type_open.sql",
      "0009_text_sync_tombstone.sql",
    ];
    const recorded = new Set<string>(alreadyApplied);
    const executedSql: string[] = [];

    const client = {
      async query(sql: string, params?: unknown[]) {
        executedSql.push(sql);
        if (sql.startsWith("INSERT INTO schema_migrations") && params?.[0]) {
          recorded.add(String(params[0]));
        }
        return { rows: [] };
      },
      release() {},
    };

    const pool = {
      async query(sql: string) {
        if (sql.includes("SELECT version FROM schema_migrations")) {
          return { rows: [...recorded].map((version) => ({ version })) };
        }
        return { rows: [] };
      },
      async connect() {
        return client;
      },
    } as unknown as pg.Pool;

    const applied = await migrate(pool);

    assert.deepEqual(applied, ["0010_text_sync_tombstone_backfill.sql"]);
    assert.ok(
      executedSql.some((sql) =>
        sql.includes("UPDATE notes") && sql.includes("SET text_sync_tombstone = TRUE"),
      ),
      "0010 migration must execute the text_sync_tombstone backfill UPDATE",
    );
    assert.ok(recorded.has("0010_text_sync_tombstone_backfill.sql"));

    // Subsequent runs are a no-op once 0010 is recorded.
    assert.deepEqual(await migrate(pool), []);
  });
});
