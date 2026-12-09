-- Example migration: a table created by app_owner. app_rw and app_ro get their
-- permissions on it from the default privileges in V1, no extra GRANT needed.

\set ON_ERROR_STOP on
\connect app

BEGIN;

SET ROLE app_owner;

CREATE TABLE IF NOT EXISTS app.bets (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id    uuid        NOT NULL,
  amount     numeric(12, 2) NOT NULL CHECK (amount > 0),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS bets_user_id_created_at ON app.bets (user_id, created_at DESC);

RESET ROLE;

COMMIT;
