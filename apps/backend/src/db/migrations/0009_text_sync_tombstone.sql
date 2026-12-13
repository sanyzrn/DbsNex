-- Keep content-free text-v1 deletions authoritative across device re-pairing.
ALTER TABLE notes
  ADD COLUMN IF NOT EXISTS text_sync_tombstone BOOLEAN NOT NULL DEFAULT FALSE;
