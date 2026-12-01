-- ========================================================================================
-- STORED ROUTINES | PART: James A. Aredidon | 8 operations
-- SQL as written in the member's Stored Routines document.
-- ========================================================================================
SET search_path = cashnstore, public;

-- ----------------------------------------------------------------------------------------
-- PART: James A. Aredidon
-- USER_ACCOUNT | Operation 1: Add Staff Account: CREATE
-- Routine: cashnstore.sp_add_staff_account (procedure)
-- ----------------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE cashnstore.sp_add_staff_account(
    IN    p_actor_id   INT,
    IN    p_username   VARCHAR,
    IN    p_password   VARCHAR,
    IN    p_full_name  VARCHAR,
    IN    p_email      VARCHAR,
    IN    p_contact_no VARCHAR,
    INOUT p_user_id    INT DEFAULT NULL
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public
AS $$
    -- PART: Aredidon | USER_ACCOUNT | CREATE
BEGIN
    IF NOT EXISTS (SELECT 1 FROM user_account ua
                   WHERE ua.user_id = p_actor_id AND ua.role = 'Owner' AND ua.is_active) THEN
        RAISE EXCEPTION 'Access denied: only an active Owner can %', 'add staff accounts'
            USING ERRCODE = '42501';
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
    IF p_email IS NULL OR p_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' THEN
        RAISE EXCEPTION 'A valid e-mail address is required';
    END IF;

    INSERT INTO user_account (username, password_hash, full_name, contact_no, role, email)
    VALUES (trim(p_username), crypt(p_password, gen_salt('bf')), trim(p_full_name),
            NULLIF(trim(p_contact_no), ''), 'Staff', trim(p_email))
    RETURNING user_id INTO p_user_id;

    RAISE NOTICE 'Staff account % created (user_id = %)', trim(p_username), p_user_id;
EXCEPTION
    WHEN unique_violation THEN
        RAISE EXCEPTION 'Username or e-mail already exists: % / %', p_username, p_email;
END;
$$;
COMMENT ON PROCEDURE cashnstore.sp_add_staff_account IS 'James A. Aredidon | USER_ACCOUNT | Operation 1: Add Staff Account (CREATE)';

-- ----------------------------------------------------------------------------------------
-- PART: James A. Aredidon
-- USER_ACCOUNT | Operation 2: View Staff Accounts: READ
-- Routine: cashnstore.fn_view_staff_accounts (function)
-- ----------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION cashnstore.fn_view_staff_accounts(
    p_actor_id  INT,
    p_role      VARCHAR DEFAULT NULL,
    p_is_active BOOLEAN DEFAULT NULL
)
RETURNS TABLE (
    user_id      INT,
    username     VARCHAR(50),
    full_name    VARCHAR(100),
    contact_no   VARCHAR(20),
    role         VARCHAR(20),
    is_active    BOOLEAN,
    date_created TIMESTAMP
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public
AS $$
    -- PART: Aredidon | USER_ACCOUNT | READ
BEGIN
    IF NOT EXISTS (SELECT 1 FROM user_account ua
                   WHERE ua.user_id = p_actor_id AND ua.role = 'Owner' AND ua.is_active) THEN
        RAISE EXCEPTION 'Access denied: only an active Owner can %', 'view staff accounts'
            USING ERRCODE = '42501';
    END IF;
    IF p_role IS NOT NULL AND p_role NOT IN ('Owner', 'Staff') THEN
        RAISE EXCEPTION 'Invalid role filter: % (allowed: Owner, Staff)', p_role;
    END IF;

    RETURN QUERY
    SELECT ua.user_id, ua.username, ua.full_name, ua.contact_no,
           ua.role, ua.is_active, ua.date_created
    FROM user_account ua
    WHERE (p_role IS NULL OR ua.role = p_role)
      AND (p_is_active IS NULL OR ua.is_active = p_is_active)
    ORDER BY ua.full_name;
END;
$$;
COMMENT ON FUNCTION cashnstore.fn_view_staff_accounts IS 'James A. Aredidon | USER_ACCOUNT | Operation 2: View Staff Accounts (READ)';

-- ----------------------------------------------------------------------------------------
-- PART: James A. Aredidon
-- USER_ACCOUNT | Operation 3: Update Staff Role and Contact Information: UPDATE
-- Routine: cashnstore.sp_update_staff_account (procedure)
-- ----------------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE cashnstore.sp_update_staff_account(
    IN p_actor_id   INT,
    IN p_user_id    INT,
    IN p_full_name  VARCHAR DEFAULT NULL,
    IN p_contact_no VARCHAR DEFAULT NULL,
    IN p_role       VARCHAR DEFAULT NULL,
    IN p_is_active  BOOLEAN DEFAULT NULL
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public
AS $$
    -- PART: Aredidon | USER_ACCOUNT | UPDATE
BEGIN
    IF NOT EXISTS (SELECT 1 FROM user_account ua
                   WHERE ua.user_id = p_actor_id AND ua.role = 'Owner' AND ua.is_active) THEN
        RAISE EXCEPTION 'Access denied: only an active Owner can %', 'update staff accounts'
            USING ERRCODE = '42501';
    END IF;
    IF p_role IS NOT NULL AND p_role NOT IN ('Owner', 'Staff') THEN
        RAISE EXCEPTION 'Invalid role: % (allowed: Owner, Staff)', p_role;
    END IF;
    IF p_user_id = p_actor_id
       AND (p_is_active IS FALSE OR (p_role IS NOT NULL AND p_role <> 'Owner')) THEN
        RAISE EXCEPTION 'You cannot deactivate or demote your own account';
    END IF;

    UPDATE user_account
    SET full_name  = COALESCE(NULLIF(trim(p_full_name), ''), full_name),
        contact_no = COALESCE(NULLIF(trim(p_contact_no), ''), contact_no),
        role       = COALESCE(p_role, role),
        is_active  = COALESCE(p_is_active, is_active)
    WHERE user_id = p_user_id;

    IF NOT FOUND THEN

        RAISE EXCEPTION 'User account % not found', p_user_id USING ERRCODE = 'P0002';
    END IF;

    RAISE NOTICE 'User account % updated', p_user_id;
END;
$$;
COMMENT ON PROCEDURE cashnstore.sp_update_staff_account IS 'James A. Aredidon | USER_ACCOUNT | Operation 3: Update Staff Role and Contact Information (UPDATE)';

-- ----------------------------------------------------------------------------------------
-- PART: James A. Aredidon
-- USER_ACCOUNT | Operation 4: Delete Unused Staff Account: DELETE
-- Routine: cashnstore.sp_delete_staff_account (procedure)
-- ----------------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE cashnstore.sp_delete_staff_account(
    IN p_actor_id INT,
    IN p_user_id  INT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public
AS $$
    -- PART: Aredidon | USER_ACCOUNT | DELETE
BEGIN
    IF NOT EXISTS (SELECT 1 FROM user_account ua
                   WHERE ua.user_id = p_actor_id AND ua.role = 'Owner' AND ua.is_active) THEN
        RAISE EXCEPTION 'Access denied: only an active Owner can %', 'delete staff accounts'
            USING ERRCODE = '42501';
    END IF;
    IF p_user_id = p_actor_id THEN
        RAISE EXCEPTION 'You cannot delete your own account';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM user_account ua WHERE ua.user_id = p_user_id) THEN
        RAISE EXCEPTION 'User account % not found', p_user_id USING ERRCODE = 'P0002';
    END IF;
    IF EXISTS (SELECT 1 FROM sale s WHERE s.user_id = p_user_id)
       OR EXISTS (SELECT 1 FROM gcash_txn g WHERE g.user_id = p_user_id) THEN
        RAISE EXCEPTION 'Account % already has sale / GCash records and cannot be deleted. Deactivate it instead (sp_update_staff_account).', p_user_id;
    END IF;

    DELETE FROM user_otps WHERE user_id = p_user_id;
    DELETE FROM user_account WHERE user_id = p_user_id;

    RAISE NOTICE 'User account % deleted', p_user_id;
END;
$$;
COMMENT ON PROCEDURE cashnstore.sp_delete_staff_account IS 'James A. Aredidon | USER_ACCOUNT | Operation 4: Delete Unused Staff Account (DELETE)';

-- ----------------------------------------------------------------------------------------
-- PART: James A. Aredidon
-- PRODUCT | Operation 5: Add New Product: CREATE
-- Routine: cashnstore.sp_add_product (procedure)
-- ----------------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE cashnstore.sp_add_product(
    IN    p_product_name   VARCHAR,
    IN    p_unit_price     NUMERIC,
    IN    p_stock_quantity INT DEFAULT 0,
    IN    p_min_threshold  INT DEFAULT 5,
    INOUT p_product_id     INT DEFAULT NULL
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public
AS $$
    -- PART: Aredidon | PRODUCT | CREATE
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
    IF EXISTS (SELECT 1 FROM product p WHERE lower(p.product_name) = lower(trim(p_product_name))) THEN
        RAISE EXCEPTION 'Product "%" already exists', trim(p_product_name);
    END IF;

    INSERT INTO product (product_name, unit_price, stock_quantity, min_threshold)
    VALUES (trim(p_product_name), p_unit_price,
            COALESCE(p_stock_quantity, 0), COALESCE(p_min_threshold, 5))
    RETURNING product_id INTO p_product_id;

    RAISE NOTICE 'Product % added (product_id = %)', trim(p_product_name), p_product_id;
END;

$$;
COMMENT ON PROCEDURE cashnstore.sp_add_product IS 'James A. Aredidon | PRODUCT | Operation 5: Add New Product (CREATE)';

-- ----------------------------------------------------------------------------------------
-- PART: James A. Aredidon
-- PRODUCT | Operation 6: Search and View Products: READ
-- Routine: cashnstore.fn_search_products (function)
-- ----------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION cashnstore.fn_search_products(
    p_search VARCHAR DEFAULT NULL
)
RETURNS TABLE (
    product_id     INT,
    product_name   VARCHAR(100),
    unit_price     NUMERIC(10,2),
    stock_quantity INT,
    min_threshold  INT,
    low_stock      BOOLEAN
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public
AS $$
    -- PART: Aredidon | PRODUCT | READ
BEGIN
    RETURN QUERY
    SELECT p.product_id, p.product_name, p.unit_price, p.stock_quantity, p.min_threshold,
           (p.stock_quantity <= p.min_threshold) AS low_stock
    FROM product p
    WHERE p_search IS NULL
       OR trim(p_search) = ''
       OR p.product_name ILIKE '%' || trim(p_search) || '%'
    ORDER BY p.product_name;
END;
$$;
COMMENT ON FUNCTION cashnstore.fn_search_products IS 'James A. Aredidon | PRODUCT | Operation 6: Search and View Products (READ)';

-- ----------------------------------------------------------------------------------------
-- PART: James A. Aredidon
-- PRODUCT | Operation 7: Update Product Price and Stock (Restock): UPDATE
-- Routine: cashnstore.sp_update_product (procedure)
-- ----------------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE cashnstore.sp_update_product(
    IN    p_product_id       INT,
    IN    p_product_name     VARCHAR DEFAULT NULL,
    IN    p_unit_price       NUMERIC DEFAULT NULL,
    IN    p_stock_quantity   INT     DEFAULT NULL,
    IN    p_min_threshold    INT     DEFAULT NULL,
    INOUT p_alerts_resolved  INT     DEFAULT 0
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public
AS $$
    -- PART: Aredidon | PRODUCT | UPDATE
DECLARE
    v_now   TIME := COALESCE(NULLIF(current_setting('app.demo_time', true), ''),
                             to_char(localtime, 'HH24:MI'))::time;
    v_stock INT;
    v_min   INT;
BEGIN
    p_alerts_resolved := 0;

    IF v_now NOT BETWEEN TIME '06:00' AND TIME '22:00' THEN
        RAISE EXCEPTION 'Product updates are only allowed between 06:00 and 22:00 (current time: %)', v_now;
    END IF;
    IF p_unit_price IS NOT NULL AND p_unit_price < 0 THEN
        RAISE EXCEPTION 'Unit price must be zero or higher';
    END IF;
    IF p_stock_quantity IS NOT NULL AND p_stock_quantity < 0 THEN
        RAISE EXCEPTION 'Stock quantity must be zero or higher';
    END IF;
    IF p_min_threshold IS NOT NULL AND p_min_threshold < 0 THEN
        RAISE EXCEPTION 'Minimum threshold must be zero or higher';
    END IF;

    IF NULLIF(trim(p_product_name), '') IS NOT NULL
       AND EXISTS (SELECT 1 FROM product p
                   WHERE lower(p.product_name) = lower(trim(p_product_name))
                     AND p.product_id <> p_product_id) THEN
        RAISE EXCEPTION 'Another product named "%" already exists', trim(p_product_name);
    END IF;

    UPDATE product
    SET product_name   = COALESCE(NULLIF(trim(p_product_name), ''), product_name),
        unit_price     = COALESCE(p_unit_price, unit_price),
        stock_quantity = COALESCE(p_stock_quantity, stock_quantity),
        min_threshold  = COALESCE(p_min_threshold, min_threshold)
    WHERE product_id = p_product_id
    RETURNING stock_quantity, min_threshold INTO v_stock, v_min;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Product % not found', p_product_id USING ERRCODE = 'P0002';
    END IF;

    IF v_stock > v_min THEN
        UPDATE inventory_alert
        SET status = 'RESOLVED'
        WHERE product_id = p_product_id AND status = 'OPEN';
        GET DIAGNOSTICS p_alerts_resolved = ROW_COUNT;
    END IF;

    RAISE NOTICE 'Product % updated (stock = %, alerts resolved = %)', p_product_id, v_stock, p_alerts_resolved;
END;
$$;
COMMENT ON PROCEDURE cashnstore.sp_update_product IS 'James A. Aredidon | PRODUCT | Operation 7: Update Product Price and Stock (Restock) (UPDATE)';

-- ----------------------------------------------------------------------------------------
-- PART: James A. Aredidon
-- PRODUCT | Operation 8: Delete Product: DELETE
-- Routine: cashnstore.sp_delete_product (procedure)
-- KNOWN ISSUE: also deletes OPEN inventory alerts.
-- ----------------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE cashnstore.sp_delete_product(
    IN p_actor_id   INT,
    IN p_product_id INT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cashnstore, public
AS $$
    -- PART: Aredidon | PRODUCT | DELETE
BEGIN
    IF NOT EXISTS (SELECT 1 FROM user_account ua
                   WHERE ua.user_id = p_actor_id AND ua.role = 'Owner' AND ua.is_active) THEN
        RAISE EXCEPTION 'Access denied: only an active Owner can %', 'delete products'
            USING ERRCODE = '42501';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM product p WHERE p.product_id = p_product_id) THEN
        RAISE EXCEPTION 'Product % not found', p_product_id USING ERRCODE = 'P0002';
    END IF;
    IF EXISTS (SELECT 1 FROM sale_item si WHERE si.product_id = p_product_id) THEN
        RAISE EXCEPTION 'Product % already appears in sale_item and cannot be deleted. Set its stock to 0 with sp_update_product instead.', p_product_id;
    END IF;

    DELETE FROM inventory_alert WHERE product_id = p_product_id;
    DELETE FROM product WHERE product_id = p_product_id;

    RAISE NOTICE 'Product % deleted', p_product_id;
END;
$$;
COMMENT ON PROCEDURE cashnstore.sp_delete_product IS 'James A. Aredidon | PRODUCT | Operation 8: Delete Product (DELETE)';

RESET search_path;
