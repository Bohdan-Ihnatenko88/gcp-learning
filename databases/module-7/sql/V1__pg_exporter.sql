-- Role for postgres_exporter: pg_monitor reads pg_stat_* views and settings,
-- no access to table data. Run as postgres, like module-4/sql.

\set ON_ERROR_STOP on
\connect app

BEGIN;

-- CONNECT was revoked from PUBLIC in module-4/sql/V1__roles.sql
GRANT CONNECT ON DATABASE app TO "pg-exporter@gcp-learning-bohdan88.iam";
GRANT pg_monitor TO "pg-exporter@gcp-learning-bohdan88.iam";

COMMIT;
