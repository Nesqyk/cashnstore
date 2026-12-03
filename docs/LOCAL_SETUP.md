# Run CashNStore on your own computer

[Back to README](../README.md) · [Seeing the routines in pgAdmin](PGADMIN.md)

This is a local setup for development and the demo. It does not put the app on the internet.

## You need

- [PostgreSQL](https://www.postgresql.org/download/) 13 or newer, with **pgAdmin 4** (included in the Windows installer). **Remember the password you set during installation.**
- [Node.js](https://nodejs.org/) 18 or newer.
- [Git](https://git-scm.com/downloads), or download the repository as a ZIP from GitHub.

## First time

Open a terminal and run:

```bash
git clone https://github.com/Nesqyk/cashnstore.git
cd cashnstore
npm install
npm run db:init
```

`npm run db:init` asks for your PostgreSQL details. Press Enter to accept a default; type **your** password when asked. It creates the `cashnstore` database, all tables, the app's routines and demo data, and writes your settings to a `.env` file. Do not share or commit `.env`.

Then, to also install the class versions of the routines (schema `cashnstore`):

```bash
npm run db:routines
```

This needs a PostgreSQL user that may create roles; the default `postgres` user can.

## Every time after

```bash
npm start
```

Open <http://localhost:3000>. Keep the terminal open; press Ctrl+C to stop. Demo accounts are listed in the [README](../README.md#demo-logins).

## Check it in pgAdmin

1. Open pgAdmin 4 and connect to your server with your password.
2. Right-click **Databases** > **Refresh**. You should see `cashnstore`.
3. Follow [Seeing our routines in pgAdmin](PGADMIN.md).

You can also run `npm run check`; it should end with "Everything looks good."

## You already have the database from before

First get the latest code:

```bash
git switch main
git pull
npm install
```

`npm run db:init` does **not** change a database that already has the tables. Add the newer routines without losing data: in pgAdmin, right-click `cashnstore` > **Query Tool**, then for each file below use **Open File**, then **Execute**, in this order:

1. `db/03_functions.sql`
2. `db/05_inventory_alerts.sql`
3. `db/06_aredidon_routines.sql`
4. `db/07_catat_routines.sql`
5. `db/08_tabornal_routines.sql`

Then run `npm run db:routines` for the class versions and restart the app.

## Doing it by hand in pgAdmin instead

For an empty setup without `npm run db:init`:

1. Right-click **Databases** > **Create** > **Database**, name it `cashnstore`, encoding `UTF8`.
2. In its Query Tool run, in this order: `db/01_schema.sql`, `02_rbac.sql`, `03_functions.sql`, `05_inventory_alerts.sql`, `06_aredidon_routines.sql`, `07_catat_routines.sql`, `08_tabornal_routines.sql`, `04_demo_seed.sql` (the demo data goes last).
3. Copy `.env.example` to `.env` and put your password in `DATABASE_URL`. Set `SESSION_SECRET` to any long random text.
4. `npm install`, then `npm start`.

## Problems

| You see | Do this |
| --- | --- |
| "password authentication failed" | Fix the password in `.env` (`DATABASE_URL`) |
| "ECONNREFUSED" | Start the PostgreSQL service; check the port (usually 5432) |
| PowerShell says running scripts is disabled | Type `npm.cmd` instead of `npm`, or use Command Prompt |
| "address already in use" | Something else uses port 3000; change `PORT` in `.env` |
| Inventory, Staff or Sales page fails to load | Run the five files under "You already have the database" |
| Peso sign shows wrongly | The database was not created as `UTF8`; create it again |

**Starting over:** `npm run db:init -- --force` **erases the app's data** and loads the demo data again.
