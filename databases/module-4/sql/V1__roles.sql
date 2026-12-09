-- Least-privilege roles in the `app` database of learning-pg.
--
-- Group roles without LOGIN carry the permissions; people and services get
-- them by membership. Logins are IAM users (iam_users in cloud-sql-postgres),
-- so there are no passwords to hand out.
--
--   app_owner  owns the schema and its objects; migrations run as it
--   app_rw     the application: read and write data, no DDL
--   app_ro     analysts, support, the bastion: read only
--
-- Run once as postgres, the way a migration tool (Flyway, Atlas, Liquibase)
-- would run it from the application's pipeline. Safe to run again.

\set ON_ERROR_STOP on
\connect app

BEGIN;

DO $$
BEGIN
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'app_owner') THEN
    CREATE ROLE app_owner NOLOGIN;
  END IF;
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'app_rw') THEN
    CREATE ROLE app_rw NOLOGIN;
  END IF;
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'app_ro') THEN
    CREATE ROLE app_ro NOLOGIN;
  END IF;
END
$$;

-- postgres on Cloud SQL is not a superuser: it needs membership to create
-- objects on behalf of app_owner and to set its default privileges
GRANT app_owner TO postgres;

-- Nobody gets anything by default
REVOKE ALL ON DATABASE app FROM PUBLIC;
GRANT CONNECT ON DATABASE app TO app_owner, app_rw, app_ro;

-- Application data lives in its own schema, not in public
CREATE SCHEMA IF NOT EXISTS app AUTHORIZATION app_owner;
REVOKE ALL ON SCHEMA public FROM PUBLIC;
GRANT USAGE ON SCHEMA app TO app_rw, app_ro;

-- Objects that already exist
GRANT SELECT ON ALL TABLES IN SCHEMA app TO app_ro;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA app TO app_rw;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA app TO app_rw;

-- Objects that migrations create later as app_owner
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA app
  GRANT SELECT ON TABLES TO app_ro;
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA app
  GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO app_rw;
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA app
  GRANT USAGE, SELECT ON SEQUENCES TO app_rw;

-- Logins: IAM users, name = SA email without .gserviceaccount.com
GRANT app_rw TO "learning-app@gcp-learning-bohdan88.iam";
GRANT app_ro TO "db-bastion@gcp-learning-bohdan88.iam";

-- Every session of the app looks in its schema first
ALTER ROLE "learning-app@gcp-learning-bohdan88.iam" SET search_path = app;
ALTER ROLE "db-bastion@gcp-learning-bohdan88.iam" SET search_path = app;

COMMIT;
