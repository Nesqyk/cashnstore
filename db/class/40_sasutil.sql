-- ========================================================================================
-- STORED ROUTINES | PART: Mary Angel Kate Sasutil | 4 operations
-- SQL as written in the member's Stored Routines document.
-- ========================================================================================
SET search_path = cashnstore, public;

-- ----------------------------------------------------------------------------------------
-- PART: Mary Angel Kate Sasutil
-- INVENTORY_ALERT | Operation 1: Raise Low-Stock Alert: CREATE
-- Routine: cashnstore.sp_raise_inventory_alert (procedure)
-- ----------------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE cashnstore.sp_raise_inventory_alert(
    IN    p_product_id INT,
    INOUT p_alert_id   INT DEFAULT NULL
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public
AS $$
    -- PART: Sasutil | INVENTORY_ALERT | CREATE
DECLARE
    v_name      VARCHAR(100);
    v_stock     INT;
    v_threshold INT;
BEGIN
    SELECT p.product_name, p.stock_quantity, p.min_threshold
    INTO v_name, v_stock, v_threshold
    FROM product p
    WHERE p.product_id = p_product_id;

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
COMMENT ON PROCEDURE cashnstore.sp_raise_inventory_alert IS 'Mary Angel Kate Sasutil | INVENTORY_ALERT | Operation 1: Raise Low-Stock Alert (CREATE)';

-- ----------------------------------------------------------------------------------------
-- PART: Mary Angel Kate Sasutil
-- INVENTORY_ALERT | Operation 2: View Inventory Alerts: READ
-- Routine: cashnstore.fn_view_inventory_alerts (function)
-- ----------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION cashnstore.fn_view_inventory_alerts(
    p_status VARCHAR DEFAULT NULL
)
RETURNS TABLE (
    alert_id       INT,
    product_id     INT,
    product_name   VARCHAR(100),
    stock_quantity INT,
    min_threshold  INT,
    alert_date     TIMESTAMP,
    status         VARCHAR(20)
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public
AS $$
    -- PART: Sasutil | INVENTORY_ALERT | READ
BEGIN
    IF p_status IS NOT NULL AND upper(p_status) NOT IN ('OPEN', 'RESOLVED') THEN
        RAISE EXCEPTION 'Invalid status filter: % (allowed: OPEN, RESOLVED)', p_status;
    END IF;

    RETURN QUERY
    SELECT ia.alert_id, ia.product_id, p.product_name, p.stock_quantity,
           p.min_threshold, ia.alert_date, ia.status
    FROM inventory_alert ia
    JOIN product p ON p.product_id = ia.product_id
    WHERE p_status IS NULL OR ia.status = upper(p_status)
    ORDER BY (ia.status = 'OPEN') DESC, ia.alert_date DESC, ia.alert_id DESC;
END;
$$;
COMMENT ON FUNCTION cashnstore.fn_view_inventory_alerts IS 'Mary Angel Kate Sasutil | INVENTORY_ALERT | Operation 2: View Inventory Alerts (READ)';

-- ----------------------------------------------------------------------------------------
-- PART: Mary Angel Kate Sasutil
-- INVENTORY_ALERT | Operation 3: Resolve Alert: UPDATE
-- Routine: cashnstore.sp_resolve_inventory_alert (procedure)
-- KNOWN ISSUE: p_force has no Owner check; only the alert row is locked.
-- ----------------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE cashnstore.sp_resolve_inventory_alert(
    IN p_alert_id INT,
    IN p_force    BOOLEAN DEFAULT FALSE
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public
AS $$
    -- PART: Sasutil | INVENTORY_ALERT | UPDATE
DECLARE
    v_status    VARCHAR(20);
    v_stock     INT;
    v_threshold INT;
BEGIN
    SELECT ia.status, p.stock_quantity, p.min_threshold
    INTO v_status, v_stock, v_threshold
    FROM inventory_alert ia
    JOIN product p ON p.product_id = ia.product_id
    WHERE ia.alert_id = p_alert_id
    FOR UPDATE OF ia;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Alert % not found', p_alert_id USING ERRCODE = 'P0002';
    END IF;
    IF v_status = 'RESOLVED' THEN
        RAISE EXCEPTION 'Alert % is already resolved', p_alert_id;
    END IF;
    IF v_stock <= v_threshold AND NOT COALESCE(p_force, FALSE) THEN
        RAISE EXCEPTION 'Product is still low on stock (% <= %). Restock first or use p_force = TRUE.', v_stock,
v_threshold;
    END IF;

    UPDATE inventory_alert SET status = 'RESOLVED' WHERE alert_id = p_alert_id;

    RAISE NOTICE 'Alert % resolved', p_alert_id;
END;
$$;
COMMENT ON PROCEDURE cashnstore.sp_resolve_inventory_alert IS 'Mary Angel Kate Sasutil | INVENTORY_ALERT | Operation 3: Resolve Alert (UPDATE)';

-- ----------------------------------------------------------------------------------------
-- PART: Mary Angel Kate Sasutil
-- INVENTORY_ALERT | Operation 4: Delete Resolved Alert: DELETE
-- Routine: cashnstore.sp_delete_inventory_alert (procedure)
-- ----------------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE cashnstore.sp_delete_inventory_alert(
    IN p_actor_id INT,
    IN p_alert_id INT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public
AS $$
    -- PART: Sasutil | INVENTORY_ALERT | DELETE
DECLARE
    v_status VARCHAR(20);
BEGIN
    IF NOT EXISTS (SELECT 1 FROM user_account ua
                   WHERE ua.user_id = p_actor_id AND ua.role = 'Owner' AND ua.is_active) THEN
        RAISE EXCEPTION 'Access denied: only an active Owner can %', 'delete inventory alerts'
            USING ERRCODE = '42501';
    END IF;

    SELECT ia.status INTO v_status FROM inventory_alert ia WHERE ia.alert_id = p_alert_id;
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
COMMENT ON PROCEDURE cashnstore.sp_delete_inventory_alert IS 'Mary Angel Kate Sasutil | INVENTORY_ALERT | Operation 4: Delete Resolved Alert (DELETE)';

RESET search_path;
