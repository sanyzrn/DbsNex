import assert from "node:assert/strict";
import { describe, it } from "node:test";

import { mergeNotes, type NoteRow } from "./merge.ts";

// env.ts validates DATABASE_URL at import time; these unit tests exercise pure
// conflict helpers without connecting to PostgreSQL.
process.env.DATABASE_URL ??=
  "postgresql://user:pass@127.0.0.1:5432/nex-conflict-test";

const {
  detectTextConflict,
  deterministicConflictId,
  reconcileTextFields,
  sha256Hex,
} = await import("./sync-service.ts");

function makeNote(overrides: Partial<NoteRow> = {}): NoteRow {
  return {
    id: "01900000-0000-7000-8000-000000000001",
    type: "text",
    content: "Original text",
    media_uri: null,
    media_hash: null,
    duration_ms: null,
    created_at: "2026-01-01T10:00:00.000Z",
    updated_at: "2026-01-01T10:00:00.000Z",
    deleted_at: null,
    device_id: "device-a",
    rev: 1,
    tag_ids: [],
    ...overrides,
  };
}

describe("detectTextConflict", () => {
  const baseHash = sha256Hex("Original text");

  it("preserves incoming edit when server holds a newer edit from another device", () => {
    const existing = makeNote({
      content: "Edited on B",
      updated_at: "2026-01-01T10:05:00.000Z",
      device_id: "device-b",
      rev: 2,
    });
    const local = makeNote({
      content: "Edited on A",
      updated_at: "2026-01-01T10:02:00.000Z",
      device_id: "device-a",
      rev: 2,
    });
    const resolved = mergeNotes(existing, local);
    const loser = detectTextConflict(existing, local, baseHash, resolved);
    assert.equal(resolved.content, "Edited on B");
    assert.equal(loser?.content, "Edited on A");
    assert.equal(loser?.device_id, "device-a");
  });

  it("preserves existing edit when incoming edit from another device is newer", () => {
    const existing = makeNote({
      content: "Edited on B",
      updated_at: "2026-01-01T10:02:00.000Z",
      device_id: "device-b",
      rev: 2,
    });
    const local = makeNote({
      content: "Edited on A",
      updated_at: "2026-01-01T10:05:00.000Z",
      device_id: "device-a",
      rev: 2,
    });
    const resolved = mergeNotes(existing, local);
    const loser = detectTextConflict(existing, local, baseHash, resolved);
    assert.equal(resolved.content, "Edited on A");
    assert.equal(loser?.content, "Edited on B");
    assert.equal(loser?.device_id, "device-b");
  });

  it("returns null for sequential edits based on current server content", () => {
    const existing = makeNote({
      content: "Original text",
      updated_at: "2026-01-01T10:00:00.000Z",
      device_id: "device-b",
    });
    const local = makeNote({
      content: "Updated sequentially on A",
      updated_at: "2026-01-01T10:05:00.000Z",
      device_id: "device-a",
    });
    const resolved = mergeNotes(existing, local);
    assert.equal(detectTextConflict(existing, local, baseHash, resolved), null);
  });

  it("returns null when only tags changed on the pushing device", () => {
    const existing = makeNote({
      content: "Edited on B",
      updated_at: "2026-01-01T10:05:00.000Z",
      device_id: "device-b",
    });
    const local = makeNote({
      content: "Original text",
      updated_at: "2026-01-01T10:00:00.000Z",
      device_id: "device-a",
      tag_ids: ["tag-1"],
    });
    const resolved = mergeNotes(existing, local);
    assert.equal(detectTextConflict(existing, local, baseHash, resolved), null);
  });

  it("returns null for same-device pushes or identical text", () => {
    const existing = makeNote({
      content: "First edit",
      updated_at: "2026-01-01T10:02:00.000Z",
      device_id: "device-a",
    });
    const sameDevice = makeNote({
      content: "Second edit",
      updated_at: "2026-01-01T10:05:00.000Z",
      device_id: "device-a",
    });
    assert.equal(
      detectTextConflict(
        existing,
        sameDevice,
        baseHash,
        mergeNotes(existing, sameDevice),
      ),
      null,
    );

    const otherSameText = makeNote({
      content: "First edit",
      updated_at: "2026-01-01T10:05:00.000Z",
      device_id: "device-b",
    });
    assert.equal(
      detectTextConflict(
        existing,
        otherSameText,
        baseHash,
        mergeNotes(existing, otherSameText),
      ),
      null,
    );
  });
});

describe("deterministicConflictId", () => {
  it("is stable for lost-ack retries and distinct across users and edits", () => {
    const base = sha256Hex("Original text");
    const loser = sha256Hex("Edited on A");
    const id1 = deterministicConflictId("user-1", "note-1", base, loser);
    const id2 = deterministicConflictId("user-1", "note-1", base, loser);
    const otherUser = deterministicConflictId("user-2", "note-1", base, loser);
    const otherEdit = deterministicConflictId(
      "user-1",
      "note-1",
      base,
      sha256Hex("Edited differently"),
    );

    assert.equal(id1, id2);
    assert.match(
      id1,
      /^[0-9a-f]{8}-[0-9a-f]{4}-5[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/,
    );
    assert.notEqual(id1, otherUser);
    assert.notEqual(id1, otherEdit);
  });
});

describe("reconcileTextFields", () => {
  it("preserves text edit after a peer tag merge kept the text author", () => {
    const existing = makeNote({
      content: "V2",
      updated_at: "2026-01-01T10:10:00.000Z",
      device_id: "device-b",
      rev: 3,
      tag_ids: ["tag-1", "tag-2"],
    });
    const local = makeNote({
      content: "V3",
      updated_at: "2026-01-01T10:06:00.000Z",
      device_id: "device-b",
      rev: 3,
      tag_ids: ["tag-1"],
    });
    const resolved = mergeNotes(existing, local);
    reconcileTextFields(
      existing,
      local,
      { base_rev: 2, base_content_hash: sha256Hex("V2") },
      resolved,
    );
    assert.equal(resolved.content, "V3");
    assert.deepEqual(resolved.tag_ids, ["tag-1", "tag-2"]);
  });

  it("preserves peer tags when a later edit arrives from a pre-merge rev", () => {
    const existing = makeNote({
      content: "V2",
      updated_at: "2026-01-01T10:10:00.000Z",
      device_id: "device-b",
      rev: 3,
      tag_ids: ["tag-1", "tag-2"],
    });
    const local = makeNote({
      content: "V3",
      updated_at: "2026-01-01T10:11:00.000Z",
      device_id: "device-b",
      rev: 3,
      tag_ids: ["tag-1"],
    });
    const resolved = mergeNotes(existing, local);
    reconcileTextFields(
      existing,
      local,
      { base_rev: 2, base_content_hash: sha256Hex("V2") },
      resolved,
    );
    assert.equal(resolved.content, "V3");
    assert.deepEqual(resolved.tag_ids, ["tag-1", "tag-2"]);
  });

  it("applies sequential tag removal when base_rev matches existing.rev", () => {
    const existing = makeNote({
      content: "V2",
      updated_at: "2026-01-01T10:10:00.000Z",
      device_id: "device-b",
      rev: 3,
      tag_ids: ["tag-1", "tag-2"],
    });
    const local = makeNote({
      content: "V2",
      updated_at: "2026-01-01T10:12:00.000Z",
      device_id: "device-a",
      rev: 4,
      tag_ids: ["tag-1"],
    });
    const resolved = mergeNotes(existing, local);
    reconcileTextFields(
      existing,
      local,
      { base_rev: 3, base_content_hash: sha256Hex("V2") },
      resolved,
    );
    assert.deepEqual(resolved.tag_ids, ["tag-1"]);
  });
});
