# Mary Angel Kate Sasutil: my routines

Tables: `inventory_alert` · [All members](../../README.md#where-are-our-stored-routines) · [Full guide](../STORED_ROUTINES.md)

**On this page:** [My routines](#my-routines) · [Where the code is](#where-the-code-is) · [Demo](#how-to-demo) · [pgAdmin](#see-mine-in-pgadmin) · [Differences](#what-differs-from-my-submission) · [Questions](#likely-questions)

## My routines

| Routine | What it does | How it flows: button → endpoint → routine → tables |
| --- | --- | --- |
| `sp_raise_inventory_alert` | Open an alert for a low product | Raise alert (also checkout) → `POST /api/inventory/alert-records` [`inventory.js:92`](../../server/routes/inventory.js#L92) → `sp_raise_inventory_alert` → inventory_alert |
| `fn_view_inventory_alerts` | List alerts, open first | Stock alerts → `GET /api/inventory/alert-records` [`inventory.js:84`](../../server/routes/inventory.js#L84) → `fn_view_inventory_alerts` → reads inventory_alert, products |
| `sp_resolve_inventory_alert` | Mark an alert resolved | Resolve → `POST .../:id/resolve` [`inventory.js:102`](../../server/routes/inventory.js#L102) → `sp_resolve_inventory_alert` → inventory_alert |
| `sp_delete_inventory_alert` | Delete a resolved alert | Delete → `DELETE .../:id` [`inventory.js:114`](../../server/routes/inventory.js#L114) → `sp_delete_inventory_alert` → inventory_alert |

## Where the code is

Click to jump to the line. "App" is what the web app runs; "Class" is the version submitted for the activity.

| Routine | App definition | Backend line that calls it | Screen | Class definition |
| --- | --- | --- | --- | --- |
| `sp_raise_inventory_alert` | [`05_inventory_alerts.sql:21`](../../db/05_inventory_alerts.sql#L21) | [`inventory.js:94`](../../server/routes/inventory.js#L94)<br>[`07_catat_routines.sql:185`](../../db/07_catat_routines.sql#L185) (inside `sp_add_sale_item`) | [`inventory.js:47`](../../public/js/views/inventory.js#L47) | [`40_sasutil.sql:12`](../../db/class/40_sasutil.sql#L12) |
| `fn_view_inventory_alerts` | [`05_inventory_alerts.sql:64`](../../db/05_inventory_alerts.sql#L64) | [`inventory.js:86`](../../server/routes/inventory.js#L86) | [`inventory.js:14`](../../public/js/views/inventory.js#L14) | [`40_sasutil.sql:57`](../../db/class/40_sasutil.sql#L57) |
| `sp_resolve_inventory_alert` | [`05_inventory_alerts.sql:98`](../../db/05_inventory_alerts.sql#L98) | [`inventory.js:106`](../../server/routes/inventory.js#L106) | [`inventory.js:62`](../../public/js/views/inventory.js#L62) | [`40_sasutil.sql:96`](../../db/class/40_sasutil.sql#L96) |
| `sp_delete_inventory_alert` | [`05_inventory_alerts.sql:139`](../../db/05_inventory_alerts.sql#L139) | [`inventory.js:116`](../../server/routes/inventory.js#L116) | [`inventory.js:66`](../../public/js/views/inventory.js#L66) | [`40_sasutil.sql:140`](../../db/class/40_sasutil.sql#L140) |

## How to demo

Sign in as the Owner. Use a practice database or records you just made: these steps really change data.

1. **Inventory** > on a low item press **Raise alert**. (`sp_raise_inventory_alert`)
2. Scroll to **Stock alerts**; filter All, Open or Resolved. (`fn_view_inventory_alerts`)
3. Signed in as Owner, press **Resolve** and confirm **Close alert**. (`sp_resolve_inventory_alert`)
4. Press **Delete** on the resolved alert. (`sp_delete_inventory_alert`)

## See mine in pgAdmin

Right-click the `cashnstore` database > **Query Tool**, then run:

```sql
SELECT n.nspname AS schema, p.proname AS routine,
       CASE p.prokind WHEN 'p' THEN 'procedure' ELSE 'function' END AS kind,
       obj_description(p.oid, 'pg_proc') AS comment
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE obj_description(p.oid, 'pg_proc') LIKE 'Mary Angel Kate Sasutil%'
   OR obj_description(p.oid, 'pg_proc') LIKE 'Sasutil |%'
ORDER BY 1, 4;
```

`public` is the app version; `cashnstore` is the class version. In the tree, look under both **Functions** and **Procedures**.

## What differs from my submission

The app version has the same names and purpose, adapted to the app's database, with some rule changes.

- Uses the app's `products` and `users` tables.
- The database allows only one OPEN alert per product.
- Resolving locks the alert and its product.
- Only the Owner can force-resolve; the app server checks this.

## Likely questions

**Is this the routine you submitted?**
It is the app version: same name and purpose, adapted to our application's tables, with the differences above. The submitted version is in schema `cashnstore`.

**Does the app access tables directly?**
My main operations go through the routines. Some screens still read tables directly, and some app-only features use their own SQL.

**Why did an alert resolve by itself?**
Restocking above the minimum resolves it through the product update routine.

**Can an open alert be deleted?**
No. It must be resolved first.

## My supporting functions

None are assigned to me.
