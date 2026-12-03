# Tyrone Tabornal: my routines

Tables: `gcash_txn`, `cash_in_txn`, `cash_out_txn` · [All members](../../README.md#where-are-our-stored-routines) · [Full guide](../STORED_ROUTINES.md)

**On this page:** [My routines](#my-routines) · [Where the code is](#where-the-code-is) · [Demo](#how-to-demo) · [pgAdmin](#see-mine-in-pgadmin) · [Differences](#what-differs-from-my-submission) · [Questions](#likely-questions)

## My routines

| Routine | What it does | How it flows: button → endpoint → routine → tables |
| --- | --- | --- |
| `sp_record_cash_in` | Record a cash in | Record cash in → `POST /api/gcash` [`gcash.js:109`](../../server/routes/gcash.js#L109) → `sp_record_cash_in` → gcash_transactions |
| `sp_record_cash_out` | Record a cash out | Record cash out → `POST /api/gcash` [`gcash.js:109`](../../server/routes/gcash.js#L109) → `sp_record_cash_out` → gcash_transactions |
| `fn_get_gcash_history` | History by date and type | GCash list → `GET /api/gcash` [`gcash.js:47`](../../server/routes/gcash.js#L47) → `fn_get_gcash_history` → reads gcash_transactions |
| `sp_update_gcash_txn` | Fix an encoding mistake | Edit > Save changes → `PUT /api/gcash/:id` [`gcash.js:146`](../../server/routes/gcash.js#L146) → `sp_update_gcash_txn` → gcash_transactions |
| `sp_delete_gcash_txn` | Remove a wrong entry | Delete → `DELETE /api/gcash/:id` [`gcash.js:163`](../../server/routes/gcash.js#L163) → `sp_delete_gcash_txn` → gcash_transactions |

## Where the code is

Click to jump to the line. "App" is what the web app runs; "Class" is the version submitted for the activity.

| Routine | App definition | Backend line that calls it | Screen | Class definition |
| --- | --- | --- | --- | --- |
| `sp_record_cash_in` | [`08_tabornal_routines.sql:16`](../../db/08_tabornal_routines.sql#L16) | [`gcash.js:134`](../../server/routes/gcash.js#L134) | [`gcash.js:109`](../../public/js/views/gcash.js#L109) | [`30_tabornal.sql:38`](../../db/class/30_tabornal.sql#L38) |
| `sp_record_cash_out` | [`08_tabornal_routines.sql:52`](../../db/08_tabornal_routines.sql#L52) | [`gcash.js:135`](../../server/routes/gcash.js#L135) | [`gcash.js:109`](../../public/js/views/gcash.js#L109) | [`30_tabornal.sql:89`](../../db/class/30_tabornal.sql#L89) |
| `fn_get_gcash_history` | [`08_tabornal_routines.sql:89`](../../db/08_tabornal_routines.sql#L89) | [`gcash.js:59`](../../server/routes/gcash.js#L59) | [`gcash.js:41`](../../public/js/views/gcash.js#L41) | [`30_tabornal.sql:141`](../../db/class/30_tabornal.sql#L141) |
| `sp_update_gcash_txn` | [`08_tabornal_routines.sql:121`](../../db/08_tabornal_routines.sql#L121) | [`gcash.js:155`](../../server/routes/gcash.js#L155) | [`gcash.js:151`](../../public/js/views/gcash.js#L151) | [`30_tabornal.sql:199`](../../db/class/30_tabornal.sql#L199) |
| `sp_delete_gcash_txn` | [`08_tabornal_routines.sql:158`](../../db/08_tabornal_routines.sql#L158) | [`gcash.js:167`](../../server/routes/gcash.js#L167) | [`gcash.js:160`](../../public/js/views/gcash.js#L160) | [`30_tabornal.sql:263`](../../db/class/30_tabornal.sql#L263) |

## How to demo

Sign in as the Owner. Use a practice database or records you just made: these steps really change data.

1. **GCash cash in/out** > cash in: enter a customer, number and amount > **Record cash in**. (`sp_record_cash_in`)
2. Do the same for cash out > **Record cash out**. (`sp_record_cash_out`)
3. The list is the history. (`fn_get_gcash_history`)
4. Open one of them > **Edit** > change the amount > **Save changes**. (`sp_update_gcash_txn`)
5. Press **Delete** and confirm. (`sp_delete_gcash_txn`)

## See mine in pgAdmin

Right-click the `cashnstore` database > **Query Tool**, then run:

```sql
SELECT n.nspname AS schema, p.proname AS routine,
       CASE p.prokind WHEN 'p' THEN 'procedure' ELSE 'function' END AS kind,
       obj_description(p.oid, 'pg_proc') AS comment
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE obj_description(p.oid, 'pg_proc') LIKE 'Tyrone Tabornal%'
   OR obj_description(p.oid, 'pg_proc') LIKE 'Tabornal |%'
ORDER BY 1, 4;
```

`public` is the app version; `cashnstore` is the class version. In the tree, look under both **Functions** and **Procedures**.

## What differs from my submission

The app version has the same names and purpose, adapted to the app's database, with some rule changes.

- The app has **one** table, `gcash_transactions`, with a `type` column, instead of the parent table and two subtype tables.
- The mobile number is optional and more formats are accepted.
- Update and delete are **Owner only**.

## Likely questions

**Is this the routine you submitted?**
It is the app version: same name and purpose, adapted to our application's tables, with the differences above. The submitted version is in schema `cashnstore`.

**Does the app access tables directly?**
My main operations go through the routines. Some screens still read tables directly, and some app-only features use their own SQL.

**Where are `cash_in_txn` and `cash_out_txn`?**
In the class version, schema `cashnstore`. The app uses one table with a `type` column.

**What is `fn_is_active_owner`?**
My helper that the Owner-only routines use to check the caller.

## My supporting functions

These are assigned to me by subject. They are **not** submitted routines: `analytics_gcash`, `report_gcash`, `gcash_float`.
