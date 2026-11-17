-- 2026-11-14 — committee test accounts (DEMO_MODE only). Run as postgres via tools\Apply-UserAccounts.ps1.
-- Idempotent: safe to run again. Creates ONE table in schema app (never in lms) and grants the runtime role what
-- tools\Demo-Accounts.ps1 (-Init / -Check / -Revoke, run as lms_group_app) and the backend need. No rows are added here.
--   login         : student MSSV (lms."user".idnumber) or teacher LMS username
--   password_hash : BCrypt only (CHECK), never a plain password
\set ON_ERROR_STOP on
DO $$
BEGIN
    IF current_database() NOT IN ('lms_mobile_group_real', 'lms_mobile_group_real_v2') THEN
        RAISE EXCEPTION 'GUARD: user_accounts only on lms_mobile_group_real or _v2, not %', current_database();
    END IF;
END
$$;

BEGIN;
CREATE TABLE IF NOT EXISTS app.user_accounts (
    user_id       bigint      PRIMARY KEY,
    login         varchar(64) NOT NULL,
    password_hash varchar(100) NOT NULL CHECK (password_hash LIKE '$2%'),
    role          varchar(16) NOT NULL CHECK (role IN ('STUDENT', 'TEACHER')),
    created_at    timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX IF NOT EXISTS user_accounts_login_lower_uq ON app.user_accounts (lower(login));
COMMENT ON TABLE app.user_accounts IS 'Committee test accounts (DEMO_MODE). Filled by tools\Demo-Accounts.ps1 -Init, emptied by -Revoke.';
GRANT SELECT, INSERT, UPDATE, DELETE ON app.user_accounts TO lms_group_app;
COMMIT;
