# Stored routines: where to find your part

CashNStore, Group 7, PC318 Database Management Systems.

**Your own page:** [Aredidon](members/aredidon.md) · [Catat](members/catat.md) · [Tabornal](members/tabornal.md) · [Sasutil](members/sasutil.md)

**Jump to:** [Find your part](#find-your-part) · [Backend map](#backend-map) · [pgAdmin](#see-it-in-pgadmin) · [Showing it to your professor](#showing-it-to-your-professor) · [App vs class version](#how-the-app-version-differs-from-the-class-version) · [Known problems](#known-problems-in-the-class-schema)

## Read this first

**The web app calls every member's routines.** Each routine exists in two places:

| Schema | What it holds | Does the web app call it? |
| --- | --- | --- |
| `public` | **App versions**: same names, working on the app's tables | **Yes** |
| `cashnstore` | **Class versions**: as written for the activity, on the class tables | No |

The app version is an adapted copy, not the exact SQL you submitted. [The differences are listed below.](#how-the-app-version-differs-from-the-class-version) Say so if you are asked.

## Find your part

| Member | Tables | App version | Class version |
| --- | --- | --- | --- |
| James A. Aredidon | `user_account`, `product` | [06_aredidon_routines.sql](../db/06_aredidon_routines.sql) | [10_aredidon.sql](../db/class/10_aredidon.sql) |
| Kirsten Iana Catat | `sale`, `sale_item` | [07_catat_routines.sql](../db/07_catat_routines.sql) | [20_catat.sql](../db/class/20_catat.sql) |
| Tyrone Tabornal | `gcash_txn` and subtypes | [08_tabornal_routines.sql](../db/08_tabornal_routines.sql) | [30_tabornal.sql](../db/class/30_tabornal.sql) |
| Mary Angel Kate Sasutil | `inventory_alert` | [05_inventory_alerts.sql](../db/05_inventory_alerts.sql) | [40_sasutil.sql](../db/class/40_sasutil.sql) |

In the code, search for your surname. In SQL, each routine starts with `-- PART: Surname | TABLE | TYPE`.

## Backend map

Click a link to jump to that line on GitHub. Line numbers were taken from the code when this was written; if a file changes, search for the routine name.

### James A. Aredidon

| Routine | Definition: app · class | Backend endpoint | Line that calls it | Screen |
| --- | --- | --- | --- | --- |
| `sp_add_staff_account` | [`06_aredidon_routines.sql:9`](../db/06_aredidon_routines.sql#L9) · [`10_aredidon.sql:12`](../db/class/10_aredidon.sql#L12) | `POST /api/staff` [`staff.js:66`](../server/routes/staff.js#L66) | [`staff.js:83`](../server/routes/staff.js#L83) | [`staff.js:97`](../public/js/views/staff.js#L97) |
| `fn_view_staff_accounts` | [`06_aredidon_routines.sql:59`](../db/06_aredidon_routines.sql#L59) · [`10_aredidon.sql:63`](../db/class/10_aredidon.sql#L63) | `GET /api/staff` [`staff.js:40`](../server/routes/staff.js#L40)<br>`GET /api/staff/:id` [`staff.js:58`](../server/routes/staff.js#L58) | [`staff.js:31`](../server/routes/staff.js#L31) | [`staff.js:35`](../public/js/views/staff.js#L35) |
| `sp_update_staff_account` | [`06_aredidon_routines.sql:88`](../db/06_aredidon_routines.sql#L88) · [`10_aredidon.sql:108`](../db/class/10_aredidon.sql#L108) | `PUT /api/staff/:id` [`staff.js:107`](../server/routes/staff.js#L107) | [`staff.js:122`](../server/routes/staff.js#L122) | [`staff.js:97`](../public/js/views/staff.js#L97) |
| `sp_delete_staff_account` | [`06_aredidon_routines.sql:135`](../db/06_aredidon_routines.sql#L135) · [`10_aredidon.sql:157`](../db/class/10_aredidon.sql#L157) | `DELETE /api/staff/:id` [`staff.js:137`](../server/routes/staff.js#L137) | [`staff.js:142`](../server/routes/staff.js#L142) | [`staff.js:134`](../public/js/views/staff.js#L134) |
| `sp_add_product` | [`06_aredidon_routines.sql:164`](../db/06_aredidon_routines.sql#L164) · [`10_aredidon.sql:196`](../db/class/10_aredidon.sql#L196) | `POST /api/products` [`products.js:122`](../server/routes/products.js#L122) | [`products.js:127`](../server/routes/products.js#L127) | [`products.js:144`](../public/js/views/products.js#L144) |
| `fn_search_products` | [`06_aredidon_routines.sql:210`](../db/06_aredidon_routines.sql#L210) · [`10_aredidon.sql:238`](../db/class/10_aredidon.sql#L238) | `GET /api/products` [`products.js:37`](../server/routes/products.js#L37)<br>`GET /api/products/pos` [`products.js:71`](../server/routes/products.js#L71) | [`products.js:41`](../server/routes/products.js#L41)<br>[`products.js:75`](../server/routes/products.js#L75) | [`products.js:48`](../public/js/views/products.js#L48)<br>[`pos.js:14`](../public/js/views/pos.js#L14) |
| `sp_update_product` | [`06_aredidon_routines.sql:231`](../db/06_aredidon_routines.sql#L231) · [`10_aredidon.sql:272`](../db/class/10_aredidon.sql#L272) | `PUT /api/products/:id` [`products.js:143`](../server/routes/products.js#L143)<br>`POST .../adjust` [`products.js:174`](../server/routes/products.js#L174)<br>`POST .../restock` [`products.js:205`](../server/routes/products.js#L205) | [`products.js:148`](../server/routes/products.js#L148)<br>[`products.js:183`](../server/routes/products.js#L183)<br>[`products.js:222`](../server/routes/products.js#L222) | [`products.js:144`](../public/js/views/products.js#L144)<br>[`products.js:214`](../public/js/views/products.js#L214)<br>[`products.js:250`](../public/js/views/products.js#L250) |
| `sp_delete_product` | [`06_aredidon_routines.sql:303`](../db/06_aredidon_routines.sql#L303) · [`10_aredidon.sql:343`](../db/class/10_aredidon.sql#L343) | `DELETE /api/products/:id` [`products.js:193`](../server/routes/products.js#L193) | [`products.js:196`](../server/routes/products.js#L196) | [`products.js:178`](../public/js/views/products.js#L178) |

### Kirsten Iana Catat

| Routine | Definition: app · class | Backend endpoint | Line that calls it | Screen |
| --- | --- | --- | --- | --- |
| `sp_create_sale` | [`07_catat_routines.sql:9`](../db/07_catat_routines.sql#L9) · [`20_catat.sql:12`](../db/class/20_catat.sql#L12) | `POST /api/pos/checkout` [`pos.js:26`](../server/routes/pos.js#L26) | [`pos.js:86`](../server/routes/pos.js#L86) | [`pos.js:144`](../public/js/views/pos.js#L144) |
| `fn_view_sales` | [`07_catat_routines.sql:32`](../db/07_catat_routines.sql#L32) · [`20_catat.sql:40`](../db/class/20_catat.sql#L40) | `GET /api/sales` [`sales.js:41`](../server/routes/sales.js#L41)<br>`GET .../export.csv` [`sales.js:69`](../server/routes/sales.js#L69) | [`sales.js:25`](../server/routes/sales.js#L25) | [`sales.js:47`](../public/js/views/sales.js#L47) |
| `sp_recalculate_sale_total` | [`07_catat_routines.sql:62`](../db/07_catat_routines.sql#L62) · [`20_catat.sql:81`](../db/class/20_catat.sql#L81) | Runs inside checkout, change and remove | [`07_catat_routines.sql:188`](../db/07_catat_routines.sql#L188) (inside `sp_add_sale_item`)<br>[`07_catat_routines.sql:263`](../db/07_catat_routines.sql#L263) (inside `sp_update_sale_item_qty`)<br>[`07_catat_routines.sql:303`](../db/07_catat_routines.sql#L303) (inside `sp_remove_sale_item`) | — |
| `sp_void_sale` | [`07_catat_routines.sql:96`](../db/07_catat_routines.sql#L96) · [`20_catat.sql:110`](../db/class/20_catat.sql#L110) | `POST /api/sales/:id/void` [`sales.js:106`](../server/routes/sales.js#L106) | [`sales.js:111`](../server/routes/sales.js#L111) | [`sales.js:142`](../public/js/views/sales.js#L142) |
| `sp_add_sale_item` | [`07_catat_routines.sql:135`](../db/07_catat_routines.sql#L135) · [`20_catat.sql:153`](../db/class/20_catat.sql#L153) | `POST /api/pos/checkout` [`pos.js:26`](../server/routes/pos.js#L26) | [`pos.js:89`](../server/routes/pos.js#L89) | [`pos.js:144`](../public/js/views/pos.js#L144) |
| `fn_view_sale_items` | [`07_catat_routines.sql:192`](../db/07_catat_routines.sql#L192) · [`20_catat.sql:220`](../db/class/20_catat.sql#L220) | `GET /api/sales/:id` [`sales.js:81`](../server/routes/sales.js#L81) | [`receipt.js:23`](../server/lib/receipt.js#L23) | [`sales.js:75`](../public/js/views/sales.js#L75) |
| `sp_update_sale_item_qty` | [`07_catat_routines.sql:214`](../db/07_catat_routines.sql#L214) · [`20_catat.sql:257`](../db/class/20_catat.sql#L257) | `PUT /api/sales/:id/items/:itemId` [`sales.js:119`](../server/routes/sales.js#L119) | [`sales.js:125`](../server/routes/sales.js#L125) | [`sales.js:118`](../public/js/views/sales.js#L118) |
| `sp_remove_sale_item` | [`07_catat_routines.sql:271`](../db/07_catat_routines.sql#L271) · [`20_catat.sql:326`](../db/class/20_catat.sql#L326) | `DELETE /api/sales/:id/items/:itemId` [`sales.js:133`](../server/routes/sales.js#L133) | [`sales.js:138`](../server/routes/sales.js#L138) | [`sales.js:126`](../public/js/views/sales.js#L126) |

### Tyrone Tabornal

| Routine | Definition: app · class | Backend endpoint | Line that calls it | Screen |
| --- | --- | --- | --- | --- |
| `sp_record_cash_in` | [`08_tabornal_routines.sql:16`](../db/08_tabornal_routines.sql#L16) · [`30_tabornal.sql:38`](../db/class/30_tabornal.sql#L38) | `POST /api/gcash` [`gcash.js:109`](../server/routes/gcash.js#L109) | [`gcash.js:134`](../server/routes/gcash.js#L134) | [`gcash.js:109`](../public/js/views/gcash.js#L109) |
| `sp_record_cash_out` | [`08_tabornal_routines.sql:52`](../db/08_tabornal_routines.sql#L52) · [`30_tabornal.sql:89`](../db/class/30_tabornal.sql#L89) | `POST /api/gcash` [`gcash.js:109`](../server/routes/gcash.js#L109) | [`gcash.js:135`](../server/routes/gcash.js#L135) | [`gcash.js:109`](../public/js/views/gcash.js#L109) |
| `fn_get_gcash_history` | [`08_tabornal_routines.sql:89`](../db/08_tabornal_routines.sql#L89) · [`30_tabornal.sql:141`](../db/class/30_tabornal.sql#L141) | `GET /api/gcash` [`gcash.js:47`](../server/routes/gcash.js#L47) | [`gcash.js:59`](../server/routes/gcash.js#L59) | [`gcash.js:41`](../public/js/views/gcash.js#L41) |
| `sp_update_gcash_txn` | [`08_tabornal_routines.sql:121`](../db/08_tabornal_routines.sql#L121) · [`30_tabornal.sql:199`](../db/class/30_tabornal.sql#L199) | `PUT /api/gcash/:id` [`gcash.js:146`](../server/routes/gcash.js#L146) | [`gcash.js:155`](../server/routes/gcash.js#L155) | [`gcash.js:151`](../public/js/views/gcash.js#L151) |
| `sp_delete_gcash_txn` | [`08_tabornal_routines.sql:158`](../db/08_tabornal_routines.sql#L158) · [`30_tabornal.sql:263`](../db/class/30_tabornal.sql#L263) | `DELETE /api/gcash/:id` [`gcash.js:163`](../server/routes/gcash.js#L163) | [`gcash.js:167`](../server/routes/gcash.js#L167) | [`gcash.js:160`](../public/js/views/gcash.js#L160) |

Helper: `fn_is_active_owner` [`08_tabornal_routines.sql:7`](../db/08_tabornal_routines.sql#L7) is called by the Owner-only routines of all parts, not by the backend directly.

### Mary Angel Kate Sasutil

| Routine | Definition: app · class | Backend endpoint | Line that calls it | Screen |
| --- | --- | --- | --- | --- |
| `sp_raise_inventory_alert` | [`05_inventory_alerts.sql:21`](../db/05_inventory_alerts.sql#L21) · [`40_sasutil.sql:12`](../db/class/40_sasutil.sql#L12) | `POST /api/inventory/alert-records` [`inventory.js:92`](../server/routes/inventory.js#L92) | [`inventory.js:94`](../server/routes/inventory.js#L94)<br>[`07_catat_routines.sql:185`](../db/07_catat_routines.sql#L185) (inside `sp_add_sale_item`) | [`inventory.js:47`](../public/js/views/inventory.js#L47) |
| `fn_view_inventory_alerts` | [`05_inventory_alerts.sql:64`](../db/05_inventory_alerts.sql#L64) · [`40_sasutil.sql:57`](../db/class/40_sasutil.sql#L57) | `GET /api/inventory/alert-records` [`inventory.js:84`](../server/routes/inventory.js#L84) | [`inventory.js:86`](../server/routes/inventory.js#L86) | [`inventory.js:14`](../public/js/views/inventory.js#L14) |
| `sp_resolve_inventory_alert` | [`05_inventory_alerts.sql:98`](../db/05_inventory_alerts.sql#L98) · [`40_sasutil.sql:96`](../db/class/40_sasutil.sql#L96) | `POST .../:id/resolve` [`inventory.js:102`](../server/routes/inventory.js#L102) | [`inventory.js:106`](../server/routes/inventory.js#L106) | [`inventory.js:62`](../public/js/views/inventory.js#L62) |
| `sp_delete_inventory_alert` | [`05_inventory_alerts.sql:139`](../db/05_inventory_alerts.sql#L139) · [`40_sasutil.sql:140`](../db/class/40_sasutil.sql#L140) | `DELETE .../:id` [`inventory.js:114`](../server/routes/inventory.js#L114) | [`inventory.js:116`](../server/routes/inventory.js#L116) | [`inventory.js:66`](../public/js/views/inventory.js#L66) |

## Showing it to your professor

1. Open the app and do the action on the screen:

| Member | What to click (signed in as the Owner) |
| --- | --- |
| Aredidon | **Staff**: add, edit, delete an unused account. **Products**: search, add, edit, restock, delete an unused product |
| Catat | **Point of sale**: check out. **Sales**: open the list and a sale; change a quantity, remove an item, void a sale |
| Tabornal | **GCash**: record cash in and cash out, view history; open one, then Edit or Delete |
| Sasutil | **Inventory**: Raise alert, view under Stock alerts, resolve, delete |

2. Open your table above and click the link under **Line that calls it**.
3. Show the routine in pgAdmin (next section), under schema `public`.

To prove the screens really run the routines, turn on PostgreSQL's call counter once, **restart the app** so it reconnects, use the screens, then run the second query to see how often each routine was called:

```sql
ALTER DATABASE cashnstore SET track_functions = 'all';   -- once; restart the app afterwards
SELECT schemaname, funcname, calls FROM pg_stat_user_functions WHERE funcname ~ '^(sp_|fn_)' ORDER BY funcname;
```

Delete only works on records with no history, so add a new staff account or product first.

## See it in pgAdmin

1. Open the `cashnstore` **database**, then **Schemas**, then `public` (app versions) or `cashnstore` (class versions).
2. Look under **both** **Functions** (`fn_`) **and** **Procedures** (`sp_`). They are listed separately.
3. A routine's **Comment** gives the member, table and operation; its code has the `-- PART:` line.
4. If you do not see them, right-click **Schemas** and choose **Refresh**.

Every routine and supporting function with its owner:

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

One routine's code:

```sql
SELECT pg_get_functiondef('public.sp_create_sale'::regproc);
```

Tables have no owner comments in the database.

## How the app version differs from the class version

**Everywhere:** uses the app's tables and column names; ids and times use the app's types. Extra parameters for app-only columns come after the submitted ones and have defaults. Permission to execute is taken from `PUBLIC`.

| Part | Differences |
| --- | --- |
| Aredidon, staff | E-mail is optional. An empty contact number or e-mail clears it. Delete refuses accounts with sales or GCash records, as submitted |
| Aredidon, products | A duplicate needs the same name **and** description. Search also looks at description and barcode, and `%` is no longer a wildcard. No 06:00-22:00 rule. Every stock change is logged. Delete also refuses products with deliveries or an **open** alert |
| Catat | Checkout opens the sale, then adds each item, in one transaction. Discounts, payment method, utang balance and stock history are handled. Low stock opens an alert through `sp_raise_inventory_alert`. Change quantity and remove item are **Owner only**. A refunded sale cannot be voided |
| Tabornal | One table with `type` instead of two subtype tables. The mobile number is optional. Update and delete are **Owner only** |
| Sasutil | Uses `products` and `users`. One OPEN alert per product is enforced. Resolving locks the alert and product. Only the Owner can force-resolve (checked by the app server) |

The app also adds things that are in no submission: **Refund** (keeps the sale), archive, password reset, and the low-stock list.

## Supporting functions the backend does call

These are real calls from the backend to the database, assigned by subject. They are **not** submitted Stored Routines.

| Owner | Function and SQL definition | Backend lines that call it |
| --- | --- | --- |
| James A. Aredidon | `analytics_products` [`03_functions.sql:325`](../db/03_functions.sql#L325) | [`products.js:89`](../server/routes/products.js#L89) |
| James A. Aredidon | `analytics_staff` [`03_functions.sql:442`](../db/03_functions.sql#L442) | [`staff.js:50`](../server/routes/staff.js#L50) |
| James A. Aredidon | `analytics_inventory` [`03_functions.sql:363`](../db/03_functions.sql#L363) | [`inventory.js:51`](../server/routes/inventory.js#L51) |
| James A. Aredidon | `report_inventory` [`03_functions.sql:549`](../db/03_functions.sql#L549) | [`reports.js:18`](../server/routes/reports.js#L18) |
| Kirsten Iana Catat | `analytics_sales_today` [`03_functions.sql:213`](../db/03_functions.sql#L213) | [`sales.js:61`](../server/routes/sales.js#L61) |
| Kirsten Iana Catat | `report_sales` [`03_functions.sql:504`](../db/03_functions.sql#L504) | [`reports.js:17`](../server/routes/reports.js#L17) |
| Tyrone Tabornal | `analytics_gcash` [`03_functions.sql:400`](../db/03_functions.sql#L400) | [`gcash.js:40`](../server/routes/gcash.js#L40) |
| Tyrone Tabornal | `report_gcash` [`03_functions.sql:571`](../db/03_functions.sql#L571) | [`reports.js:19`](../server/routes/reports.js#L19) |
| Tyrone Tabornal | `gcash_float` [`03_functions.sql:52`](../db/03_functions.sql#L52) | [`gcash.js:19`](../server/routes/gcash.js#L19), [`gcash.js:83`](../server/routes/gcash.js#L83), [`gcash.js:123`](../server/routes/gcash.js#L123) |
| Shared (Group 7) | `dashboard_owner` [`03_functions.sql:78`](../db/03_functions.sql#L78) | [`dashboard.js:11`](../server/routes/dashboard.js#L11) |
| Shared (Group 7) | `dashboard_cashier` [`03_functions.sql:273`](../db/03_functions.sql#L273) | [`dashboard.js:14`](../server/routes/dashboard.js#L14) |
| Shared (Group 7) | `analytics_overview` [`03_functions.sql:125`](../db/03_functions.sql#L125) | [`dashboard.js:21`](../server/routes/dashboard.js#L21) |
| Shared (Group 7) | `report_overview` [`03_functions.sql:473`](../db/03_functions.sql#L473) | [`reports.js:16`](../server/routes/reports.js#L16) |
| Shared (Group 7) | `drawer_cash` [`03_functions.sql:64`](../db/03_functions.sql#L64) | [`gcash.js:19`](../server/routes/gcash.js#L19), [`gcash.js:83`](../server/routes/gcash.js#L83), [`gcash.js:123`](../server/routes/gcash.js#L123) |

## Showing it to your professor

1. **The routine exists in the database:** in pgAdmin, open the schema, then Functions or Procedures, and check the **Comment**.
2. **Sasutil's part, working through the app:** start the app, open **Inventory**, click **Raise alert** on a low item and see it under **Stock alerts**. Then open the backend link in the table above to show the `CALL` line.
3. **The other members' parts:** run their routine in pgAdmin's Query Tool (use the test block in your document). Say that the app does not call it yet. Do not present the app screen as running your routine. **Rehearse first:** the class tables start almost empty, so some test blocks need sample products, and Tabornal's also need `SET search_path = cashnstore, public;` and the `test_owner` / `test_staff` accounts.

The activity asks to remove direct table manipulation from the application layer. Today that is done only for `inventory_alert`.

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

## Files that come before the class routines

| File | What it is |
| --- | --- |
| `db/class/00_tables.sql` | Class tables from the Data Definition Language activity |
| `db/class/01_security_base.sql` | Database Security activity |
| `db/class/90_security_encapsulation.sql` | Each member's permission lockdown, run last |

## Install or reinstall

**App versions** (the app needs these). A new database gets them from `npm run db:init`. For an existing one, run these in pgAdmin's Query Tool, in this order; all are safe to re-run:

`db/05_inventory_alerts.sql`, `db/06_aredidon_routines.sql`, `db/07_catat_routines.sql`, `db/08_tabornal_routines.sql`

**Class versions:** `npm run db:routines`.

`npm run db:reset` clears only `public`. If you edit a routine, change the SQL file and install again so they stay the same.

## Changes from the submitted documents (class versions)

- Every routine and supporting function has an added `-- PART:` line and a Comment.
- **Tabornal:** schema `public` was changed to `cashnstore`, the two test accounts were left out, and a `REVOKE` was added.
- **Aredidon:** two error messages split over two lines in the PDF were joined.
- **Security setup:** `cashnstore_app` is created; the three login roles and the command that restricts schema `public` are left out.

## Known problems in the class schema

These are in the `cashnstore` versions, which are as submitted. The app versions avoid those about product delete, sale items, locking and totals.

| Part | Problem |
| --- | --- |
| Aredidon / security | A deactivated account can still sign in; `cashnstore_app` can create an Owner through `register_user` |
| Security (group) | The Staff database group can edit tables directly, including making itself Owner |
| Aredidon | `sp_delete_product` also deletes open alerts |
| Catat | Stock can change outside the 06:00-22:00 rule; Staff can empty a sale; no script creates `trg_audit_sale` |
| Tabornal | The history routine has no totals, although the CRUD Mapping promises them |
| Sasutil | Only the alert row is locked on resolve, and `p_force` has no Owner check |

**Also in the app:** the screens still read some tables directly, for extra columns and app-only features, so "no direct table manipulation" is not fully met.

## Trying the class routines

The `cashnstore` tables start almost empty: only the demo accounts `ekeating` and `cashier01` are added.
