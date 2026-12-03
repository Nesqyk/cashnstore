# Seeing our routines in pgAdmin 4

[Back to README](../README.md) · [Full guide](STORED_ROUTINES.md) · [Set up on your computer](LOCAL_SETUP.md)

## What to click

1. Expand **Servers** > your PostgreSQL server > **Databases** > `cashnstore` > **Schemas**.
2. Open a schema:
   - `public`: the versions the web app runs.
   - `cashnstore`: the versions submitted for the activity. It exists only after `npm run db:routines`.
3. Expand **Functions** (names starting `fn_`). Then also expand **Procedures** (names starting `sp_`). Most of our routines are procedures.
4. Click a routine, then:
   - the **SQL** tab shows its code, including the `-- PART:` line naming the owner;
   - right-click > **Properties** shows the **Comment**: member, table and operation.

Nothing there? Right-click **Schemas** > **Refresh**.

### What you should count

| Schema | Functions | Procedures | Trigger Functions |
| --- | --- | --- | --- |
| `public` | 63 (37 belong to the `pgcrypto` extension; ignore those) | 19 | |
| `cashnstore` | 11 | 19 | 1 (`audit_changes`) |

## What each routine does

A **function** (`fn_`) gives back results. A **procedure** (`sp_`) does something, such as adding or deleting.

### Aredidon: staff and products

| Routine | What it does |
| --- | --- |
| `sp_add_staff_account` | Adds a staff login |
| `fn_view_staff_accounts` | Lists accounts |
| `sp_update_staff_account` | Edits an account or turns off its login |
| `sp_delete_staff_account` | Deletes an unused account |
| `sp_add_product` | Adds a product |
| `fn_search_products` | Searches products |
| `sp_update_product` | Edits price, stock or details |
| `sp_delete_product` | Deletes a product, if allowed |

### Catat: sales

| Routine | What it does |
| --- | --- |
| `sp_create_sale` | Starts a sale |
| `fn_view_sales` | Shows sales history |
| `sp_recalculate_sale_total` | Works out a sale's total again |
| `sp_void_sale` | Deletes a sale and returns its stock |
| `sp_add_sale_item` | Adds an item to a sale |
| `fn_view_sale_items` | Shows the items on a receipt |
| `sp_update_sale_item_qty` | Changes an item's quantity |
| `sp_remove_sale_item` | Removes an item |

### Tabornal: GCash

| Routine | What it does |
| --- | --- |
| `sp_record_cash_in` | Records a cash in |
| `sp_record_cash_out` | Records a cash out |
| `fn_get_gcash_history` | Shows transaction history |
| `sp_update_gcash_txn` | Corrects a transaction |
| `sp_delete_gcash_txn` | Deletes a transaction |
| `fn_is_active_owner` | Helper: is this person an active Owner? |

### Sasutil: stock alerts

| Routine | What it does |
| --- | --- |
| `sp_raise_inventory_alert` | Opens a low-stock alert |
| `fn_view_inventory_alerts` | Lists alerts |
| `sp_resolve_inventory_alert` | Marks an alert resolved |
| `sp_delete_inventory_alert` | Deletes a resolved alert |

The other functions are **supporting** ones (sign up, sign in and one-time codes in `cashnstore`; dashboard and report calculations in `public`). Their owners are listed in the [full guide](STORED_ROUTINES.md#supporting-functions).

## See one run

Right-click the `cashnstore` database > **Query Tool**. Run these one at a time; they only read data.

```sql
SELECT * FROM public.fn_search_products();
SELECT * FROM public.fn_view_sales(CURRENT_DATE - 30, CURRENT_DATE);
SELECT * FROM public.fn_get_gcash_history();
```

Rows coming back means the function ran. No rows can simply mean there is no matching data.

**Do not try the `sp_` procedures on data you care about:** they change it.
