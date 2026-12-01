# CashNStore

The language of running a small store: selling at the register, keeping stock, handling GCash for customers and managing staff.

## Language

**Cash drawer**:
The physical cash the store holds at the register, whose amount changes with sales and GCash transactions. "Drawer" on its own always means this.
_Avoid_: Using "drawer" for anything on screen, such as a sliding panel

**Staff**:
The account role for a person who works in the store and is not the Owner.
_Avoid_: Using "Cashier" as the name of the account role

**Cashier**:
Whoever is working the register at the moment, whatever their account role.

**Void sale**:
Cancelling a sale by removing it from sales history and returning its items to stock.
_Avoid_: Refund

**Refund**:
Giving back a sale that stays in sales history, marked as refunded, with its items returned to stock.
_Avoid_: Void
