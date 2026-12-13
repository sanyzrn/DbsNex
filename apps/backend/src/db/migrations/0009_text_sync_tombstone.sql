-- Keep content-free text-v1 deletions authoritative across device re-pairing.
ALTER TABLE notes
  ADD COLUMN IF NOT EXISTS text_sync_tombstone BOOLEAN NOT NULL DEFAULT FALSE;

UPDATE notes
   SET text_sync_tombstone = TRUE
 WHERE deleted_at IS NOT NULL
   AND type = 'text'
   AND content IS NULL
   AND media_uri IS NULL
   AND media_hash IS NULL
   AND duration_ms IS NULL
   AND NOT text_sync_tombstone;
