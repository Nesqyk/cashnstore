-- CLASS PART: Kirsten Iana Catat (SALE, SALE_ITEM). APP versions (schema public) of the routines in
-- db/class/20_catat.sql: same names, mapped to the app's tables. The web app calls these.
-- Extra parameters for app-only columns come after the submitted ones and all have defaults.
-- Differences from the submitted versions are listed in docs/STORED_ROUTINES.md. Safe to re-run.

-- ---------------------------------------------------------------------------
-- SALE
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_create_sale(
  IN    p_user_id        integer,
  INOUT p_sale_id        bigint  DEFAULT NULL,
  IN    p_payment_method text    DEFAULT 'cash',
  IN    p_station        text    DEFAULT 'Register 1',
  IN    p_customer_id    integer DEFAULT NULL,
  IN    p_discount_type  text    DEFAULT NULL,
  IN    p_cash_received  numeric DEFAULT NULL
)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
    -- PART: Catat | SALE | CREATE (app version)
BEGIN
  IF NOT EXISTS (SELECT 1 FROM users WHERE id = p_user_id AND is_active) THEN
    RAISE EXCEPTION 'User % does not exist or is not active', p_user_id;
  END IF;

  INSERT INTO sales (user_id, customer_id, station, payment_method, subtotal, discount, discount_type, total, cash_received)
  VALUES (p_user_id, p_customer_id, p_station, p_payment_method, 0, 0, p_discount_type, 0, p_cash_received)
  RETURNING id INTO p_sale_id;
END;
$$;

CREATE OR REPLACE FUNCTION fn_view_sales(
  p_date_from date    DEFAULT NULL,
  p_date_to   date    DEFAULT NULL,
  p_user_id   integer DEFAULT NULL
)
RETURNS TABLE (sale_id bigint, sale_date timestamptz, cashier text, item_lines bigint, total_amount numeric)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
    -- PART: Catat | SALE | READ (app version)
BEGIN
  IF p_date_from > p_date_to THEN
    RAISE EXCEPTION 'Date range is invalid: % is after %', p_date_from, p_date_to;
  END IF;

  -- dates are the store's local dates
  RETURN QUERY
  SELECT s.id, s.created_at, u.full_name, count(si.id), s.total
    FROM sales s
    JOIN users u ON u.id = s.user_id
    LEFT JOIN sale_items si ON si.sale_id = s.id
   WHERE (p_date_from IS NULL OR s.created_at >= (p_date_from::timestamp AT TIME ZONE store_tz()))
     AND (p_date_to   IS NULL OR s.created_at <  ((p_date_to + 1)::timestamp AT TIME ZONE store_tz()))
     AND (p_user_id   IS NULL OR s.user_id = p_user_id)
   GROUP BY s.id, u.full_name
   ORDER BY s.created_at DESC, s.id DESC;
END;
$$;

-- p_discount_pct: NULL uses the store's current senior/PWD percent (a new sale). When an old sale is
-- edited, the caller passes the percent that sale was given.
CREATE OR REPLACE PROCEDURE sp_recalculate_sale_total(
  IN    p_sale_id      bigint,
  INOUT p_total        numeric DEFAULT 0,
  IN    p_discount_pct numeric DEFAULT NULL
)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
    -- PART: Catat | SALE | UPDATE (app version)
DECLARE
  v_sale     sales%ROWTYPE;
  v_subtotal numeric(12,2);
  v_discount numeric(12,2) := 0;
BEGIN
  SELECT * INTO v_sale FROM sales WHERE id = p_sale_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Sale % not found', p_sale_id USING ERRCODE = 'P0002';
  END IF;

  SELECT COALESCE(sum(line_total), 0) INTO v_subtotal FROM sale_items WHERE sale_id = p_sale_id;
  IF v_sale.discount_type IS NOT NULL THEN
    v_discount := round(v_subtotal * COALESCE(p_discount_pct, (SELECT discount_percent FROM store_settings WHERE id = 1)) / 100, 2);
  END IF;
  p_total := v_subtotal - v_discount;

  UPDATE sales
     SET subtotal      = v_subtotal,
         discount      = v_discount,
         total         = p_total,
         cash_received = CASE WHEN payment_method = 'cash' THEN GREATEST(COALESCE(cash_received, p_total), p_total) END,
         change_given  = CASE WHEN payment_method = 'cash' THEN GREATEST(COALESCE(cash_received, p_total), p_total) - p_total END
   WHERE id = p_sale_id;
END;
$$;

CREATE OR REPLACE PROCEDURE sp_void_sale(
  IN p_actor_id integer,
  IN p_sale_id  bigint
)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
    -- PART: Catat | SALE | DELETE (app version)
DECLARE
  v_sale sales%ROWTYPE;
  v_item record;
BEGIN
  IF NOT fn_is_active_owner(p_actor_id) THEN
    RAISE EXCEPTION 'Access denied: only an active Owner can void sales' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_sale FROM sales WHERE id = p_sale_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Sale % not found', p_sale_id USING ERRCODE = 'P0002';
  END IF;
  IF v_sale.status = 'refunded' THEN
    RAISE EXCEPTION 'This sale was refunded, so its stock is already back. It cannot be voided.';
  END IF;

  FOR v_item IN SELECT product_id, qty FROM sale_items
                 WHERE sale_id = p_sale_id AND product_id IS NOT NULL ORDER BY product_id LOOP
    UPDATE products SET stock_qty = stock_qty + v_item.qty, updated_at = now() WHERE id = v_item.product_id;
    INSERT INTO stock_movements (product_id, user_id, kind, qty_change, ref_type, ref_id, note)
    VALUES (v_item.product_id, p_actor_id, 'adjustment', v_item.qty, 'sale', p_sale_id, 'Void of ' || v_sale.sale_no);
  END LOOP;
  IF v_sale.payment_method = 'utang' AND v_sale.customer_id IS NOT NULL THEN
    UPDATE customers SET balance = GREATEST(balance - v_sale.total, 0) WHERE id = v_sale.customer_id;
  END IF;

  DELETE FROM sales WHERE id = p_sale_id;   -- its sale_items go with it
END;
$$;

-- ---------------------------------------------------------------------------
-- SALE_ITEM
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_add_sale_item(
  IN    p_sale_id    bigint,
  IN    p_product_id integer,
  IN    p_quantity   integer,
  INOUT p_item_id    bigint DEFAULT NULL
)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
    -- PART: Catat | SALE_ITEM | CREATE (app version)
DECLARE
  v_sale    sales%ROWTYPE;
  v_product products%ROWTYPE;
  v_total   numeric;
  v_alert   integer;
BEGIN
  IF p_quantity IS NULL OR p_quantity <= 0 THEN
    RAISE EXCEPTION 'Quantity must be greater than zero';
  END IF;
  SELECT * INTO v_sale FROM sales WHERE id = p_sale_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Sale % not found', p_sale_id USING ERRCODE = 'P0002';
  END IF;
  IF v_sale.status <> 'completed' THEN
    RAISE EXCEPTION 'Items cannot be added to a refunded sale';
  END IF;
  SELECT * INTO v_product FROM products WHERE id = p_product_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Product % not found', p_product_id USING ERRCODE = 'P0002';
  END IF;
  IF NOT v_product.is_active THEN
    RAISE EXCEPTION '% is not available', v_product.name;
  END IF;
  IF v_product.stock_qty < p_quantity THEN
    RAISE EXCEPTION 'Insufficient stock: only % available, % requested', v_product.stock_qty, p_quantity;
  END IF;
  IF EXISTS (SELECT 1 FROM sale_items WHERE sale_id = p_sale_id AND product_id = p_product_id) THEN
    RAISE EXCEPTION '% is already in this sale. Change its quantity instead.', v_product.name;
  END IF;

  INSERT INTO sale_items (sale_id, product_id, product_name, description, qty, unit_price, unit_cost)
  VALUES (p_sale_id, p_product_id, v_product.name, v_product.description, p_quantity, v_product.price, v_product.cost)
  RETURNING id INTO p_item_id;

  UPDATE products SET stock_qty = stock_qty - p_quantity, updated_at = now() WHERE id = p_product_id;
  INSERT INTO stock_movements (product_id, user_id, kind, qty_change, ref_type, ref_id, note)
  VALUES (p_product_id, v_sale.user_id, 'sale', -p_quantity, 'sale', p_sale_id, v_sale.sale_no);

  -- low stock opens an alert through Sasutil's routine, unless one is already open
  IF v_product.stock_qty - p_quantity <= v_product.reorder_level
     AND NOT EXISTS (SELECT 1 FROM inventory_alert WHERE product_id = p_product_id AND status = 'OPEN') THEN
    CALL sp_raise_inventory_alert(p_product_id, v_alert);
  END IF;

  CALL sp_recalculate_sale_total(p_sale_id, v_total);
END;
$$;

CREATE OR REPLACE FUNCTION fn_view_sale_items(
  p_sale_id bigint
)
RETURNS TABLE (item_id bigint, product_id integer, product_name text, description text,
               quantity_sold integer, unit_price numeric, line_total numeric)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
    -- PART: Catat | SALE_ITEM | READ (app version)
BEGIN
  IF NOT EXISTS (SELECT 1 FROM sales WHERE id = p_sale_id) THEN
    RAISE EXCEPTION 'Sale % not found', p_sale_id USING ERRCODE = 'P0002';
  END IF;

  RETURN QUERY
  SELECT si.id, si.product_id, si.product_name, si.description, si.qty, si.unit_price, si.line_total
    FROM sale_items si
   WHERE si.sale_id = p_sale_id
   ORDER BY si.id;
END;
$$;

-- Owner only (the submitted version has no check, which let Staff empty a sale).
CREATE OR REPLACE PROCEDURE sp_update_sale_item_qty(
  IN    p_item_id      bigint,
  IN    p_new_quantity integer,
  INOUT p_sale_total   numeric DEFAULT 0,
  IN    p_actor_id     integer DEFAULT NULL
)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
    -- PART: Catat | SALE_ITEM | UPDATE (app version)
DECLARE
  v_item    sale_items%ROWTYPE;
  v_sale    sales%ROWTYPE;
  v_product products%ROWTYPE;
  v_delta   integer;
  v_pct     numeric;
  v_alert   integer;
BEGIN
  IF NOT fn_is_active_owner(p_actor_id) THEN
    RAISE EXCEPTION 'Access denied: only an active Owner can change a saved sale' USING ERRCODE = '42501';
  END IF;
  IF p_new_quantity IS NULL OR p_new_quantity <= 0 THEN
    RAISE EXCEPTION 'New quantity must be greater than zero (remove the item instead)';
  END IF;
  SELECT * INTO v_item FROM sale_items WHERE id = p_item_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Sale item % not found', p_item_id USING ERRCODE = 'P0002';
  END IF;
  SELECT * INTO v_sale FROM sales WHERE id = v_item.sale_id FOR UPDATE;
  IF v_sale.status <> 'completed' THEN
    RAISE EXCEPTION 'A refunded sale cannot be changed';
  END IF;
  v_delta := p_new_quantity - v_item.qty;
  v_pct := CASE WHEN v_sale.subtotal > 0 THEN round(v_sale.discount / v_sale.subtotal * 100, 2) END;

  SELECT * INTO v_product FROM products WHERE id = v_item.product_id FOR UPDATE;
  IF FOUND AND v_delta <> 0 THEN
    IF v_delta > v_product.stock_qty THEN
      RAISE EXCEPTION 'Insufficient stock: only % more available, % requested', v_product.stock_qty, v_delta;
    END IF;
    UPDATE products SET stock_qty = stock_qty - v_delta, updated_at = now() WHERE id = v_product.id;
    INSERT INTO stock_movements (product_id, user_id, kind, qty_change, ref_type, ref_id, note)
    VALUES (v_product.id, p_actor_id, 'adjustment', -v_delta, 'sale', v_sale.id, 'Changed ' || v_sale.sale_no);
    IF v_product.stock_qty - v_delta <= v_product.reorder_level
       AND NOT EXISTS (SELECT 1 FROM inventory_alert WHERE product_id = v_product.id AND status = 'OPEN') THEN
      CALL sp_raise_inventory_alert(v_product.id, v_alert);
    END IF;
  END IF;

  UPDATE sale_items SET qty = p_new_quantity WHERE id = p_item_id;
  CALL sp_recalculate_sale_total(v_sale.id, p_sale_total, v_pct);

  IF v_sale.payment_method = 'utang' AND v_sale.customer_id IS NOT NULL THEN
    UPDATE customers SET balance = GREATEST(balance + p_sale_total - v_sale.total, 0) WHERE id = v_sale.customer_id;
  END IF;
END;
$$;

CREATE OR REPLACE PROCEDURE sp_remove_sale_item(
  IN    p_item_id    bigint,
  INOUT p_sale_total numeric DEFAULT 0,
  IN    p_actor_id   integer DEFAULT NULL
)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
    -- PART: Catat | SALE_ITEM | DELETE (app version)
DECLARE
  v_item sale_items%ROWTYPE;
  v_sale sales%ROWTYPE;
  v_pct  numeric;
BEGIN
  IF NOT fn_is_active_owner(p_actor_id) THEN
    RAISE EXCEPTION 'Access denied: only an active Owner can change a saved sale' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_item FROM sale_items WHERE id = p_item_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Sale item % not found', p_item_id USING ERRCODE = 'P0002';
  END IF;
  SELECT * INTO v_sale FROM sales WHERE id = v_item.sale_id FOR UPDATE;
  IF v_sale.status <> 'completed' THEN
    RAISE EXCEPTION 'A refunded sale cannot be changed';
  END IF;
  v_pct := CASE WHEN v_sale.subtotal > 0 THEN round(v_sale.discount / v_sale.subtotal * 100, 2) END;

  IF v_item.product_id IS NOT NULL THEN
    UPDATE products SET stock_qty = stock_qty + v_item.qty, updated_at = now() WHERE id = v_item.product_id;
    INSERT INTO stock_movements (product_id, user_id, kind, qty_change, ref_type, ref_id, note)
    VALUES (v_item.product_id, p_actor_id, 'adjustment', v_item.qty, 'sale', v_sale.id, 'Removed from ' || v_sale.sale_no);
  END IF;
  DELETE FROM sale_items WHERE id = p_item_id;
  CALL sp_recalculate_sale_total(v_sale.id, p_sale_total, v_pct);

  IF v_sale.payment_method = 'utang' AND v_sale.customer_id IS NOT NULL THEN
    UPDATE customers SET balance = GREATEST(balance + p_sale_total - v_sale.total, 0) WHERE id = v_sale.customer_id;
  END IF;
END;
$$;

-- ---------------------------------------------------------------------------
-- Owners (pgAdmin Comment) and privileges
-- ---------------------------------------------------------------------------
COMMENT ON PROCEDURE sp_create_sale IS 'Kirsten Iana Catat | SALE | Operation 1: Open New Sale (CREATE) | app version';
COMMENT ON FUNCTION  fn_view_sales IS 'Kirsten Iana Catat | SALE | Operation 2: View Sales History (READ) | app version';
COMMENT ON PROCEDURE sp_recalculate_sale_total IS 'Kirsten Iana Catat | SALE | Operation 3: Recalculate Sale Total (UPDATE) | app version';
COMMENT ON PROCEDURE sp_void_sale IS 'Kirsten Iana Catat | SALE | Operation 4: Void Sale (DELETE) | app version';
COMMENT ON PROCEDURE sp_add_sale_item IS 'Kirsten Iana Catat | SALE_ITEM | Operation 5: Add Item to Sale (CREATE) | app version';
COMMENT ON FUNCTION  fn_view_sale_items IS 'Kirsten Iana Catat | SALE_ITEM | Operation 6: View Sale Items (Receipt) (READ) | app version';
COMMENT ON PROCEDURE sp_update_sale_item_qty IS 'Kirsten Iana Catat | SALE_ITEM | Operation 7: Change Item Quantity (UPDATE) | app version';
COMMENT ON PROCEDURE sp_remove_sale_item IS 'Kirsten Iana Catat | SALE_ITEM | Operation 8: Remove Item from Sale (DELETE) | app version';

REVOKE EXECUTE ON ROUTINE sp_create_sale, fn_view_sales, sp_recalculate_sale_total, sp_void_sale,
  sp_add_sale_item, fn_view_sale_items, sp_update_sale_item_qty, sp_remove_sale_item FROM PUBLIC;
