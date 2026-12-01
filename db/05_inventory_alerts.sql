-- CLASS PART: Mary Angel Kate Sasutil. This is the APP version (schema public) of that part;
-- the version as written for the class is db/class/40_sasutil.sql (schema cashnstore).
-- INVENTORY_ALERT: table, stored routines and privileges (class activity "Stored Routines").
-- Routine names, parameters, rules and messages follow the activity; they are mapped to this app's
-- tables (products.name / stock_qty / reorder_level, users + roles).
-- The app reads and writes inventory_alert ONLY through these routines.
-- Safe to re-run, so an existing database can be upgraded by running just this file.

CREATE TABLE IF NOT EXISTS inventory_alert (
  alert_id    serial PRIMARY KEY,
  product_id  integer NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  alert_date  timestamptz NOT NULL DEFAULT now(),
  status      varchar(20) NOT NULL DEFAULT 'OPEN' CHECK (status IN ('OPEN','RESOLVED'))
);
-- one OPEN alert per product, even if two people raise it at the same moment
CREATE UNIQUE INDEX IF NOT EXISTS inventory_alert_one_open ON inventory_alert (product_id) WHERE status = 'OPEN';

-- ---------------------------------------------------------------------------
-- Operation 1: Raise Low-Stock Alert (CREATE)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_raise_inventory_alert(
  IN    p_product_id integer,
  INOUT p_alert_id   integer DEFAULT NULL
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    -- PART: Sasutil | INVENTORY_ALERT | CREATE (app version)
DECLARE
  v_name      text;
  v_stock     integer;
  v_threshold integer;
BEGIN
  SELECT p.name, p.stock_qty, p.reorder_level
    INTO v_name, v_stock, v_threshold
    FROM products p
   WHERE p.id = p_product_id
     FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Product % not found', p_product_id USING ERRCODE = 'P0002';
  END IF;
  IF v_stock > v_threshold THEN
    RAISE EXCEPTION 'Product "%" has % in stock, which is above its minimum of %; no alert needed',
      v_name, v_stock, v_threshold;
  END IF;
  IF EXISTS (SELECT 1 FROM inventory_alert ia
              WHERE ia.product_id = p_product_id AND ia.status = 'OPEN') THEN
    RAISE EXCEPTION 'Product "%" already has an OPEN alert', v_name;
  END IF;

  INSERT INTO inventory_alert (product_id)
  VALUES (p_product_id)
  RETURNING alert_id INTO p_alert_id;

  RAISE NOTICE 'Alert % opened for "%" (stock %, minimum %)', p_alert_id, v_name, v_stock, v_threshold;
END;
$$;

-- ---------------------------------------------------------------------------
-- Operation 2: View Inventory Alerts (READ)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_view_inventory_alerts(
  p_status varchar DEFAULT NULL
)
RETURNS TABLE (
  alert_id       integer,
  product_id     integer,
  product_name   text,
  stock_quantity integer,
  min_threshold  integer,
  alert_date     timestamptz,
  status         varchar(20)
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    -- PART: Sasutil | INVENTORY_ALERT | READ (app version)
BEGIN
  IF p_status IS NOT NULL AND upper(p_status) NOT IN ('OPEN', 'RESOLVED') THEN
    RAISE EXCEPTION 'Invalid status filter: % (allowed: OPEN, RESOLVED)', p_status;
  END IF;

  RETURN QUERY
  SELECT ia.alert_id, ia.product_id, p.name, p.stock_qty, p.reorder_level, ia.alert_date, ia.status
    FROM inventory_alert ia
    JOIN products p ON p.id = ia.product_id
   WHERE p_status IS NULL OR ia.status = upper(p_status)
   ORDER BY (ia.status = 'OPEN') DESC, ia.alert_date DESC, ia.alert_id DESC;
END;
$$;

-- ---------------------------------------------------------------------------
-- Operation 3: Resolve Alert (UPDATE)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_resolve_inventory_alert(
  IN p_alert_id integer,
  IN p_force    boolean DEFAULT FALSE
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    -- PART: Sasutil | INVENTORY_ALERT | UPDATE (app version)
DECLARE
  v_status    varchar(20);
  v_stock     integer;
  v_threshold integer;
BEGIN
  -- locks the alert and its product, so the stock cannot change while we decide
  SELECT ia.status, p.stock_qty, p.reorder_level
    INTO v_status, v_stock, v_threshold
    FROM inventory_alert ia
    JOIN products p ON p.id = ia.product_id
   WHERE ia.alert_id = p_alert_id
     FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Alert % not found', p_alert_id USING ERRCODE = 'P0002';
  END IF;
  IF v_status = 'RESOLVED' THEN
    RAISE EXCEPTION 'Alert % is already resolved', p_alert_id;
  END IF;
  IF v_stock <= v_threshold AND NOT COALESCE(p_force, FALSE) THEN
    RAISE EXCEPTION 'Product is still low on stock (% <= %). Restock first or use p_force = TRUE.', v_stock, v_threshold;
  END IF;

  UPDATE inventory_alert SET status = 'RESOLVED' WHERE alert_id = p_alert_id;

  RAISE NOTICE 'Alert % resolved', p_alert_id;
END;
$$;

-- ---------------------------------------------------------------------------
-- Operation 4: Delete Resolved Alert (DELETE)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_delete_inventory_alert(
  IN p_actor_id integer,
  IN p_alert_id integer
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    -- PART: Sasutil | INVENTORY_ALERT | DELETE (app version)
DECLARE
  v_status varchar(20);
BEGIN
  IF NOT EXISTS (SELECT 1 FROM users u JOIN roles r ON r.id = u.role_id
                  WHERE u.id = p_actor_id AND r.code = 'owner' AND u.is_active) THEN
    RAISE EXCEPTION 'Access denied: only an active Owner can %', 'delete inventory alerts'
      USING ERRCODE = '42501';
  END IF;

  SELECT ia.status INTO v_status FROM inventory_alert ia WHERE ia.alert_id = p_alert_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Alert % not found', p_alert_id USING ERRCODE = 'P0002';
  END IF;
  IF v_status = 'OPEN' THEN
    RAISE EXCEPTION 'Alert % is still OPEN. Resolve it before deleting.', p_alert_id;
  END IF;

  DELETE FROM inventory_alert WHERE alert_id = p_alert_id;

  RAISE NOTICE 'Alert % deleted', p_alert_id;
END;
$$;

-- Owner shown in pgAdmin (each routine's Comment)
COMMENT ON PROCEDURE sp_raise_inventory_alert IS 'Mary Angel Kate Sasutil | INVENTORY_ALERT | Operation 1: Raise Low-Stock Alert (CREATE) | app version';
COMMENT ON FUNCTION fn_view_inventory_alerts IS 'Mary Angel Kate Sasutil | INVENTORY_ALERT | Operation 2: View Inventory Alerts (READ) | app version';
COMMENT ON PROCEDURE sp_resolve_inventory_alert IS 'Mary Angel Kate Sasutil | INVENTORY_ALERT | Operation 3: Resolve Alert (UPDATE) | app version';
COMMENT ON PROCEDURE sp_delete_inventory_alert IS 'Mary Angel Kate Sasutil | INVENTORY_ALERT | Operation 4: Delete Resolved Alert (DELETE) | app version';

-- ---------------------------------------------------------------------------
-- Security and Encapsulation
-- EXECUTE is taken away from PUBLIC. If the class database roles exist on this server they get
-- EXECUTE (delete: app and owner only) and lose direct access to the table. The user in
-- DATABASE_URL must own these routines (or be a superuser) so the app can still call them.
-- ---------------------------------------------------------------------------
REVOKE EXECUTE ON ROUTINE
  sp_raise_inventory_alert(integer, integer),
  fn_view_inventory_alerts(varchar),
  sp_resolve_inventory_alert(integer, boolean),
  sp_delete_inventory_alert(integer, integer)
FROM PUBLIC;
REVOKE ALL ON inventory_alert FROM PUBLIC;

DO $$
DECLARE
  v_role text;
BEGIN
  FOR v_role IN SELECT rolname FROM pg_roles
                 WHERE rolname IN ('cashnstore_app', 'cashnstore_owner_grp', 'cashnstore_staff_grp') LOOP
    EXECUTE format('GRANT EXECUTE ON ROUTINE sp_raise_inventory_alert(integer, integer), '
                   'fn_view_inventory_alerts(varchar), sp_resolve_inventory_alert(integer, boolean) TO %I', v_role);
    IF v_role <> 'cashnstore_staff_grp' THEN
      EXECUTE format('GRANT EXECUTE ON ROUTINE sp_delete_inventory_alert(integer, integer) TO %I', v_role);
    END IF;
    IF v_role = 'cashnstore_app' THEN
      EXECUTE format('REVOKE ALL ON inventory_alert FROM %I', v_role);
    END IF;
  END LOOP;
END $$;
