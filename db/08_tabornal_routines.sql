-- CLASS PART: Tyrone Tabornal (GCASH_TXN). APP versions (schema public) of the routines in
-- db/class/30_tabornal.sql: same names, mapped to the app's single gcash_transactions table
-- (type 'cash_in' / 'cash_out' instead of two subtype tables). The web app calls these.
-- Differences from the submitted versions are listed in docs/STORED_ROUTINES.md. Safe to re-run.

-- Helper used by the Owner-only routines of every part.
CREATE OR REPLACE FUNCTION fn_is_active_owner(p_user_id integer)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, pg_temp
AS $$
    -- PART: Tabornal | GCASH_TXN | HELPER (app version)
    SELECT EXISTS (SELECT 1 FROM users u JOIN roles r ON r.id = u.role_id
                    WHERE u.id = p_user_id AND r.code = 'owner' AND u.is_active);
$$;

CREATE OR REPLACE PROCEDURE sp_record_cash_in(
  IN    p_user_id       integer,
  IN    p_customer_name text,
  IN    p_amount        numeric,
  IN    p_sender_number text,
  IN    p_service_fee   numeric DEFAULT 0,
  INOUT p_txn_id        bigint  DEFAULT NULL,
  IN    p_reference     text    DEFAULT NULL,
  IN    p_station       text    DEFAULT 'Register 1'
)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
    -- PART: Tabornal | GCASH_TXN | CREATE (app version)
BEGIN
  IF NOT EXISTS (SELECT 1 FROM users WHERE id = p_user_id AND is_active) THEN
    RAISE EXCEPTION 'Staff % does not exist or is not active.', p_user_id;
  END IF;
  IF p_customer_name IS NULL OR trim(p_customer_name) = '' THEN
    RAISE EXCEPTION 'Customer name is required.';
  END IF;
  IF p_amount IS NULL OR p_amount <= 0 THEN
    RAISE EXCEPTION 'Amount must be greater than 0.';
  END IF;
  IF p_service_fee IS NULL OR p_service_fee < 0 THEN
    RAISE EXCEPTION 'Service fee must be 0 or higher.';
  END IF;
  IF p_sender_number IS NOT NULL AND p_sender_number !~ '^(\+?63|0)?9[0-9]{9}$' THEN
    RAISE EXCEPTION 'Enter a valid mobile number.';
  END IF;

  INSERT INTO gcash_transactions (type, customer_name, gcash_number, amount, fee, reference, user_id, station)
  VALUES ('cash_in', trim(p_customer_name), p_sender_number, p_amount, p_service_fee, p_reference, p_user_id, p_station)
  RETURNING id INTO p_txn_id;
END;
$$;

CREATE OR REPLACE PROCEDURE sp_record_cash_out(
  IN    p_user_id         integer,
  IN    p_customer_name   text,
  IN    p_amount          numeric,
  IN    p_receiver_number text,
  IN    p_service_fee     numeric DEFAULT 0,
  INOUT p_txn_id          bigint  DEFAULT NULL,
  IN    p_fee_mode        text    DEFAULT 'deduct',
  IN    p_reference       text    DEFAULT NULL,
  IN    p_station         text    DEFAULT 'Register 1'
)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
    -- PART: Tabornal | GCASH_TXN | CREATE (app version)
BEGIN
  IF NOT EXISTS (SELECT 1 FROM users WHERE id = p_user_id AND is_active) THEN
    RAISE EXCEPTION 'Staff % does not exist or is not active.', p_user_id;
  END IF;
  IF p_customer_name IS NULL OR trim(p_customer_name) = '' THEN
    RAISE EXCEPTION 'Customer name is required.';
  END IF;
  IF p_amount IS NULL OR p_amount <= 0 THEN
    RAISE EXCEPTION 'Amount must be greater than 0.';
  END IF;
  IF p_service_fee IS NULL OR p_service_fee < 0 THEN
    RAISE EXCEPTION 'Service fee must be 0 or higher.';
  END IF;
  IF p_receiver_number IS NOT NULL AND p_receiver_number !~ '^(\+?63|0)?9[0-9]{9}$' THEN
    RAISE EXCEPTION 'Enter a valid mobile number.';
  END IF;

  INSERT INTO gcash_transactions (type, customer_name, gcash_number, amount, fee, fee_mode, reference, user_id, station)
  VALUES ('cash_out', trim(p_customer_name), p_receiver_number, p_amount, p_service_fee, p_fee_mode, p_reference, p_user_id, p_station)
  RETURNING id INTO p_txn_id;
END;
$$;

CREATE OR REPLACE FUNCTION fn_get_gcash_history(
  p_start_date date    DEFAULT NULL,
  p_end_date   date    DEFAULT NULL,
  p_txn_type   text    DEFAULT NULL,
  p_user_id    integer DEFAULT NULL
)
RETURNS TABLE (txn_id bigint, txn_date timestamptz, txn_type text, customer_name text,
               counterpart_number text, amount numeric, service_fee numeric, staff_name text)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, pg_temp
AS $$
    -- PART: Tabornal | GCASH_TXN | READ (app version)
BEGIN
  IF p_txn_type IS NOT NULL AND p_txn_type NOT IN ('CASH_IN', 'CASH_OUT') THEN
    RAISE EXCEPTION 'Invalid txn_type "%". Use CASH_IN or CASH_OUT.', p_txn_type;
  END IF;
  IF p_start_date > p_end_date THEN
    RAISE EXCEPTION 'Invalid date range: the start date must not be after the end date.';
  END IF;

  RETURN QUERY
  SELECT g.id, g.created_at, upper(g.type), g.customer_name, g.gcash_number, g.amount, g.fee, u.full_name
    FROM gcash_transactions g
    JOIN users u ON u.id = g.user_id
   WHERE (p_start_date IS NULL OR g.created_at >= (p_start_date::timestamp AT TIME ZONE store_tz()))
     AND (p_end_date   IS NULL OR g.created_at <  ((p_end_date + 1)::timestamp AT TIME ZONE store_tz()))
     AND (p_txn_type   IS NULL OR upper(g.type) = p_txn_type)
     AND (p_user_id    IS NULL OR g.user_id = p_user_id)
   ORDER BY g.created_at DESC, g.id DESC;
END;
$$;

-- NULL keeps the current value; an empty number clears it. Owner only.
CREATE OR REPLACE PROCEDURE sp_update_gcash_txn(
  IN p_txn_id        bigint,
  IN p_customer_name text    DEFAULT NULL,
  IN p_amount        numeric DEFAULT NULL,
  IN p_service_fee   numeric DEFAULT NULL,
  IN p_number        text    DEFAULT NULL,
  IN p_actor_id      integer DEFAULT NULL
)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
    -- PART: Tabornal | GCASH_TXN | UPDATE (app version)
BEGIN
  IF NOT fn_is_active_owner(p_actor_id) THEN
    RAISE EXCEPTION 'Access denied: only an active Owner can change GCash transactions.' USING ERRCODE = '42501';
  END IF;
  PERFORM 1 FROM gcash_transactions WHERE id = p_txn_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'GCash transaction % was not found.', p_txn_id USING ERRCODE = 'P0002';
  END IF;
  IF p_customer_name IS NOT NULL AND trim(p_customer_name) = '' THEN
    RAISE EXCEPTION 'Customer name cannot be blank.';
  END IF;
  IF p_amount <= 0 THEN RAISE EXCEPTION 'Amount must be greater than 0.'; END IF;
  IF p_service_fee < 0 THEN RAISE EXCEPTION 'Service fee must be 0 or higher.'; END IF;
  IF NULLIF(p_number, '') IS NOT NULL AND p_number !~ '^(\+?63|0)?9[0-9]{9}$' THEN
    RAISE EXCEPTION 'Enter a valid mobile number.';
  END IF;

  UPDATE gcash_transactions
     SET customer_name = COALESCE(trim(p_customer_name), customer_name),
         amount        = COALESCE(p_amount, amount),
         fee           = COALESCE(p_service_fee, fee),
         gcash_number  = CASE WHEN p_number IS NULL THEN gcash_number ELSE NULLIF(p_number, '') END
   WHERE id = p_txn_id;
END;
$$;

CREATE OR REPLACE PROCEDURE sp_delete_gcash_txn(
  IN p_actor_id integer,
  IN p_txn_id   bigint
)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
    -- PART: Tabornal | GCASH_TXN | DELETE (app version)
BEGIN
  IF NOT fn_is_active_owner(p_actor_id) THEN
    RAISE EXCEPTION 'Access denied: only an active Owner can delete GCash transactions.' USING ERRCODE = '42501';
  END IF;
  DELETE FROM gcash_transactions WHERE id = p_txn_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'GCash transaction % was not found.', p_txn_id USING ERRCODE = 'P0002';
  END IF;
END;
$$;

-- ---------------------------------------------------------------------------
-- Owners (pgAdmin Comment) and privileges
-- ---------------------------------------------------------------------------
COMMENT ON FUNCTION  fn_is_active_owner IS 'Tyrone Tabornal | GCASH_TXN | helper: is this an active Owner? | app version';
COMMENT ON PROCEDURE sp_record_cash_in IS 'Tyrone Tabornal | GCASH_TXN | Operation 1: Record Cash-In Transaction (CREATE) | app version';
COMMENT ON PROCEDURE sp_record_cash_out IS 'Tyrone Tabornal | GCASH_TXN | Operation 2: Record Cash-Out Transaction (CREATE) | app version';
COMMENT ON FUNCTION  fn_get_gcash_history IS 'Tyrone Tabornal | GCASH_TXN | Operation 3: View Gcash Transaction History (READ) | app version';
COMMENT ON PROCEDURE sp_update_gcash_txn IS 'Tyrone Tabornal | GCASH_TXN | Operation 4: Update Gcash Transaction Details (UPDATE) | app version';
COMMENT ON PROCEDURE sp_delete_gcash_txn IS 'Tyrone Tabornal | GCASH_TXN | Operation 5: Delete Gcash Transaction (DELETE) | app version';

REVOKE EXECUTE ON ROUTINE fn_is_active_owner, sp_record_cash_in, sp_record_cash_out, fn_get_gcash_history,
  sp_update_gcash_txn, sp_delete_gcash_txn FROM PUBLIC;
