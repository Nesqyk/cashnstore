# Kirsten Iana Catat: my routines

Tables: `sale`, `sale_item` · [All members](../../README.md#where-are-our-stored-routines) · [Full guide](../STORED_ROUTINES.md)

**On this page:** [My routines](#my-routines) · [Where the code is](#where-the-code-is) · [Demo](#how-to-demo) · [pgAdmin](#see-mine-in-pgadmin) · [Differences](#what-differs-from-my-submission) · [Questions](#likely-questions)

## My routines

| Routine | What it does | How it flows: button → endpoint → routine → tables |
| --- | --- | --- |
| `sp_create_sale` | Open a sale | Charge → `POST /api/pos/checkout` [`pos.js:26`](../../server/routes/pos.js#L26) → `sp_create_sale` → sales |
| `sp_add_sale_item` | Add an item, take stock, raise an alert if low | Charge → `POST /api/pos/checkout` [`pos.js:26`](../../server/routes/pos.js#L26) → `sp_add_sale_item` → sale_items, products, stock_movements, inventory_alert |
| `sp_recalculate_sale_total` | Work out subtotal, discount, total and change | inside Charge, Change, Remove → Runs inside checkout, change and remove → `sp_recalculate_sale_total` → sales |
| `fn_view_sales` | Sales history by date and cashier | Sales list → `GET /api/sales` [`sales.js:41`](../../server/routes/sales.js#L41)<br>`GET .../export.csv` [`sales.js:69`](../../server/routes/sales.js#L69) → `fn_view_sales` → reads sales, sale_items |
| `fn_view_sale_items` | Receipt lines of one sale | Open a sale → `GET /api/sales/:id` [`sales.js:81`](../../server/routes/sales.js#L81) → `fn_view_sale_items` → reads sale_items |
| `sp_update_sale_item_qty` | Change a quantity on a saved sale | Change → `PUT /api/sales/:id/items/:itemId` [`sales.js:119`](../../server/routes/sales.js#L119) → `sp_update_sale_item_qty` → sale_items, products, sales |
| `sp_remove_sale_item` | Take an item off a saved sale | Remove → `DELETE /api/sales/:id/items/:itemId` [`sales.js:133`](../../server/routes/sales.js#L133) → `sp_remove_sale_item` → sale_items, products, sales |
| `sp_void_sale` | Delete a sale and return its stock | Void sale → `POST /api/sales/:id/void` [`sales.js:106`](../../server/routes/sales.js#L106) → `sp_void_sale` → sales, sale_items, products |

## Where the code is

Click to jump to the line. "App" is what the web app runs; "Class" is the version submitted for the activity.

| Routine | App definition | Backend line that calls it | Screen | Class definition |
| --- | --- | --- | --- | --- |
| `sp_create_sale` | [`07_catat_routines.sql:9`](../../db/07_catat_routines.sql#L9) | [`pos.js:86`](../../server/routes/pos.js#L86) | [`pos.js:144`](../../public/js/views/pos.js#L144) | [`20_catat.sql:12`](../../db/class/20_catat.sql#L12) |
| `sp_add_sale_item` | [`07_catat_routines.sql:135`](../../db/07_catat_routines.sql#L135) | [`pos.js:89`](../../server/routes/pos.js#L89) | [`pos.js:144`](../../public/js/views/pos.js#L144) | [`20_catat.sql:153`](../../db/class/20_catat.sql#L153) |
| `sp_recalculate_sale_total` | [`07_catat_routines.sql:62`](../../db/07_catat_routines.sql#L62) | [`07_catat_routines.sql:188`](../../db/07_catat_routines.sql#L188) (inside `sp_add_sale_item`)<br>[`07_catat_routines.sql:263`](../../db/07_catat_routines.sql#L263) (inside `sp_update_sale_item_qty`)<br>[`07_catat_routines.sql:303`](../../db/07_catat_routines.sql#L303) (inside `sp_remove_sale_item`) | — | [`20_catat.sql:81`](../../db/class/20_catat.sql#L81) |
| `fn_view_sales` | [`07_catat_routines.sql:32`](../../db/07_catat_routines.sql#L32) | [`sales.js:25`](../../server/routes/sales.js#L25) | [`sales.js:47`](../../public/js/views/sales.js#L47) | [`20_catat.sql:40`](../../db/class/20_catat.sql#L40) |
| `fn_view_sale_items` | [`07_catat_routines.sql:192`](../../db/07_catat_routines.sql#L192) | [`receipt.js:23`](../../server/lib/receipt.js#L23) | [`sales.js:75`](../../public/js/views/sales.js#L75) | [`20_catat.sql:220`](../../db/class/20_catat.sql#L220) |
| `sp_update_sale_item_qty` | [`07_catat_routines.sql:214`](../../db/07_catat_routines.sql#L214) | [`sales.js:125`](../../server/routes/sales.js#L125) | [`sales.js:118`](../../public/js/views/sales.js#L118) | [`20_catat.sql:257`](../../db/class/20_catat.sql#L257) |
| `sp_remove_sale_item` | [`07_catat_routines.sql:271`](../../db/07_catat_routines.sql#L271) | [`sales.js:138`](../../server/routes/sales.js#L138) | [`sales.js:126`](../../public/js/views/sales.js#L126) | [`20_catat.sql:326`](../../db/class/20_catat.sql#L326) |
| `sp_void_sale` | [`07_catat_routines.sql:96`](../../db/07_catat_routines.sql#L96) | [`sales.js:111`](../../server/routes/sales.js#L111) | [`sales.js:142`](../../public/js/views/sales.js#L142) | [`20_catat.sql:110`](../../db/class/20_catat.sql#L110) |

## How to demo

Sign in as the Owner. Use a practice database or records you just made: these steps really change data.

1. **Point of sale** > add two products > **Review order** > continue > **Charge**. (`sp_create_sale`, `sp_add_sale_item`, `sp_recalculate_sale_total`)
2. **Sales** shows the history. (`fn_view_sales`) Open your sale to see its items. (`fn_view_sale_items`)
3. On that sale press **Change** beside an item. (`sp_update_sale_item_qty`)
4. Press **Remove** beside the other item. (`sp_remove_sale_item`)
5. **Void sale** and enter the owner PIN. (`sp_void_sale`)

## See mine in pgAdmin

Right-click the `cashnstore` database > **Query Tool**, then run:

```sql
SELECT n.nspname AS schema, p.proname AS routine,
       CASE p.prokind WHEN 'p' THEN 'procedure' ELSE 'function' END AS kind,
       obj_description(p.oid, 'pg_proc') AS comment
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE obj_description(p.oid, 'pg_proc') LIKE 'Kirsten Iana Catat%'
   OR obj_description(p.oid, 'pg_proc') LIKE 'Catat |%'
ORDER BY 1, 4;
```

`public` is the app version; `cashnstore` is the class version. In the tree, look under both **Functions** and **Procedures**.

## What differs from my submission

The app version has the same names and purpose, adapted to the app's database, with some rule changes.

- Checkout opens the sale, then adds each item, in one transaction.
- Handles discounts, payment type, utang balance and stock history.
- Low stock opens an alert through `sp_raise_inventory_alert`.
- Change quantity and remove item are **Owner only**.
- A refunded sale cannot be voided.

## Likely questions

**Is this the routine you submitted?**
It is the app version: same name and purpose, adapted to our application's tables, with the differences above. The submitted version is in schema `cashnstore`.

**Does the app access tables directly?**
My main operations go through the routines. Some screens still read tables directly, and some app-only features use their own SQL.

**What is the difference between void and refund?**
Void deletes the sale. Refund keeps it and marks it refunded. Refund is an app feature, not one of my routines.

**What if an item fails during checkout?**
Everything is in one transaction, so nothing is saved.

## My supporting functions

These are assigned to me by subject. They are **not** submitted routines: `analytics_sales_today`, `report_sales`, `sales_in`.
