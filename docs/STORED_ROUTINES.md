# Stored routines: where to find your part

CashNStore, Group 7, PC318 Database Management Systems.

## Read this first

The database has two schemas:

| Schema | What it holds | Does the web app use it? |
| --- | --- | --- |
| `cashnstore` | The class tables and **every member's routines, as written for the activity** | No |
| `public` | The app's own tables, plus an **app version of Sasutil's four routines** | Yes |

The app runs on its own SQL in `public`. The only member routines it calls are the app versions of Sasutil's four.

## Find your part

| Member | Tables | SQL file |
| --- | --- | --- |
| James A. Aredidon | `user_account`, `product` | [`db/class/10_aredidon.sql`](../db/class/10_aredidon.sql) |
| Kirsten Iana Catat | `sale`, `sale_item` | [`db/class/20_catat.sql`](../db/class/20_catat.sql) |
| Tyrone Tabornal | `gcash_txn`, `cash_in_txn`, `cash_out_txn` | [`db/class/30_tabornal.sql`](../db/class/30_tabornal.sql) |
| Mary Angel Kate Sasutil | `inventory_alert` | [`db/class/40_sasutil.sql`](../db/class/40_sasutil.sql), app version [`db/05_inventory_alerts.sql`](../db/05_inventory_alerts.sql) |

Quick ways to find it:

- **In the code:** search the project for your surname.
- **In SQL:** each routine starts with `-- PART: Surname | TABLE | TYPE`.
- **In pgAdmin:** see the next section.

## See it in pgAdmin

1. Open the `cashnstore` **database**.
2. Open **Schemas**, then the `cashnstore` **schema** (use `public` for the app versions).
3. Look under **both** nodes: **Functions** (names start with `fn_`) **and** **Procedures** (names start with `sp_`). They are listed separately. Under `public` → Functions, `fn_view_inventory_alerts` is the only member routine; the other three app alert routines are under Procedures.
4. Click a routine. Its **Comment** (Properties tab) gives the member, table and operation. Its code (SQL tab) has the `-- PART:` line.

If you do not see them, right-click **Schemas** and choose **Refresh**.

To list every routine and supporting function with its owner in one place, run this in the Query Tool:

```sql
SELECT n.nspname AS schema,
       p.proname AS routine,
       CASE p.prokind WHEN 'p' THEN 'procedure' ELSE 'function' END AS kind,
       obj_description(p.oid, 'pg_proc') AS owner_and_operation
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname IN ('cashnstore', 'public')
  AND NOT EXISTS (SELECT 1 FROM pg_depend d          -- skip functions that come with extensions
                  WHERE d.classid = 'pg_proc'::regclass AND d.objid = p.oid AND d.deptype = 'e')
ORDER BY owner_and_operation, n.nspname, routine;
```

To see one routine's code:

```sql
SELECT pg_get_functiondef('cashnstore.sp_create_sale'::regproc);
```

Tables have no owner comments in the database. pgAdmin shows the code **inside** a routine and its Comment. The longer header comments above each routine, and `KNOWN ISSUE` notes, are only in the SQL files. PostgreSQL also reformats the first lines (`CREATE OR REPLACE ...`).

## Every routine and its place in the app

In the "App" column, **not called** means the app does the same kind of job with its own SQL. Endpoints are in `server/routes/`, and each has a label comment above it.

### James A. Aredidon (`10_aredidon.sql`)

| Routine | Operation | App |
| --- | --- | --- |
| `sp_add_staff_account` | CREATE staff account | Not called. `staff.js`: `POST /` |
| `fn_view_staff_accounts` | READ staff accounts | Not called. `staff.js`: `GET /` |
| `sp_update_staff_account` | UPDATE staff account | Not called. `staff.js`: `PUT /:id` |
| `sp_delete_staff_account` | DELETE unused staff account | The app has no matching endpoint |
| `sp_add_product` | CREATE product | Not called. `products.js`: `POST /` |
| `fn_search_products` | READ products | Not called. `products.js`: `GET /`, `GET /pos` |
| `sp_update_product` | UPDATE price and stock | Not called. `products.js`: `PUT /:id`, `POST /:id/adjust`, `POST /:id/restock` |
| `sp_delete_product` | DELETE product | The app has no matching endpoint. Archive only hides a product |

### Kirsten Iana Catat (`20_catat.sql`)

| Routine | Operation | App |
| --- | --- | --- |
| `sp_create_sale` | CREATE sale | Not called. `pos.js`: `POST /checkout` |
| `fn_view_sales` | READ sales history | Not called. `sales.js`: `GET /` |
| `sp_recalculate_sale_total` | UPDATE sale total | The app has no matching endpoint. Checkout works out the total once |
| `sp_void_sale` | DELETE (void) sale | The app has no matching endpoint. Refund keeps the sale |
| `sp_add_sale_item` | CREATE sale item | Not called. `pos.js`: `POST /checkout` |
| `fn_view_sale_items` | READ receipt items | Not called. `sales.js`: `GET /:id` |
| `sp_update_sale_item_qty` | UPDATE item quantity | The app has no matching endpoint |
| `sp_remove_sale_item` | DELETE sale item | The app has no matching endpoint |

### Tyrone Tabornal (`30_tabornal.sql`)

| Routine | Operation | App |
| --- | --- | --- |
| `sp_record_cash_in` | CREATE cash in | Not called. `gcash.js`: `POST /` |
| `sp_record_cash_out` | CREATE cash out | Not called. `gcash.js`: `POST /` |
| `fn_get_gcash_history` | READ history | Not called. `gcash.js`: `GET /` |
| `sp_update_gcash_txn` | UPDATE transaction | The app has no matching endpoint |
| `sp_delete_gcash_txn` | DELETE transaction | The app has no matching endpoint |
| `fn_is_active_owner` | Helper for the delete routine | Not called |

### Mary Angel Kate Sasutil (`40_sasutil.sql`)

| Routine | Operation | App (calls the version in `05_inventory_alerts.sql`) |
| --- | --- | --- |
| `sp_raise_inventory_alert` | CREATE alert | **Called.** `inventory.js`: `POST /alert-records` |
| `fn_view_inventory_alerts` | READ alerts | **Called.** `inventory.js`: `GET /alert-records` |
| `sp_resolve_inventory_alert` | UPDATE alert | **Called.** `inventory.js`: `POST /alert-records/:id/resolve` |
| `sp_delete_inventory_alert` | DELETE alert | **Called.** `inventory.js`: `DELETE /alert-records/:id` |

In the running app these are on the **Inventory** screen, under **Stock alerts**.

### How the app version differs from the class version

- It uses the app's tables: `products` (`name`, `stock_qty`, `reorder_level`) and `users` with `roles`.
- Names and times use the app's column types.
- Raising an alert locks the product, and the database allows only one OPEN alert per product.
- Resolving locks both the alert and its product.
- Alerts are removed if their product is removed, and there is no check that the alert date is not in the future.
- The app server allows only the Owner to force-resolve. The routine itself does not check this.

## Supporting functions

These also have an owner in the database, but **none of them is a submitted Stored Routine**. Owners were assigned by subject; the activity documents do not assign them. Their Comment says `supporting function`.

| Owner | App (schema `public`, [`db/03_functions.sql`](../db/03_functions.sql)) | Security (schema `cashnstore`, [`db/class/01_security_base.sql`](../db/class/01_security_base.sql)) |
| --- | --- | --- |
| James A. Aredidon | `analytics_products`, `analytics_staff`, `analytics_inventory`, `report_inventory` | `register_user`, `authenticate_user`, `generate_otp`, `verify_otp`, `audit_changes` |
| Kirsten Iana Catat | `analytics_sales_today`, `report_sales`, `sales_in` | |
| Tyrone Tabornal | `analytics_gcash`, `report_gcash`, `gcash_float` | |
| Shared (Group 7) | `dashboard_owner`, `dashboard_cashier`, `analytics_overview`, `report_overview`, `drawer_cash`, `store_tz`, `store_today`, `pct_change`, `period_range` | |

Sasutil has no supporting functions. The web app uses the functions in the app column, either directly or through other database functions (`pct_change` and `sales_in` are only used that way). It does not call the security ones.

Functions that come with the `pgcrypto` extension (for example `crypt`, `gen_salt`) have no owner label.

## Files that come before the routines

| File | What it is |
| --- | --- |
| `db/class/00_tables.sql` | Class tables from the Data Definition Language activity |
| `db/class/01_security_base.sql` | Database Security activity: sign up, sign in, one-time passwords, roles, row-level security |
| `db/class/90_security_encapsulation.sql` | Each member's permission lockdown, run last |

## Install or reinstall

The app's supporting functions are in `db/03_functions.sql`; run it in the Query Tool to reinstall them (safe to re-run).

```bash
npm run db:routines   # the cashnstore schema (all of db/class/), safe to re-run
```

For the app versions, open `db/05_inventory_alerts.sql` in pgAdmin's Query Tool and run it. It is safe to re-run. `npm run db:init` includes it for a new database.

`npm run db:reset` clears only `public`; the `cashnstore` schema stays.

If you edit a routine, change it in the SQL file and install again, so the file and the database stay the same.

## Changes from the submitted documents

- Every routine and supporting function has an added `-- PART:` line inside it, plus a Comment. The logic is unchanged by these.
- **Tabornal:** schema `public` was changed to `cashnstore`, the two test accounts were left out, and a `REVOKE` was added so the app role cannot read the GCash tables directly.
- **Aredidon:** two error messages that the PDF split over two lines were joined.
- **Security setup:** `cashnstore_app` is created, the three login roles are left out, and the command that restricts schema `public` is left out.

## Known problems (not fixed)

| Part | Problem |
| --- | --- |
| Aredidon / security | A deactivated account can still sign in |
| Aredidon / security | `cashnstore_app` can create an Owner through `register_user` |
| Security (group) | The Staff database group can edit tables directly, including making itself Owner |
| Aredidon | `sp_delete_product` also deletes open alerts |
| Catat | Stock can change outside the 06:00-22:00 rule |
| Catat | Staff database users can empty a sale with `sp_remove_sale_item` |
| Catat | No script creates the audit trigger `trg_audit_sale` that the description mentions |
| Tabornal | The history routine has no totals, although the CRUD Mapping promises them |
| Sasutil (class version) | Only the alert row is locked on resolve, and `p_force` has no Owner check |

## Trying the routines

The `cashnstore` tables start almost empty: only the demo accounts `ekeating` and `cashier01` are added. Some test blocks in the documents need sample products first.
