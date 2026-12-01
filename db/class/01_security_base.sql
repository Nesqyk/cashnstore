-- ========================================================================================
-- PART: James A. Aredidon | Database Security activity (what the stored routines build on)
-- Left out on purpose: the three LOGIN roles (they have passwords printed in the document) and
-- "REVOKE ALL ON SCHEMA public", because the web app uses schema public.
-- Added: CREATE ROLE cashnstore_app (the document grants to it but never creates it).
-- The document shows no CREATE TRIGGER for the audit function, so none is created here.
-- ========================================================================================
CREATE EXTENSION IF NOT EXISTS pgcrypto;
SET search_path = cashnstore, public;

-- ----------------------------------------------------------------------------------------
-- Roles (NOLOGIN: nobody can sign in with them)
-- ----------------------------------------------------------------------------------------
DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'cashnstore_app') THEN CREATE ROLE cashnstore_app NOLOGIN; END IF;
END $$;
DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'cashnstore_owner_grp') THEN CREATE ROLE cashnstore_owner_grp NOLOGIN; END IF;
END $$;
DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'cashnstore_staff_grp') THEN CREATE ROLE cashnstore_staff_grp NOLOGIN; END IF;
END $$;

-- ----------------------------------------------------------------------------------------
-- Unique e-mail, password hashing, Sign Up and Sign In
-- ----------------------------------------------------------------------------------------
ALTER TABLE cashnstore.user_account ADD COLUMN IF NOT EXISTS email VARCHAR(100);
DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'uq_useraccount_email'
                   AND conrelid = 'cashnstore.user_account'::regclass) THEN
        ALTER TABLE cashnstore.user_account ADD CONSTRAINT uq_useraccount_email UNIQUE (email);
    END IF;
END $$;

CREATE OR REPLACE FUNCTION cashnstore.register_user(
    p_username VARCHAR,
    p_password VARCHAR,
    p_full_name VARCHAR,
    p_role VARCHAR,
    p_email VARCHAR
) RETURNS INTEGER AS $$
    -- PART: Aredidon | supporting function (security)

DECLARE
    new_user_id INTEGER;
BEGIN
    INSERT INTO cashnstore.user_account (username, password_hash, full_name, role, email)
    VALUES (p_username, crypt(p_password, gen_salt('bf')), p_full_name, p_role, p_email)
    RETURNING user_id INTO new_user_id;
    RETURN new_user_id;
END;
$$ LANGUAGE plpgsql;

-- KNOWN ISSUE: does not check is_active, so a deactivated account can still sign in.
CREATE OR REPLACE FUNCTION cashnstore.authenticate_user(
    p_username VARCHAR,
    p_password VARCHAR
) RETURNS BOOLEAN AS $$
    -- PART: Aredidon | supporting function (security)

DECLARE
    stored_hash VARCHAR;
BEGIN
    SELECT password_hash INTO stored_hash
    FROM cashnstore.user_account
    WHERE username = p_username;

    IF stored_hash IS NULL THEN
        RETURN FALSE;
    END IF;
    RETURN (crypt(p_password, stored_hash) = stored_hash);
END;
$$ LANGUAGE plpgsql;

-- Demo accounts the test blocks expect (sample passwords from the activity document)
INSERT INTO cashnstore.user_account (username, password_hash, full_name, role, email)
SELECT 'ekeating', crypt('EdaDemoPass#2026', gen_salt('bf')), 'Eda Keating', 'Owner', 'eda.keating@cashnstore.com'
WHERE NOT EXISTS (SELECT 1 FROM cashnstore.user_account WHERE username = 'ekeating');
INSERT INTO cashnstore.user_account (username, password_hash, full_name, role, email)
SELECT 'cashier01', crypt('CashierDemo#2026', gen_salt('bf')), 'Juan Dela Cruz', 'Staff', 'cashier01@cashnstore.com'
WHERE NOT EXISTS (SELECT 1 FROM cashnstore.user_account WHERE username = 'cashier01');

-- ----------------------------------------------------------------------------------------
-- One-time passwords (MFA)
-- ----------------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS cashnstore.user_otps (
    otp_id SERIAL PRIMARY KEY,
    user_id INT NOT NULL REFERENCES cashnstore.user_account(user_id),
    otp_hash VARCHAR(255) NOT NULL,
    expires_at TIMESTAMP NOT NULL,
    is_used BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE OR REPLACE FUNCTION cashnstore.generate_otp(p_user_id INT)
RETURNS VARCHAR
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public
AS $$
    -- PART: Aredidon | supporting function (security)

DECLARE
    v_otp VARCHAR(6);
BEGIN
    v_otp := LPAD((('x' || encode(gen_random_bytes(4), 'hex'))::bit(32)::bigint % 1000000)::text, 6, '0');

    UPDATE user_otps SET is_used = TRUE WHERE user_id = p_user_id AND is_used = FALSE;

    INSERT INTO user_otps (user_id, otp_hash, expires_at)
    VALUES (p_user_id, crypt(v_otp, gen_salt('bf')), CURRENT_TIMESTAMP + INTERVAL '5 minutes');

    RETURN v_otp;
END;
$$;

CREATE OR REPLACE FUNCTION cashnstore.verify_otp(p_user_id INT, p_code VARCHAR)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public
AS $$
    -- PART: Aredidon | supporting function (security)

DECLARE
    rec RECORD;
BEGIN
    SELECT otp_id, otp_hash INTO rec
    FROM user_otps
    WHERE user_id = p_user_id AND is_used = FALSE AND expires_at > CURRENT_TIMESTAMP
    ORDER BY created_at DESC
    LIMIT 1;

    IF NOT FOUND THEN
        RETURN FALSE;
    END IF;

    IF crypt(p_code, rec.otp_hash) = rec.otp_hash THEN
        UPDATE user_otps SET is_used = TRUE WHERE otp_id = rec.otp_id;
        RETURN TRUE;
    END IF;

    RETURN FALSE;
END;
$$;

-- ----------------------------------------------------------------------------------------
-- Audit log
-- ----------------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS cashnstore.audit_logs (
    log_id      SERIAL PRIMARY KEY,
    table_name  VARCHAR(50) NOT NULL,
    operation   VARCHAR(10) NOT NULL,
    record_id   INT,
    db_user     VARCHAR(50) NOT NULL,
    app_user    VARCHAR(50),
    old_data    JSONB,
    new_data    JSONB,
    changed_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_audit_operation CHECK (operation IN ('INSERT', 'UPDATE', 'DELETE'))
);

CREATE OR REPLACE FUNCTION cashnstore.audit_changes()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public
AS $$
    -- PART: Aredidon | supporting function (security)

DECLARE
    v_pk       TEXT  := TG_ARGV[0];
    v_app_user TEXT  := NULLIF(current_setting('app.current_user', true), '');
    v_old      JSONB;
    v_new      JSONB;
BEGIN
    IF TG_OP IN ('UPDATE', 'DELETE') THEN
        v_old := to_jsonb(OLD) - 'password_hash';
    END IF;
    IF TG_OP IN ('INSERT', 'UPDATE') THEN
        v_new := to_jsonb(NEW) - 'password_hash';
    END IF;

    INSERT INTO audit_logs (table_name, operation, record_id, db_user, app_user, old_data, new_data)
    VALUES (TG_TABLE_NAME, TG_OP,
            (COALESCE(v_new, v_old) ->> v_pk)::INT,
            session_user, v_app_user, v_old, v_new);

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;
    RETURN NEW;
END;
$$;

-- ----------------------------------------------------------------------------------------
-- Privileges
-- KNOWN ISSUE: cashnstore_staff_grp gets direct INSERT/UPDATE on every table.
-- ----------------------------------------------------------------------------------------
GRANT USAGE ON SCHEMA cashnstore TO cashnstore_app, cashnstore_owner_grp, cashnstore_staff_grp;
REVOKE ALL ON SCHEMA cashnstore FROM PUBLIC;
GRANT SELECT, INSERT, UPDATE ON
    cashnstore.user_account, cashnstore.product, cashnstore.sale, cashnstore.sale_item,
    cashnstore.gcash_txn, cashnstore.cash_in_txn, cashnstore.cash_out_txn, cashnstore.inventory_alert
TO cashnstore_app;
GRANT SELECT, INSERT, UPDATE ON ALL TABLES IN SCHEMA cashnstore TO cashnstore_staff_grp;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA cashnstore TO cashnstore_owner_grp;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA cashnstore TO cashnstore_app, cashnstore_owner_grp, cashnstore_staff_grp;
REVOKE ALL ON cashnstore.audit_logs FROM PUBLIC, cashnstore_app, cashnstore_staff_grp;
REVOKE INSERT, UPDATE, DELETE ON cashnstore.audit_logs FROM cashnstore_owner_grp;
REVOKE EXECUTE ON FUNCTION cashnstore.generate_otp(INT), cashnstore.verify_otp(INT, VARCHAR) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION cashnstore.generate_otp(INT), cashnstore.verify_otp(INT, VARCHAR) TO cashnstore_app;

-- ----------------------------------------------------------------------------------------
-- Row-level security: product updates only between 06:00 and 22:00
-- ----------------------------------------------------------------------------------------
ALTER TABLE cashnstore.product ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS product_select_all ON cashnstore.product;
CREATE POLICY product_select_all ON cashnstore.product
  FOR SELECT USING (true);

DROP POLICY IF EXISTS product_insert_all ON cashnstore.product;
CREATE POLICY product_insert_all ON cashnstore.product
  FOR INSERT WITH CHECK (true);

DROP POLICY IF EXISTS product_delete_owner ON cashnstore.product;
CREATE POLICY product_delete_owner ON cashnstore.product
  FOR DELETE TO cashnstore_owner_grp USING (true);

DROP POLICY IF EXISTS product_update_business_hours ON cashnstore.product;
CREATE POLICY product_update_business_hours ON cashnstore.product
  FOR UPDATE
  USING (true)
  WITH CHECK (
    COALESCE(NULLIF(current_setting('app.demo_time', true), ''), to_char(localtime, 'HH24:MI'))::time
    BETWEEN TIME '06:00' AND TIME '22:00'
  );

-- ---------------------------------------------------------------------------
-- Owners, shown in pgAdmin as each function's Comment. These are supporting functions:
-- none of them is one of the members' submitted Stored Routines.
-- ---------------------------------------------------------------------------
COMMENT ON FUNCTION cashnstore.register_user IS 'Aredidon | supporting function (security) | not a submitted routine';
COMMENT ON FUNCTION cashnstore.authenticate_user IS 'Aredidon | supporting function (security) | not a submitted routine';
COMMENT ON FUNCTION cashnstore.generate_otp IS 'Aredidon | supporting function (security) | not a submitted routine';
COMMENT ON FUNCTION cashnstore.verify_otp IS 'Aredidon | supporting function (security) | not a submitted routine';
COMMENT ON FUNCTION cashnstore.audit_changes IS 'Aredidon | supporting function (security) | not a submitted routine';

RESET search_path;
