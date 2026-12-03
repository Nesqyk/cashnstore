-- CLASS PART: James A. Aredidon (USER_ACCOUNT, PRODUCT). APP versions (schema public) of the routines in
-- db/class/10_aredidon.sql: same names, mapped to the app's tables. The web app calls these.
-- Extra parameters for app-only columns come after the submitted ones and all have defaults.
-- Differences from the submitted versions are listed in docs/STORED_ROUTINES.md. Safe to re-run.

-- ---------------------------------------------------------------------------
-- USER_ACCOUNT
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_add_staff_account(
  IN    p_actor_id   integer,
  IN    p_username   text,
  IN    p_password   text,
  IN    p_full_name  text,
  IN    p_email      text,
  IN    p_contact_no text,
  INOUT p_user_id    integer DEFAULT NULL,
  IN    p_job_title  text    DEFAULT 'Cashier',
  IN    p_station    text    DEFAULT 'Register 1',
  IN    p_avatar_key text    DEFAULT NULL,
  IN    p_daily_goal numeric DEFAULT 7000,
  IN    p_must_change_password boolean DEFAULT TRUE
)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
    -- PART: Aredidon | USER_ACCOUNT | CREATE (app version)
DECLARE
  v_constraint text;
BEGIN
  IF NOT fn_is_active_owner(p_actor_id) THEN
    RAISE EXCEPTION 'Access denied: only an active Owner can add staff accounts' USING ERRCODE = '42501';
  END IF;
  IF p_username IS NULL OR char_length(trim(p_username)) < 3 THEN
    RAISE EXCEPTION 'Username must be at least 3 characters';
  END IF;
  IF p_password IS NULL OR char_length(p_password) < 8 THEN
    RAISE EXCEPTION 'Password must be at least 8 characters';
  END IF;
  IF p_full_name IS NULL OR trim(p_full_name) = '' THEN
    RAISE EXCEPTION 'Full name is required';
  END IF;
  IF NULLIF(trim(p_email), '') IS NOT NULL AND p_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' THEN
    RAISE EXCEPTION 'A valid e-mail address is required';
  END IF;

  INSERT INTO users (username, full_name, email, mobile, password_hash, role_id, job_title, station,
                     avatar_key, daily_goal, must_change_password, created_by)
  VALUES (trim(p_username), trim(p_full_name), NULLIF(trim(p_email), ''), NULLIF(trim(p_contact_no), ''),
          crypt(p_password, gen_salt('bf', 10)), (SELECT id FROM roles WHERE code = 'cashier'),
          p_job_title, p_station, p_avatar_key, p_daily_goal, p_must_change_password, p_actor_id)
  RETURNING id INTO p_user_id;
EXCEPTION
  WHEN unique_violation THEN
    GET STACKED DIAGNOSTICS v_constraint = CONSTRAINT_NAME;
    RAISE EXCEPTION 'Username or e-mail already exists: % / %', p_username, p_email
      USING ERRCODE = '23505', CONSTRAINT = v_constraint;
END;
$$;

CREATE OR REPLACE FUNCTION fn_view_staff_accounts(
  p_actor_id  integer,
  p_role      text    DEFAULT NULL,
  p_is_active boolean DEFAULT NULL
)
RETURNS TABLE (user_id integer, username text, full_name text, contact_no text, role text,
               is_active boolean, date_created timestamptz)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
    -- PART: Aredidon | USER_ACCOUNT | READ (app version)
BEGIN
  IF NOT fn_is_active_owner(p_actor_id) THEN
    RAISE EXCEPTION 'Access denied: only an active Owner can view staff accounts' USING ERRCODE = '42501';
  END IF;
  IF p_role IS NOT NULL AND p_role NOT IN ('Owner', 'Staff') THEN
    RAISE EXCEPTION 'Invalid role filter: % (allowed: Owner, Staff)', p_role;
  END IF;

  RETURN QUERY
  SELECT u.id, u.username, u.full_name, u.mobile,
         CASE WHEN r.code = 'owner' THEN 'Owner' ELSE 'Staff' END, u.is_active, u.created_at
    FROM users u JOIN roles r ON r.id = u.role_id
   WHERE (p_role IS NULL OR (r.code = 'owner') = (p_role = 'Owner'))
     AND (p_is_active IS NULL OR u.is_active = p_is_active)
   ORDER BY u.full_name;
END;
$$;

-- NULL keeps the current value. An empty string clears contact number or e-mail.
CREATE OR REPLACE PROCEDURE sp_update_staff_account(
  IN p_actor_id   integer,
  IN p_user_id    integer,
  IN p_full_name  text    DEFAULT NULL,
  IN p_contact_no text    DEFAULT NULL,
  IN p_role       text    DEFAULT NULL,
  IN p_is_active  boolean DEFAULT NULL,
  IN p_email      text    DEFAULT NULL,
  IN p_job_title  text    DEFAULT NULL,
  IN p_station    text    DEFAULT NULL,
  IN p_avatar_key text    DEFAULT NULL,
  IN p_daily_goal numeric DEFAULT NULL
)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
    -- PART: Aredidon | USER_ACCOUNT | UPDATE (app version)
BEGIN
  IF NOT fn_is_active_owner(p_actor_id) THEN
    RAISE EXCEPTION 'Access denied: only an active Owner can update staff accounts' USING ERRCODE = '42501';
  END IF;
  IF p_role IS NOT NULL AND p_role NOT IN ('Owner', 'Staff') THEN
    RAISE EXCEPTION 'Invalid role: % (allowed: Owner, Staff)', p_role;
  END IF;
  IF p_user_id = p_actor_id AND (p_is_active IS FALSE OR (p_role IS NOT NULL AND p_role <> 'Owner')) THEN
    RAISE EXCEPTION 'You cannot deactivate or demote your own account';
  END IF;

  UPDATE users
     SET full_name  = COALESCE(NULLIF(trim(p_full_name), ''), full_name),
         mobile     = CASE WHEN p_contact_no IS NULL THEN mobile ELSE NULLIF(trim(p_contact_no), '') END,
         email      = CASE WHEN p_email IS NULL THEN email ELSE NULLIF(trim(p_email), '') END,
         role_id    = CASE WHEN p_role IS NULL THEN role_id
                           ELSE (SELECT id FROM roles WHERE code = CASE p_role WHEN 'Owner' THEN 'owner' ELSE 'cashier' END) END,
         is_active  = COALESCE(p_is_active, is_active),
         job_title  = COALESCE(p_job_title, job_title),
         station    = COALESCE(p_station, station),
         avatar_key = CASE WHEN p_avatar_key IS NULL THEN avatar_key ELSE NULLIF(p_avatar_key, '') END,
         daily_goal = COALESCE(p_daily_goal, daily_goal),
         updated_at = now()
   WHERE id = p_user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'User account % not found', p_user_id USING ERRCODE = 'P0002';
  END IF;
END;
$$;

CREATE OR REPLACE PROCEDURE sp_delete_staff_account(
  IN p_actor_id integer,
  IN p_user_id  integer
)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
    -- PART: Aredidon | USER_ACCOUNT | DELETE (app version)
BEGIN
  IF NOT fn_is_active_owner(p_actor_id) THEN
    RAISE EXCEPTION 'Access denied: only an active Owner can delete staff accounts' USING ERRCODE = '42501';
  END IF;
  IF p_user_id = p_actor_id THEN
    RAISE EXCEPTION 'You cannot delete your own account';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM users WHERE id = p_user_id) THEN
    RAISE EXCEPTION 'User account % not found', p_user_id USING ERRCODE = 'P0002';
  END IF;
  IF EXISTS (SELECT 1 FROM sales WHERE user_id = p_user_id)
     OR EXISTS (SELECT 1 FROM gcash_transactions WHERE user_id = p_user_id) THEN
    RAISE EXCEPTION 'This account already has sale or GCash records and cannot be deleted. Turn off "Can log in" instead.';
  END IF;

  DELETE FROM users WHERE id = p_user_id;
END;
$$;

-- ---------------------------------------------------------------------------
-- PRODUCT
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_add_product(
  IN    p_product_name   text,
  IN    p_unit_price     numeric,
  IN    p_stock_quantity integer DEFAULT 0,
  IN    p_min_threshold  integer DEFAULT 5,
  INOUT p_product_id     integer DEFAULT NULL,
  IN    p_description    text    DEFAULT '',
  IN    p_barcode        text    DEFAULT NULL,
  IN    p_category_id    integer DEFAULT NULL,
  IN    p_supplier_id    integer DEFAULT NULL,
  IN    p_cost           numeric DEFAULT 0,
  IN    p_unit           text    DEFAULT 'pcs',
  IN    p_image_url      text    DEFAULT NULL,
  IN    p_actor_id       integer DEFAULT NULL
)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
    -- PART: Aredidon | PRODUCT | CREATE (app version)
BEGIN
  IF p_product_name IS NULL OR trim(p_product_name) = '' THEN
    RAISE EXCEPTION 'Product name is required';
  END IF;
  IF p_unit_price IS NULL OR p_unit_price < 0 THEN
    RAISE EXCEPTION 'Unit price must be zero or higher';
  END IF;
  IF COALESCE(p_stock_quantity, 0) < 0 OR COALESCE(p_min_threshold, 5) < 0 THEN
    RAISE EXCEPTION 'Stock quantity and minimum threshold must be zero or higher';
  END IF;
  -- the app tells sizes apart by description, so both must match to count as a duplicate
  IF EXISTS (SELECT 1 FROM products WHERE lower(name) = lower(trim(p_product_name))
                AND lower(description) = lower(trim(COALESCE(p_description, '')))) THEN
    RAISE EXCEPTION 'Product "%" already exists', trim(p_product_name);
  END IF;

  INSERT INTO products (name, description, barcode, category_id, supplier_id, price, cost, stock_qty, reorder_level, unit, image_url)
  VALUES (trim(p_product_name), trim(COALESCE(p_description, '')), p_barcode, p_category_id, p_supplier_id, p_unit_price,
          COALESCE(p_cost, 0), COALESCE(p_stock_quantity, 0), COALESCE(p_min_threshold, 5), COALESCE(p_unit, 'pcs'), p_image_url)
  RETURNING id INTO p_product_id;

  IF COALESCE(p_stock_quantity, 0) > 0 THEN
    INSERT INTO stock_movements (product_id, user_id, kind, qty_change, ref_type, note)
    VALUES (p_product_id, p_actor_id, 'adjustment', p_stock_quantity, 'product', 'Starting stock');
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION fn_search_products(
  p_search text DEFAULT NULL
)
RETURNS TABLE (product_id integer, product_name text, unit_price numeric, stock_quantity integer,
               min_threshold integer, low_stock boolean)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
    -- PART: Aredidon | PRODUCT | READ (app version)
BEGIN
  RETURN QUERY
  SELECT p.id, p.name, p.price, p.stock_qty, p.reorder_level, p.stock_qty <= p.reorder_level
    FROM products p
   WHERE p_search IS NULL OR trim(p_search) = ''
      OR strpos(lower(p.name), lower(trim(p_search))) > 0
      OR strpos(lower(p.description), lower(trim(p_search))) > 0
      OR strpos(COALESCE(p.barcode, ''), trim(p_search)) > 0
   ORDER BY p.name;
END;
$$;

-- NULL keeps the current value. '' clears barcode or photo; 0 clears category or supplier.
CREATE OR REPLACE PROCEDURE sp_update_product(
  IN    p_product_id      integer,
  IN    p_product_name    text    DEFAULT NULL,
  IN    p_unit_price      numeric DEFAULT NULL,
  IN    p_stock_quantity  integer DEFAULT NULL,
  IN    p_min_threshold   integer DEFAULT NULL,
  INOUT p_alerts_resolved integer DEFAULT 0,
  IN    p_description     text    DEFAULT NULL,
  IN    p_barcode         text    DEFAULT NULL,
  IN    p_category_id     integer DEFAULT NULL,
  IN    p_supplier_id     integer DEFAULT NULL,
  IN    p_cost            numeric DEFAULT NULL,
  IN    p_unit            text    DEFAULT NULL,
  IN    p_image_url       text    DEFAULT NULL,
  IN    p_actor_id        integer DEFAULT NULL,
  IN    p_movement_kind   text    DEFAULT 'adjustment',
  IN    p_ref_type        text    DEFAULT 'product',
  IN    p_ref_id          bigint  DEFAULT NULL,
  IN    p_note            text    DEFAULT 'Stock count'
)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
    -- PART: Aredidon | PRODUCT | UPDATE (app version)
DECLARE
  v_old    products%ROWTYPE;
  v_stock  integer;
  v_min    integer;
BEGIN
  p_alerts_resolved := 0;
  IF p_unit_price < 0 THEN RAISE EXCEPTION 'Unit price must be zero or higher'; END IF;
  IF p_stock_quantity < 0 THEN RAISE EXCEPTION 'Stock quantity must be zero or higher'; END IF;
  IF p_min_threshold < 0 THEN RAISE EXCEPTION 'Minimum threshold must be zero or higher'; END IF;

  SELECT * INTO v_old FROM products WHERE id = p_product_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Product % not found', p_product_id USING ERRCODE = 'P0002';
  END IF;
  IF (p_product_name IS NOT NULL OR p_description IS NOT NULL)
     AND EXISTS (SELECT 1 FROM products WHERE id <> p_product_id
                    AND lower(name) = lower(COALESCE(NULLIF(trim(p_product_name), ''), v_old.name))
                    AND lower(description) = lower(trim(COALESCE(p_description, v_old.description)))) THEN
    RAISE EXCEPTION 'Another product named "%" already exists', COALESCE(NULLIF(trim(p_product_name), ''), v_old.name);
  END IF;

  UPDATE products
     SET name          = COALESCE(NULLIF(trim(p_product_name), ''), name),
         price         = COALESCE(p_unit_price, price),
         stock_qty     = COALESCE(p_stock_quantity, stock_qty),
         reorder_level = COALESCE(p_min_threshold, reorder_level),
         description   = COALESCE(trim(p_description), description),
         barcode       = CASE WHEN p_barcode IS NULL THEN barcode ELSE NULLIF(p_barcode, '') END,
         category_id   = CASE WHEN p_category_id IS NULL THEN category_id ELSE NULLIF(p_category_id, 0) END,
         supplier_id   = CASE WHEN p_supplier_id IS NULL THEN supplier_id ELSE NULLIF(p_supplier_id, 0) END,
         cost          = COALESCE(p_cost, cost),
         unit          = COALESCE(p_unit, unit),
         image_url     = CASE WHEN p_image_url IS NULL THEN image_url ELSE NULLIF(p_image_url, '') END,
         updated_at    = now()
   WHERE id = p_product_id
  RETURNING stock_qty, reorder_level INTO v_stock, v_min;

  IF v_stock <> v_old.stock_qty THEN
    INSERT INTO stock_movements (product_id, user_id, kind, qty_change, ref_type, ref_id, note)
    VALUES (p_product_id, p_actor_id, p_movement_kind, v_stock - v_old.stock_qty, p_ref_type, p_ref_id, p_note);
  END IF;

  IF v_stock > v_min THEN
    UPDATE inventory_alert SET status = 'RESOLVED' WHERE product_id = p_product_id AND status = 'OPEN';
    GET DIAGNOSTICS p_alerts_resolved = ROW_COUNT;
  END IF;
END;
$$;

CREATE OR REPLACE PROCEDURE sp_delete_product(
  IN p_actor_id   integer,
  IN p_product_id integer
)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
    -- PART: Aredidon | PRODUCT | DELETE (app version)
BEGIN
  IF NOT fn_is_active_owner(p_actor_id) THEN
    RAISE EXCEPTION 'Access denied: only an active Owner can delete products' USING ERRCODE = '42501';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM products WHERE id = p_product_id) THEN
    RAISE EXCEPTION 'Product % not found', p_product_id USING ERRCODE = 'P0002';
  END IF;
  IF EXISTS (SELECT 1 FROM sale_items WHERE product_id = p_product_id)
     OR EXISTS (SELECT 1 FROM restocks WHERE product_id = p_product_id) THEN
    RAISE EXCEPTION 'This product has sales or delivery records and cannot be deleted. Archive it instead.';
  END IF;
  IF EXISTS (SELECT 1 FROM inventory_alert WHERE product_id = p_product_id AND status = 'OPEN') THEN
    RAISE EXCEPTION 'This product has an OPEN alert. Resolve it before deleting.';
  END IF;

  DELETE FROM products WHERE id = p_product_id;   -- resolved alerts go with it
END;
$$;

-- ---------------------------------------------------------------------------
-- Owners (pgAdmin Comment) and privileges
-- ---------------------------------------------------------------------------
COMMENT ON PROCEDURE sp_add_staff_account IS 'James A. Aredidon | USER_ACCOUNT | Operation 1: Add Staff Account (CREATE) | app version';
COMMENT ON FUNCTION  fn_view_staff_accounts IS 'James A. Aredidon | USER_ACCOUNT | Operation 2: View Staff Accounts (READ) | app version';
COMMENT ON PROCEDURE sp_update_staff_account IS 'James A. Aredidon | USER_ACCOUNT | Operation 3: Update Staff Role and Contact Information (UPDATE) | app version';
COMMENT ON PROCEDURE sp_delete_staff_account IS 'James A. Aredidon | USER_ACCOUNT | Operation 4: Delete Unused Staff Account (DELETE) | app version';
COMMENT ON PROCEDURE sp_add_product IS 'James A. Aredidon | PRODUCT | Operation 5: Add New Product (CREATE) | app version';
COMMENT ON FUNCTION  fn_search_products IS 'James A. Aredidon | PRODUCT | Operation 6: Search and View Products (READ) | app version';
COMMENT ON PROCEDURE sp_update_product IS 'James A. Aredidon | PRODUCT | Operation 7: Update Product Price and Stock (Restock) (UPDATE) | app version';
COMMENT ON PROCEDURE sp_delete_product IS 'James A. Aredidon | PRODUCT | Operation 8: Delete Product (DELETE) | app version';

REVOKE EXECUTE ON ROUTINE sp_add_staff_account, fn_view_staff_accounts, sp_update_staff_account,
  sp_delete_staff_account, sp_add_product, fn_search_products, sp_update_product, sp_delete_product FROM PUBLIC;
