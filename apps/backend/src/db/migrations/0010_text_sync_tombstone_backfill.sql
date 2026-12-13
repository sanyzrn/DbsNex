-- Backfill pre-0009 content-free text tombstones so retention purge keeps them
-- authoritative across device re-pairing, even on databases that already ran 0009.
UPDATE notes
   SET text_sync_tombstone = TRUE
 WHERE deleted_at IS NOT NULL
   AND type = 'text'
   AND content IS NULL
   AND media_uri IS NULL
   AND media_hash IS NULL
   AND duration_ms IS NULL
   AND NOT text_sync_tombstone;
