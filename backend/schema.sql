-- D1 schema for the Perch import backend. Apply with:
--   npx wrangler d1 execute perch --remote --file=schema.sql
CREATE TABLE IF NOT EXISTS users (
  id TEXT PRIMARY KEY,
  alias TEXT NOT NULL UNIQUE,            -- local part of the import address
  token_hash TEXT NOT NULL UNIQUE,       -- SHA-256 of the app's bearer token
  legal_name TEXT NOT NULL,              -- used only to match passengers
  created_at TEXT NOT NULL,
  fwd_url TEXT,                          -- Gmail forwarding confirmation link
  fwd_code TEXT,
  last_email_at TEXT,
  skipped_not_passenger INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS flights (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id),
  dedupe_key TEXT NOT NULL,
  departure TEXT NOT NULL,
  data TEXT NOT NULL,                    -- parsed flight JSON; raw emails are never stored
  created_at TEXT NOT NULL,
  UNIQUE (user_id, dedupe_key)
);
CREATE INDEX IF NOT EXISTS flights_user_departure ON flights (user_id, departure);
