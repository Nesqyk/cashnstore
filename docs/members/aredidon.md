# James A. Aredidon: my routines

Tables: `user_account`, `product` · [All members](../../README.md#where-are-our-stored-routines) · [Full guide](../STORED_ROUTINES.md)

**On this page:** [My routines](#my-routines) · [Where the code is](#where-the-code-is) · [Demo](#how-to-demo) · [pgAdmin](#see-mine-in-pgadmin) · [Differences](#what-differs-from-my-submission) · [Questions](#likely-questions)

## My routines

| Routine | What it does | How it flows: button → endpoint → routine → tables |
| --- | --- | --- |
| `sp_add_staff_account` | Add a staff login; hashes the password | Add staff → `POST /api/staff` [`staff.js:66`](../../server/routes/staff.js#L66) → `sp_add_staff_account` → users |
| `fn_view_staff_accounts` | List accounts (Owner only) | Staff list → `GET /api/staff` [`staff.js:40`](../../server/routes/staff.js#L40)<br>`GET /api/staff/:id` [`staff.js:58`](../../server/routes/staff.js#L58) → `fn_view_staff_accounts` → reads users |
| `sp_update_staff_account` | Change details or turn off login | Save changes → `PUT /api/staff/:id` [`staff.js:107`](../../server/routes/staff.js#L107) → `sp_update_staff_account` → users |
| `sp_delete_staff_account` | Delete an unused account | Delete account → `DELETE /api/staff/:id` [`staff.js:137`](../../server/routes/staff.js#L137) → `sp_delete_staff_account` → users |
| `sp_add_product` | Add a product and its starting stock | Add product → `POST /api/products` [`products.js:122`](../../server/routes/products.js#L122) → `sp_add_product` → products, stock_movements |
| `fn_search_products` | Search by name, description or barcode | Products search and register → `GET /api/products` [`products.js:37`](../../server/routes/products.js#L37)<br>`GET /api/products/pos` [`products.js:71`](../../server/routes/products.js#L71) → `fn_search_products` → reads products |
| `sp_update_product` | Change details or stock; resolves alerts when restocked | Save changes, Adjust stock, Restock → `PUT /api/products/:id` [`products.js:143`](../../server/routes/products.js#L143)<br>`POST .../adjust` [`products.js:174`](../../server/routes/products.js#L174)<br>`POST .../restock` [`products.js:205`](../../server/routes/products.js#L205) → `sp_update_product` → products, stock_movements, inventory_alert |
| `sp_delete_product` | Delete a product with no history | Delete permanently → `DELETE /api/products/:id` [`products.js:193`](../../server/routes/products.js#L193) → `sp_delete_product` → products |

## Where the code is

Click to jump to the line. "App" is what the web app runs; "Class" is the version submitted for the activity.

| Routine | App definition | Backend line that calls it | Screen | Class definition |
| --- | --- | --- | --- | --- |
| `sp_add_staff_account` | [`06_aredidon_routines.sql:9`](../../db/06_aredidon_routines.sql#L9) | [`staff.js:83`](../../server/routes/staff.js#L83) | [`staff.js:97`](../../public/js/views/staff.js#L97) | [`10_aredidon.sql:12`](../../db/class/10_aredidon.sql#L12) |
| `fn_view_staff_accounts` | [`06_aredidon_routines.sql:59`](../../db/06_aredidon_routines.sql#L59) | [`staff.js:31`](../../server/routes/staff.js#L31) | [`staff.js:35`](../../public/js/views/staff.js#L35) | [`10_aredidon.sql:63`](../../db/class/10_aredidon.sql#L63) |
| `sp_update_staff_account` | [`06_aredidon_routines.sql:88`](../../db/06_aredidon_routines.sql#L88) | [`staff.js:122`](../../server/routes/staff.js#L122) | [`staff.js:97`](../../public/js/views/staff.js#L97) | [`10_aredidon.sql:108`](../../db/class/10_aredidon.sql#L108) |
| `sp_delete_staff_account` | [`06_aredidon_routines.sql:135`](../../db/06_aredidon_routines.sql#L135) | [`staff.js:142`](../../server/routes/staff.js#L142) | [`staff.js:134`](../../public/js/views/staff.js#L134) | [`10_aredidon.sql:157`](../../db/class/10_aredidon.sql#L157) |
| `sp_add_product` | [`06_aredidon_routines.sql:164`](../../db/06_aredidon_routines.sql#L164) | [`products.js:127`](../../server/routes/products.js#L127) | [`products.js:144`](../../public/js/views/products.js#L144) | [`10_aredidon.sql:196`](../../db/class/10_aredidon.sql#L196) |
| `fn_search_products` | [`06_aredidon_routines.sql:210`](../../db/06_aredidon_routines.sql#L210) | [`products.js:41`](../../server/routes/products.js#L41)<br>[`products.js:75`](../../server/routes/products.js#L75) | [`products.js:48`](../../public/js/views/products.js#L48)<br>[`pos.js:14`](../../public/js/views/pos.js#L14) | [`10_aredidon.sql:238`](../../db/class/10_aredidon.sql#L238) |
| `sp_update_product` | [`06_aredidon_routines.sql:231`](../../db/06_aredidon_routines.sql#L231) | [`products.js:148`](../../server/routes/products.js#L148)<br>[`products.js:183`](../../server/routes/products.js#L183)<br>[`products.js:222`](../../server/routes/products.js#L222) | [`products.js:144`](../../public/js/views/products.js#L144)<br>[`products.js:214`](../../public/js/views/products.js#L214)<br>[`products.js:250`](../../public/js/views/products.js#L250) | [`10_aredidon.sql:272`](../../db/class/10_aredidon.sql#L272) |
| `sp_delete_product` | [`06_aredidon_routines.sql:303`](../../db/06_aredidon_routines.sql#L303) | [`products.js:196`](../../server/routes/products.js#L196) | [`products.js:178`](../../public/js/views/products.js#L178) | [`10_aredidon.sql:343`](../../db/class/10_aredidon.sql#L343) |

## How to demo

Sign in as the Owner. Use a practice database or records you just made: these steps really change data.

1. **Staff** > add staff: use a new username. (`sp_add_staff_account`; the list is `fn_view_staff_accounts`)
2. Open that account, change the register, **Save changes**. (`sp_update_staff_account`)
3. Open it again > **Delete account**. Only an account with no sales or GCash records can be deleted. (`sp_delete_staff_account`)
4. **Products** > search a name. (`fn_search_products`)
5. **Add product** with stock 10. (`sp_add_product`)
6. Edit its price, **Save changes**; or use **Adjust stock** / **Restock**. (`sp_update_product`)
7. Open it > **Delete permanently**. Use the product you just added and do not restock or sell it first. (`sp_delete_product`)

## See mine in pgAdmin

Right-click the `cashnstore` database > **Query Tool**, then run:

```sql
SELECT n.nspname AS schema, p.proname AS routine,
       CASE p.prokind WHEN 'p' THEN 'procedure' ELSE 'function' END AS kind,
       obj_description(p.oid, 'pg_proc') AS comment
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE obj_description(p.oid, 'pg_proc') LIKE 'James A. Aredidon%'
   OR obj_description(p.oid, 'pg_proc') LIKE 'Aredidon |%'
ORDER BY 1, 4;
```

`public` is the app version; `cashnstore` is the class version. In the tree, look under both **Functions** and **Procedures**.

## What differs from my submission

The app version has the same names and purpose, adapted to the app's database, with some rule changes.

- E-mail is optional. An empty contact number or e-mail clears it.
- A duplicate product needs the same name **and** description.
- Search also looks at description and barcode; `%` is not a wildcard.
- The 06:00-22:00 limit on product updates is not applied.
- Every stock change is written to the stock history.
- Product delete also refuses products with deliveries or an open alert.

## Likely questions

**Is this the routine you submitted?**
It is the app version: same name and purpose, adapted to our application's tables, with the differences above. The submitted version is in schema `cashnstore`.

**Does the app access tables directly?**
My main operations go through the routines. Some screens still read tables directly, and some app-only features use their own SQL.

**Who can delete?**
Only an active Owner; the routine checks it.

**Is the password stored as typed?**
No. The routine hashes it with `crypt` and `gen_salt('bf')`.

## My supporting functions

These are assigned to me by subject. They are **not** submitted routines: `analytics_products`, `analytics_staff`, `analytics_inventory`, `report_inventory`, `register_user`, `authenticate_user`, `generate_otp`, `verify_otp`, `audit_changes`.
