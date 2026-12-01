-- ========================================================================================
-- STORED ROUTINES | PART: Tyrone Tabornal | 5 operations
-- SQL as written in the member's Stored Routines document.
-- CHANGED from the document so that it runs on the class database: schema "public" became "cashnstore".
-- Left out: the test_owner / test_staff accounts (test data).
-- ========================================================================================
SET search_path = cashnstore, public;

-- ----------------------------------------------------------------------------------------
-- PART: Tyrone Tabornal | Setup (shared helper used by the Owner-only GCash routine)
-- ----------------------------------------------------------------------------------------
-- 2) Protect the base tables: nobody can touch them directly
REVOKE ALL ON user_account, product, sale, sale_item,
              gcash_txn, cash_in_txn, cash_out_txn, inventory_alert FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA cashnstore FROM PUBLIC;

-- 3) Shared helper used by the Owner-only routines
CREATE OR REPLACE FUNCTION fn_is_active_owner(p_user_id INT)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = cashnstore, public, pg_temp
AS $$
    -- PART: Tabornal | GCASH_TXN | HELPER
    SELECT EXISTS (SELECT 1 FROM user_account
                   WHERE user_id = p_user_id AND role = 'Owner' AND is_active);
$$;
COMMENT ON FUNCTION cashnstore.fn_is_active_owner IS 'Tyrone Tabornal | GCASH_TXN | helper: is this an active Owner?';
REVOKE ALL ON FUNCTION fn_is_active_owner(INT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION fn_is_active_owner(INT) TO cashnstore_app;

-- ----------------------------------------------------------------------------------------
-- PART: Tyrone Tabornal
-- GCASH_TXN | Operation 1: Record Cash-In Transaction: CREATE
-- Routine: cashnstore.sp_record_cash_in (procedure)
-- ----------------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_record_cash_in(
    IN    p_user_id       INT,
    IN    p_customer_name VARCHAR,
    IN    p_amount        NUMERIC,
    IN    p_sender_number VARCHAR,
    IN    p_service_fee   NUMERIC DEFAULT 0,
    INOUT p_txn_id        INT     DEFAULT NULL
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public, pg_temp
AS $$
    -- PART: Tabornal | GCASH_TXN | CREATE
BEGIN
    IF NOT EXISTS (SELECT 1 FROM user_account WHERE user_id = p_user_id AND is_active) THEN
        RAISE EXCEPTION 'Staff % does not exist or is not active.', p_user_id
            USING ERRCODE = 'foreign_key_violation';
    END IF;
    IF p_customer_name IS NULL OR trim(p_customer_name) = '' THEN
        RAISE EXCEPTION 'Customer name is required.' USING ERRCODE = 'not_null_violation';
    END IF;
    IF p_amount IS NULL OR p_amount <= 0 THEN
        RAISE EXCEPTION 'Amount must be greater than 0.' USING ERRCODE = 'check_violation';
    END IF;
    IF p_service_fee IS NULL OR p_service_fee < 0 THEN
        RAISE EXCEPTION 'Service fee must be 0 or higher.' USING ERRCODE = 'check_violation';
    END IF;
    IF p_sender_number IS NULL OR p_sender_number !~ '^09[0-9]{9}$' THEN
        RAISE EXCEPTION 'Sender number must be 11 digits and start with 09.'
            USING ERRCODE = 'check_violation';
    END IF;

    INSERT INTO gcash_txn (txn_type, customer_name, amount, service_fee, user_id)
    VALUES ('CASH_IN', trim(p_customer_name), p_amount, p_service_fee, p_user_id)
    RETURNING txn_id INTO p_txn_id;

    INSERT INTO cash_in_txn (txn_id, sender_number)
    VALUES (p_txn_id, p_sender_number);
END;
$$;
REVOKE ALL ON PROCEDURE sp_record_cash_in(INT, VARCHAR, NUMERIC, VARCHAR, NUMERIC, INT)
    FROM PUBLIC;
GRANT EXECUTE ON PROCEDURE sp_record_cash_in(INT, VARCHAR, NUMERIC, VARCHAR, NUMERIC, INT)
    TO cashnstore_app;
COMMENT ON PROCEDURE cashnstore.sp_record_cash_in IS 'Tyrone Tabornal | GCASH_TXN | Operation 1: Record Cash-In Transaction (CREATE)';

-- ----------------------------------------------------------------------------------------
-- PART: Tyrone Tabornal
-- GCASH_TXN | Operation 2: Record Cash-Out Transaction: CREATE
-- Routine: cashnstore.sp_record_cash_out (procedure)
-- ----------------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_record_cash_out(
    IN    p_user_id         INT,
    IN    p_customer_name   VARCHAR,
    IN    p_amount          NUMERIC,
    IN    p_receiver_number VARCHAR,
    IN    p_service_fee     NUMERIC DEFAULT 0,
    INOUT p_txn_id          INT     DEFAULT NULL
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public, pg_temp
AS $$
    -- PART: Tabornal | GCASH_TXN | CREATE
BEGIN
    IF NOT EXISTS (SELECT 1 FROM user_account WHERE user_id = p_user_id AND is_active) THEN
        RAISE EXCEPTION 'Staff % does not exist or is not active.', p_user_id
            USING ERRCODE = 'foreign_key_violation';
    END IF;
    IF p_customer_name IS NULL OR trim(p_customer_name) = '' THEN
        RAISE EXCEPTION 'Customer name is required.' USING ERRCODE = 'not_null_violation';
    END IF;
    IF p_amount IS NULL OR p_amount <= 0 THEN
        RAISE EXCEPTION 'Amount must be greater than 0.' USING ERRCODE = 'check_violation';
    END IF;
    IF p_service_fee IS NULL OR p_service_fee < 0 THEN
        RAISE EXCEPTION 'Service fee must be 0 or higher.' USING ERRCODE = 'check_violation';
    END IF;
    IF p_receiver_number IS NULL OR p_receiver_number !~ '^09[0-9]{9}$' THEN
        RAISE EXCEPTION 'Receiver number must be 11 digits and start with 09.'
            USING ERRCODE = 'check_violation';
    END IF;

    INSERT INTO gcash_txn (txn_type, customer_name, amount, service_fee, user_id)
    VALUES ('CASH_OUT', trim(p_customer_name), p_amount, p_service_fee, p_user_id)
    RETURNING txn_id INTO p_txn_id;

    INSERT INTO cash_out_txn (txn_id, receiver_number)
    VALUES (p_txn_id, p_receiver_number);
END;
$$;
REVOKE ALL ON PROCEDURE sp_record_cash_out(INT, VARCHAR, NUMERIC, VARCHAR, NUMERIC, INT)
    FROM PUBLIC;
GRANT EXECUTE ON PROCEDURE sp_record_cash_out(INT, VARCHAR, NUMERIC, VARCHAR, NUMERIC, INT)
    TO cashnstore_app;
COMMENT ON PROCEDURE cashnstore.sp_record_cash_out IS 'Tyrone Tabornal | GCASH_TXN | Operation 2: Record Cash-Out Transaction (CREATE)';

-- ----------------------------------------------------------------------------------------
-- PART: Tyrone Tabornal
-- GCASH_TXN | Operation 3: View Gcash Transaction History: READ
-- Routine: cashnstore.fn_get_gcash_history (function)
-- NOTE: the CRUD Mapping also promises totals per type; not in this routine.
-- ----------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_get_gcash_history(
    p_start_date DATE    DEFAULT NULL,
    p_end_date   DATE    DEFAULT NULL,
    p_txn_type   VARCHAR DEFAULT NULL,
    p_user_id    INT     DEFAULT NULL
)
RETURNS TABLE (
    txn_id             INT,
    txn_date           TIMESTAMP,
    txn_type           VARCHAR,
    customer_name      VARCHAR,
    counterpart_number VARCHAR,
    amount             NUMERIC,
    service_fee        NUMERIC,
    staff_name         VARCHAR
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = cashnstore, public, pg_temp
AS $$
    -- PART: Tabornal | GCASH_TXN | READ
BEGIN
    IF p_txn_type IS NOT NULL AND p_txn_type NOT IN ('CASH_IN', 'CASH_OUT') THEN
        RAISE EXCEPTION 'Invalid txn_type "%". Use CASH_IN or CASH_OUT.', p_txn_type
            USING ERRCODE = 'check_violation';
    END IF;
    IF p_start_date IS NOT NULL AND p_end_date IS NOT NULL AND p_start_date > p_end_date THEN
        RAISE EXCEPTION 'Invalid date range: the start date must not be after the end date.'
            USING ERRCODE = 'invalid_parameter_value';
    END IF;

    RETURN QUERY
    SELECT g.txn_id, g.txn_date, g.txn_type, g.customer_name,
           COALESCE(ci.sender_number, co.receiver_number)::VARCHAR,
           g.amount, g.service_fee, u.full_name
    FROM   gcash_txn g
    JOIN   user_account u    ON u.user_id  = g.user_id
    LEFT   JOIN cash_in_txn  ci ON ci.txn_id = g.txn_id
    LEFT   JOIN cash_out_txn co ON co.txn_id = g.txn_id
    WHERE  (p_start_date IS NULL OR g.txn_date >= p_start_date)
      AND  (p_end_date   IS NULL OR g.txn_date <  (p_end_date + 1))
      AND  (p_txn_type   IS NULL OR g.txn_type = p_txn_type)
      AND  (p_user_id    IS NULL OR g.user_id  = p_user_id)
    ORDER  BY g.txn_date DESC, g.txn_id DESC;
END;
$$;
REVOKE ALL ON FUNCTION fn_get_gcash_history(DATE, DATE, VARCHAR, INT)
    FROM PUBLIC;
GRANT EXECUTE ON FUNCTION fn_get_gcash_history(DATE, DATE, VARCHAR, INT)
    TO cashnstore_app;
COMMENT ON FUNCTION cashnstore.fn_get_gcash_history IS 'Tyrone Tabornal | GCASH_TXN | Operation 3: View Gcash Transaction History (READ)';

-- ----------------------------------------------------------------------------------------
-- PART: Tyrone Tabornal
-- GCASH_TXN | Operation 4: Update Gcash Transaction Details: UPDATE
-- Routine: cashnstore.sp_update_gcash_txn (procedure)
-- ----------------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_update_gcash_txn(
    IN p_txn_id        INT,
    IN p_customer_name VARCHAR DEFAULT NULL,
    IN p_amount        NUMERIC DEFAULT NULL,
    IN p_service_fee   NUMERIC DEFAULT NULL,
    IN p_number        VARCHAR DEFAULT NULL
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public, pg_temp
AS $$
    -- PART: Tabornal | GCASH_TXN | UPDATE
DECLARE
    v_type VARCHAR;
BEGIN
    SELECT g.txn_type INTO v_type
    FROM   gcash_txn g
    WHERE  g.txn_id = p_txn_id
    FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Gcash transaction % was not found.', p_txn_id
            USING ERRCODE = 'no_data_found';
    END IF;

    IF p_customer_name IS NOT NULL AND trim(p_customer_name) = '' THEN
        RAISE EXCEPTION 'Customer name cannot be blank.' USING ERRCODE = 'check_violation';
    END IF;
    IF p_amount IS NOT NULL AND p_amount <= 0 THEN
        RAISE EXCEPTION 'Amount must be greater than 0.' USING ERRCODE = 'check_violation';
    END IF;
    IF p_service_fee IS NOT NULL AND p_service_fee < 0 THEN
        RAISE EXCEPTION 'Service fee must be 0 or higher.' USING ERRCODE = 'check_violation';
    END IF;
    IF p_number IS NOT NULL AND p_number !~ '^09[0-9]{9}$' THEN
        RAISE EXCEPTION 'Number must be 11 digits and start with 09.'
            USING ERRCODE = 'check_violation';
    END IF;

    UPDATE gcash_txn
    SET    customer_name = COALESCE(trim(p_customer_name), customer_name),
           amount        = COALESCE(p_amount, amount),
           service_fee   = COALESCE(p_service_fee, service_fee)
    WHERE  txn_id = p_txn_id;

    IF p_number IS NOT NULL THEN
        IF v_type = 'CASH_IN' THEN
            UPDATE cash_in_txn  SET sender_number   = p_number WHERE txn_id = p_txn_id;
        ELSE
            UPDATE cash_out_txn SET receiver_number = p_number WHERE txn_id = p_txn_id;
        END IF;
    END IF;
END;
$$;
REVOKE ALL ON PROCEDURE sp_update_gcash_txn(INT, VARCHAR, NUMERIC, NUMERIC, VARCHAR)
    FROM PUBLIC;
GRANT EXECUTE ON PROCEDURE sp_update_gcash_txn(INT, VARCHAR, NUMERIC, NUMERIC, VARCHAR)
    TO cashnstore_app;
COMMENT ON PROCEDURE cashnstore.sp_update_gcash_txn IS 'Tyrone Tabornal | GCASH_TXN | Operation 4: Update Gcash Transaction Details (UPDATE)';

-- ----------------------------------------------------------------------------------------
-- PART: Tyrone Tabornal
-- GCASH_TXN | Operation 5: Delete Gcash Transaction: DELETE
-- Routine: cashnstore.sp_delete_gcash_txn (procedure)
-- ----------------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_delete_gcash_txn(
    IN p_actor_id INT,
    IN p_txn_id   INT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public, pg_temp
AS $$
    -- PART: Tabornal | GCASH_TXN | DELETE
DECLARE
    v_type VARCHAR;
BEGIN
    IF NOT fn_is_active_owner(p_actor_id) THEN
        RAISE EXCEPTION 'Access denied: only an active Owner can delete Gcash transactions.'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    SELECT g.txn_type INTO v_type
    FROM   gcash_txn g
    WHERE  g.txn_id = p_txn_id
    FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Gcash transaction % was not found.', p_txn_id
            USING ERRCODE = 'no_data_found';
    END IF;

    IF v_type = 'CASH_IN' THEN
        DELETE FROM cash_in_txn  WHERE txn_id = p_txn_id;   -- subtype row first
    ELSE
        DELETE FROM cash_out_txn WHERE txn_id = p_txn_id;
    END IF;
    DELETE FROM gcash_txn WHERE txn_id = p_txn_id;           -- then the parent row
END;
$$;
REVOKE ALL ON PROCEDURE sp_delete_gcash_txn(INT, INT)
    FROM PUBLIC;
GRANT EXECUTE ON PROCEDURE sp_delete_gcash_txn(INT, INT)
    TO cashnstore_app;
COMMENT ON PROCEDURE cashnstore.sp_delete_gcash_txn IS 'Tyrone Tabornal | GCASH_TXN | Operation 5: Delete Gcash Transaction (DELETE)';

RESET search_path;
