-- ========================================================================================
-- STORED ROUTINES | PART: Kirsten Iana Catat | 8 operations
-- SQL as written in the member's Stored Routines document.
-- ========================================================================================
SET search_path = cashnstore, public;

-- ----------------------------------------------------------------------------------------
-- PART: Kirsten Iana Catat
-- SALE | Operation 1: Open New Sale: CREATE
-- Routine: cashnstore.sp_create_sale (procedure)
-- ----------------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE cashnstore.sp_create_sale(
    IN    p_user_id INT,
    INOUT p_sale_id INT DEFAULT NULL
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public
AS $$
    -- PART: Catat | SALE | CREATE
BEGIN
    IF NOT EXISTS (SELECT 1 FROM user_account ua WHERE ua.user_id = p_user_id AND ua.is_active) THEN
        RAISE EXCEPTION 'User % does not exist or is not active', p_user_id;
    END IF;

    INSERT INTO sale (total_amount, user_id)
    VALUES (0, p_user_id)
    RETURNING sale_id INTO p_sale_id;

    RAISE NOTICE 'Sale % opened by user %', p_sale_id, p_user_id;
END;
$$;
COMMENT ON PROCEDURE cashnstore.sp_create_sale IS 'Kirsten Iana Catat | SALE | Operation 1: Open New Sale (CREATE)';

-- ----------------------------------------------------------------------------------------
-- PART: Kirsten Iana Catat
-- SALE | Operation 2: View Sales History: READ
-- Routine: cashnstore.fn_view_sales (function)
-- ----------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION cashnstore.fn_view_sales(
    p_date_from DATE DEFAULT NULL,
    p_date_to   DATE DEFAULT NULL,
    p_user_id   INT  DEFAULT NULL
)
RETURNS TABLE (
    sale_id      INT,
    sale_date    TIMESTAMP,
    cashier      VARCHAR(100),
    item_lines   BIGINT,
    total_amount NUMERIC(10,2)
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public
AS $$
    -- PART: Catat | SALE | READ
BEGIN
    IF p_date_from IS NOT NULL AND p_date_to IS NOT NULL AND p_date_from > p_date_to THEN
        RAISE EXCEPTION 'Date range is invalid: % is after %', p_date_from, p_date_to;
    END IF;

    RETURN QUERY
    SELECT s.sale_id, s.sale_date, ua.full_name, COUNT(si.item_id), s.total_amount
    FROM sale s
    JOIN user_account ua ON ua.user_id = s.user_id
    LEFT JOIN sale_item si ON si.sale_id = s.sale_id
    WHERE (p_date_from IS NULL OR s.sale_date >= p_date_from)
      AND (p_date_to   IS NULL OR s.sale_date <  p_date_to + 1)
      AND (p_user_id   IS NULL OR s.user_id = p_user_id)
    GROUP BY s.sale_id, s.sale_date, ua.full_name, s.total_amount
    ORDER BY s.sale_date DESC, s.sale_id DESC;
END;
$$;
COMMENT ON FUNCTION cashnstore.fn_view_sales IS 'Kirsten Iana Catat | SALE | Operation 2: View Sales History (READ)';

-- ----------------------------------------------------------------------------------------
-- PART: Kirsten Iana Catat
-- SALE | Operation 3: Recalculate Sale Total: UPDATE
-- Routine: cashnstore.sp_recalculate_sale_total (procedure)
-- ----------------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE cashnstore.sp_recalculate_sale_total(
    IN    p_sale_id INT,
    INOUT p_total   NUMERIC DEFAULT 0
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public
AS $$
    -- PART: Catat | SALE | UPDATE
BEGIN
    SELECT COALESCE(SUM(si.line_total), 0) INTO p_total
    FROM sale_item si
    WHERE si.sale_id = p_sale_id;

    UPDATE sale SET total_amount = p_total WHERE sale_id = p_sale_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Sale % not found', p_sale_id USING ERRCODE = 'P0002';
    END IF;
END;
$$;
COMMENT ON PROCEDURE cashnstore.sp_recalculate_sale_total IS 'Kirsten Iana Catat | SALE | Operation 3: Recalculate Sale Total (UPDATE)';

-- ----------------------------------------------------------------------------------------
-- PART: Kirsten Iana Catat
-- SALE | Operation 4: Void Sale: DELETE
-- Routine: cashnstore.sp_void_sale (procedure)
-- NOTE: relies on trigger trg_audit_sale, which no activity script creates.
-- ----------------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE cashnstore.sp_void_sale(
    IN p_actor_id INT,
    IN p_sale_id  INT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public
AS $$
    -- PART: Catat | SALE | DELETE
BEGIN
    IF NOT EXISTS (SELECT 1 FROM user_account ua
                   WHERE ua.user_id = p_actor_id AND ua.role = 'Owner' AND ua.is_active) THEN
        RAISE EXCEPTION 'Access denied: only an active Owner can %', 'void sales'
            USING ERRCODE = '42501';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM sale s WHERE s.sale_id = p_sale_id) THEN
        RAISE EXCEPTION 'Sale % not found', p_sale_id USING ERRCODE = 'P0002';
    END IF;

    -- 1) return the stock
    UPDATE product p
    SET stock_quantity = p.stock_quantity + t.qty
    FROM (SELECT si.product_id, SUM(si.quantity_sold)::INT AS qty
          FROM sale_item si WHERE si.sale_id = p_sale_id
          GROUP BY si.product_id) t
    WHERE p.product_id = t.product_id;

    -- 2) delete children, then the header
    DELETE FROM sale_item WHERE sale_id = p_sale_id;
    DELETE FROM sale WHERE sale_id = p_sale_id;

    RAISE NOTICE 'Sale % voided and stock restored', p_sale_id;
END;
$$;
COMMENT ON PROCEDURE cashnstore.sp_void_sale IS 'Kirsten Iana Catat | SALE | Operation 4: Void Sale (DELETE)';

-- ----------------------------------------------------------------------------------------
-- PART: Kirsten Iana Catat
-- SALE_ITEM | Operation 5: Add Item to Sale: CREATE
-- Routine: cashnstore.sp_add_sale_item (procedure)
-- KNOWN ISSUE: changes stock outside the 06:00-22:00 rule.
-- ----------------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE cashnstore.sp_add_sale_item(
    IN    p_sale_id    INT,
    IN    p_product_id INT,
    IN    p_quantity   INT,
    INOUT p_item_id    INT DEFAULT NULL
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public
AS $$
    -- PART: Catat | SALE_ITEM | CREATE
DECLARE
    v_price     NUMERIC(10,2);
    v_stock     INT;
    v_threshold INT;
    v_total     NUMERIC;
BEGIN
    IF p_quantity IS NULL OR p_quantity <= 0 THEN
        RAISE EXCEPTION 'Quantity must be greater than zero';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM sale s WHERE s.sale_id = p_sale_id) THEN
        RAISE EXCEPTION 'Sale % not found', p_sale_id USING ERRCODE = 'P0002';
    END IF;

    SELECT p.unit_price, p.stock_quantity, p.min_threshold
    INTO v_price, v_stock, v_threshold
    FROM product p
    WHERE p.product_id = p_product_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Product % not found', p_product_id USING ERRCODE = 'P0002';

    END IF;
    IF v_stock < p_quantity THEN
        RAISE EXCEPTION 'Insufficient stock: only % available, % requested', v_stock, p_quantity;
    END IF;
    IF EXISTS (SELECT 1 FROM sale_item si WHERE si.sale_id = p_sale_id AND si.product_id = p_product_id) THEN
        RAISE EXCEPTION 'Product % is already in sale %. Use sp_update_sale_item_qty to change the quantity.',
            p_product_id, p_sale_id;
    END IF;

    INSERT INTO sale_item (sale_id, product_id, quantity_sold, line_total)
    VALUES (p_sale_id, p_product_id, p_quantity, v_price * p_quantity)
    RETURNING item_id INTO p_item_id;

    UPDATE product SET stock_quantity = stock_quantity - p_quantity
    WHERE product_id = p_product_id;

    IF v_stock - p_quantity <= v_threshold
       AND NOT EXISTS (SELECT 1 FROM inventory_alert ia
                       WHERE ia.product_id = p_product_id AND ia.status = 'OPEN') THEN
        INSERT INTO inventory_alert (product_id) VALUES (p_product_id);
        RAISE NOTICE 'Low-stock alert opened for product %', p_product_id;
    END IF;

    CALL sp_recalculate_sale_total(p_sale_id, v_total);
    RAISE NOTICE 'Item % added to sale % (sale total = %)', p_item_id, p_sale_id, v_total;
END;
$$;
COMMENT ON PROCEDURE cashnstore.sp_add_sale_item IS 'Kirsten Iana Catat | SALE_ITEM | Operation 5: Add Item to Sale (CREATE)';

-- ----------------------------------------------------------------------------------------
-- PART: Kirsten Iana Catat
-- SALE_ITEM | Operation 6: View Sale Items (Receipt): READ
-- Routine: cashnstore.fn_view_sale_items (function)
-- ----------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION cashnstore.fn_view_sale_items(
    p_sale_id INT
)
RETURNS TABLE (
    item_id       INT,
    product_id    INT,
    product_name  VARCHAR(100),
    quantity_sold INT,
    unit_price    NUMERIC(10,2),
    line_total    NUMERIC(10,2)
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public
AS $$
    -- PART: Catat | SALE_ITEM | READ
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sale s WHERE s.sale_id = p_sale_id) THEN
        RAISE EXCEPTION 'Sale % not found', p_sale_id USING ERRCODE = 'P0002';
    END IF;

    RETURN QUERY
    SELECT si.item_id, si.product_id, p.product_name, si.quantity_sold,
           ROUND(si.line_total / si.quantity_sold, 2), si.line_total
    FROM sale_item si
    JOIN product p ON p.product_id = si.product_id
    WHERE si.sale_id = p_sale_id
    ORDER BY si.item_id;
END;
$$;
COMMENT ON FUNCTION cashnstore.fn_view_sale_items IS 'Kirsten Iana Catat | SALE_ITEM | Operation 6: View Sale Items (Receipt) (READ)';

-- ----------------------------------------------------------------------------------------
-- PART: Kirsten Iana Catat
-- SALE_ITEM | Operation 7: Change Item Quantity: UPDATE
-- Routine: cashnstore.sp_update_sale_item_qty (procedure)
-- ----------------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE cashnstore.sp_update_sale_item_qty(
    IN    p_item_id      INT,
    IN    p_new_quantity INT,
    INOUT p_sale_total   NUMERIC DEFAULT 0
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public
AS $$
    -- PART: Catat | SALE_ITEM | UPDATE
DECLARE
    v_sale      INT;
    v_product   INT;
    v_old_qty   INT;
    v_old_total NUMERIC(10,2);
    v_stock     INT;
    v_threshold INT;
    v_delta     INT;
BEGIN

    IF p_new_quantity IS NULL OR p_new_quantity <= 0 THEN
        RAISE EXCEPTION 'New quantity must be greater than zero (use sp_remove_sale_item to delete the line)';
    END IF;

    SELECT si.sale_id, si.product_id, si.quantity_sold, si.line_total
    INTO v_sale, v_product, v_old_qty, v_old_total
    FROM sale_item si
    WHERE si.item_id = p_item_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Sale item % not found', p_item_id USING ERRCODE = 'P0002';
    END IF;

    SELECT p.stock_quantity, p.min_threshold INTO v_stock, v_threshold
    FROM product p WHERE p.product_id = v_product
    FOR UPDATE;

    v_delta := p_new_quantity - v_old_qty;
    IF v_delta > v_stock THEN
        RAISE EXCEPTION 'Insufficient stock: only % more available, % requested', v_stock, v_delta;
    END IF;

    UPDATE sale_item
    SET quantity_sold = p_new_quantity,
        line_total    = ROUND(v_old_total / v_old_qty * p_new_quantity, 2)
    WHERE item_id = p_item_id;

    UPDATE product SET stock_quantity = stock_quantity - v_delta
    WHERE product_id = v_product;

    IF v_stock - v_delta <= v_threshold
       AND NOT EXISTS (SELECT 1 FROM inventory_alert ia
                       WHERE ia.product_id = v_product AND ia.status = 'OPEN') THEN
        INSERT INTO inventory_alert (product_id) VALUES (v_product);
    END IF;

    CALL sp_recalculate_sale_total(v_sale, p_sale_total);
    RAISE NOTICE 'Item % quantity % -> %, sale total = %', p_item_id, v_old_qty, p_new_quantity, p_sale_total;
END;
$$;
COMMENT ON PROCEDURE cashnstore.sp_update_sale_item_qty IS 'Kirsten Iana Catat | SALE_ITEM | Operation 7: Change Item Quantity (UPDATE)';

-- ----------------------------------------------------------------------------------------
-- PART: Kirsten Iana Catat
-- SALE_ITEM | Operation 8: Remove Item from Sale: DELETE
-- Routine: cashnstore.sp_remove_sale_item (procedure)
-- KNOWN ISSUE: Staff can empty a sale although only the Owner may void it.
-- ----------------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE cashnstore.sp_remove_sale_item(
    IN    p_item_id    INT,
    INOUT p_sale_total NUMERIC DEFAULT 0
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public
AS $$
    -- PART: Catat | SALE_ITEM | DELETE
DECLARE
    v_sale    INT;
    v_product INT;
    v_qty     INT;
BEGIN
    SELECT si.sale_id, si.product_id, si.quantity_sold
    INTO v_sale, v_product, v_qty
    FROM sale_item si
    WHERE si.item_id = p_item_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Sale item % not found', p_item_id USING ERRCODE = 'P0002';
    END IF;

    UPDATE product SET stock_quantity = stock_quantity + v_qty

    WHERE product_id = v_product;

    DELETE FROM sale_item WHERE item_id = p_item_id;

    CALL sp_recalculate_sale_total(v_sale, p_sale_total);
    RAISE NOTICE 'Item % removed from sale %, new total = %', p_item_id, v_sale, p_sale_total;
END;
$$;
COMMENT ON PROCEDURE cashnstore.sp_remove_sale_item IS 'Kirsten Iana Catat | SALE_ITEM | Operation 8: Remove Item from Sale (DELETE)';

RESET search_path;
