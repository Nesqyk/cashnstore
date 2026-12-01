-- ========================================================================================
-- SECURITY AND ENCAPSULATION: run LAST, after every member's routines exist.
-- KNOWN ISSUES (see the reviewed documents): the app role may still call register_user with role
-- 'Owner'; cashnstore_staff_grp keeps its direct table access.
-- ========================================================================================

-- ----------------------------------------------------------------------------------------
-- PART: James A. Aredidon | Security and Encapsulation: user_account and product
-- ----------------------------------------------------------------------------------------
-- 1) Sign In / Sign Up must keep working after the table lockdown
ALTER FUNCTION cashnstore.authenticate_user(VARCHAR, VARCHAR)
    SECURITY DEFINER SET search_path = cashnstore, public;
ALTER FUNCTION cashnstore.register_user(VARCHAR, VARCHAR, VARCHAR, VARCHAR, VARCHAR)
    SECURITY DEFINER SET search_path = cashnstore, public;

-- 2) Remove default EXECUTE from PUBLIC
REVOKE EXECUTE ON ROUTINE
    cashnstore.sp_add_staff_account(INT, VARCHAR, VARCHAR, VARCHAR, VARCHAR, VARCHAR, INT),
    cashnstore.fn_view_staff_accounts(INT, VARCHAR, BOOLEAN),
    cashnstore.sp_update_staff_account(INT, INT, VARCHAR, VARCHAR, VARCHAR, BOOLEAN),
    cashnstore.sp_delete_staff_account(INT, INT),
    cashnstore.sp_add_product(VARCHAR, NUMERIC, INT, INT, INT),
    cashnstore.fn_search_products(VARCHAR),
    cashnstore.sp_update_product(INT, VARCHAR, NUMERIC, INT, INT, INT),
    cashnstore.sp_delete_product(INT, INT),
    cashnstore.authenticate_user(VARCHAR, VARCHAR),
    cashnstore.register_user(VARCHAR, VARCHAR, VARCHAR, VARCHAR, VARCHAR)
FROM PUBLIC;

-- 3) Grant EXECUTE only to the roles that need it
GRANT EXECUTE ON ROUTINE
    cashnstore.sp_add_staff_account(INT, VARCHAR, VARCHAR, VARCHAR, VARCHAR, VARCHAR, INT),
    cashnstore.fn_view_staff_accounts(INT, VARCHAR, BOOLEAN),
    cashnstore.sp_update_staff_account(INT, INT, VARCHAR, VARCHAR, VARCHAR, BOOLEAN),
    cashnstore.sp_delete_staff_account(INT, INT),
    cashnstore.sp_delete_product(INT, INT)
TO cashnstore_app, cashnstore_owner_grp;

GRANT EXECUTE ON ROUTINE
    cashnstore.sp_add_product(VARCHAR, NUMERIC, INT, INT, INT),
    cashnstore.fn_search_products(VARCHAR),
    cashnstore.sp_update_product(INT, VARCHAR, NUMERIC, INT, INT, INT)
TO cashnstore_app, cashnstore_owner_grp, cashnstore_staff_grp;

GRANT EXECUTE ON ROUTINE
    cashnstore.authenticate_user(VARCHAR, VARCHAR),
    cashnstore.register_user(VARCHAR, VARCHAR, VARCHAR, VARCHAR, VARCHAR)
TO cashnstore_app;

-- 4) Table lockdown: the app role can no longer touch these tables directly
REVOKE SELECT, INSERT, UPDATE ON cashnstore.user_account FROM cashnstore_app;
REVOKE SELECT, INSERT, UPDATE ON cashnstore.product      FROM cashnstore_app;

-- ----------------------------------------------------------------------------------------
-- PART: Kirsten Iana Catat | Security and Encapsulation: sale and sale_item
-- ----------------------------------------------------------------------------------------
REVOKE EXECUTE ON ROUTINE
    cashnstore.sp_create_sale(INT, INT),
    cashnstore.fn_view_sales(DATE, DATE, INT),
    cashnstore.sp_recalculate_sale_total(INT, NUMERIC),
    cashnstore.sp_void_sale(INT, INT),
    cashnstore.sp_add_sale_item(INT, INT, INT, INT),
    cashnstore.fn_view_sale_items(INT),
    cashnstore.sp_update_sale_item_qty(INT, INT, NUMERIC),
    cashnstore.sp_remove_sale_item(INT, NUMERIC)
FROM PUBLIC;

GRANT EXECUTE ON ROUTINE
    cashnstore.sp_create_sale(INT, INT),
    cashnstore.fn_view_sales(DATE, DATE, INT),
    cashnstore.sp_recalculate_sale_total(INT, NUMERIC),
    cashnstore.sp_add_sale_item(INT, INT, INT, INT),
    cashnstore.fn_view_sale_items(INT),
    cashnstore.sp_update_sale_item_qty(INT, INT, NUMERIC),
    cashnstore.sp_remove_sale_item(INT, NUMERIC)
TO cashnstore_app, cashnstore_owner_grp, cashnstore_staff_grp;

GRANT EXECUTE ON ROUTINE cashnstore.sp_void_sale(INT, INT)
TO cashnstore_app, cashnstore_owner_grp;

REVOKE SELECT, INSERT, UPDATE ON cashnstore.sale      FROM cashnstore_app;
REVOKE SELECT, INSERT, UPDATE ON cashnstore.sale_item FROM cashnstore_app;

-- ----------------------------------------------------------------------------------------
-- PART: Tyrone Tabornal | Security and Encapsulation: gcash tables
-- ----------------------------------------------------------------------------------------
-- ADDED: his setup revokes only from PUBLIC, which leaves the earlier grants to cashnstore_app in place.
REVOKE SELECT, INSERT, UPDATE ON cashnstore.gcash_txn, cashnstore.cash_in_txn, cashnstore.cash_out_txn FROM cashnstore_app;

-- ----------------------------------------------------------------------------------------
-- PART: Mary Angel Kate Sasutil | Security and Encapsulation: inventory_alert
-- ----------------------------------------------------------------------------------------
REVOKE EXECUTE ON ROUTINE
    cashnstore.sp_raise_inventory_alert(INT, INT),
    cashnstore.fn_view_inventory_alerts(VARCHAR),
    cashnstore.sp_resolve_inventory_alert(INT, BOOLEAN),
    cashnstore.sp_delete_inventory_alert(INT, INT)
FROM PUBLIC;

GRANT EXECUTE ON ROUTINE
    cashnstore.sp_raise_inventory_alert(INT, INT),
    cashnstore.fn_view_inventory_alerts(VARCHAR),
    cashnstore.sp_resolve_inventory_alert(INT, BOOLEAN)
TO cashnstore_app, cashnstore_owner_grp, cashnstore_staff_grp;

GRANT EXECUTE ON ROUTINE cashnstore.sp_delete_inventory_alert(INT, INT)
TO cashnstore_app, cashnstore_owner_grp;

REVOKE SELECT, INSERT, UPDATE ON cashnstore.inventory_alert FROM cashnstore_app;
