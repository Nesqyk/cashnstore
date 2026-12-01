-- ========================================================================================
-- PART: WHOLE GROUP | Data Definition Language activity: the class tables
-- These live in schema "cashnstore". The web app's own tables are in "public" and are not touched.
-- Table owners for the Stored Routines activity:
--   user_account, product                 James A. Aredidon
--   sale, sale_item                       Kirsten Iana Catat
--   gcash_txn, cash_in_txn, cash_out_txn  Tyrone Tabornal
--   inventory_alert                       Mary Angel Kate Sasutil
-- ========================================================================================
CREATE SCHEMA IF NOT EXISTS cashnstore;
SET search_path = cashnstore, public;

-- PARENT TABLES

CREATE TABLE IF NOT EXISTS user_account (
    user_id         SERIAL PRIMARY KEY,
    username        VARCHAR(50) NOT NULL UNIQUE,
    password_hash   VARCHAR(255) NOT NULL,
    full_name       VARCHAR(100) NOT NULL,
    contact_no      VARCHAR(20),
    role            VARCHAR(20) NOT NULL DEFAULT 'Staff',
    is_active       BOOLEAN NOT NULL DEFAULT TRUE,
    date_created    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_useraccount_role CHECK (role IN ('Owner', 'Staff')),
    CONSTRAINT chk_useraccount_username_len CHECK (char_length(username) >= 3)
);

CREATE TABLE IF NOT EXISTS product (
    product_id      SERIAL PRIMARY KEY,
    product_name    VARCHAR(100) NOT NULL,
    unit_price      DECIMAL(10,2) NOT NULL,
    stock_quantity  INT NOT NULL DEFAULT 0,
    min_threshold   INT NOT NULL DEFAULT 5,
    CONSTRAINT chk_product_price CHECK (unit_price >= 0),
    CONSTRAINT chk_product_stock CHECK (stock_quantity >= 0)
);

-- CHILD TABLES

CREATE TABLE IF NOT EXISTS sale (
    sale_id         SERIAL PRIMARY KEY,
    sale_date       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    total_amount    DECIMAL(10,2) NOT NULL,
    user_id         INT NOT NULL,
    CONSTRAINT fk_sale_user FOREIGN KEY (user_id)
        REFERENCES user_account(user_id),
    CONSTRAINT chk_sale_amount CHECK (total_amount >= 0),
    CONSTRAINT chk_sale_date CHECK (sale_date <= CURRENT_TIMESTAMP)
);

CREATE TABLE IF NOT EXISTS gcash_txn (
    txn_id          SERIAL PRIMARY KEY,
    txn_type        VARCHAR(10) NOT NULL,
    customer_name   VARCHAR(100) NOT NULL,
    amount          DECIMAL(10,2) NOT NULL,
    service_fee     DECIMAL(10,2) NOT NULL DEFAULT 0,
    txn_date        TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    user_id         INT NOT NULL,

    CONSTRAINT fk_gcashtxn_user FOREIGN KEY (user_id)
        REFERENCES user_account(user_id),
    CONSTRAINT chk_gcashtxn_type CHECK (txn_type IN ('CASH_IN', 'CASH_OUT')),
    CONSTRAINT chk_gcashtxn_amount CHECK (amount > 0)
);

-- GRANDCHILD TABLES

CREATE TABLE IF NOT EXISTS sale_item (
    item_id         SERIAL PRIMARY KEY,
    sale_id         INT NOT NULL,
    product_id      INT NOT NULL,
    quantity_sold   INT NOT NULL DEFAULT 1,
    line_total      DECIMAL(10,2) NOT NULL,
    CONSTRAINT fk_saleitem_sale FOREIGN KEY (sale_id)
        REFERENCES sale(sale_id),
    CONSTRAINT fk_saleitem_product FOREIGN KEY (product_id)
        REFERENCES product(product_id),
    CONSTRAINT chk_saleitem_qty CHECK (quantity_sold > 0),
    CONSTRAINT chk_saleitem_total CHECK (line_total >= 0)
);

CREATE TABLE IF NOT EXISTS inventory_alert (
    alert_id        SERIAL PRIMARY KEY,
    product_id      INT NOT NULL,
    alert_date      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    status          VARCHAR(20) NOT NULL DEFAULT 'OPEN',
    CONSTRAINT fk_alert_product FOREIGN KEY (product_id)
        REFERENCES product(product_id),
    CONSTRAINT chk_alert_status CHECK (status IN ('OPEN', 'RESOLVED')),
    CONSTRAINT chk_alert_date CHECK (alert_date <= CURRENT_TIMESTAMP)
);

CREATE TABLE IF NOT EXISTS cash_in_txn (
    txn_id          INT PRIMARY KEY,
    sender_number   VARCHAR(11) NOT NULL,
    CONSTRAINT fk_cashin_txn FOREIGN KEY (txn_id)
        REFERENCES gcash_txn(txn_id),
    CONSTRAINT chk_cashin_number_len CHECK (char_length(sender_number) = 11),
    CONSTRAINT chk_cashin_number_prefix CHECK (sender_number LIKE '09%')
);

CREATE TABLE IF NOT EXISTS cash_out_txn (
    txn_id          INT PRIMARY KEY,
    receiver_number VARCHAR(11) NOT NULL,
    CONSTRAINT fk_cashout_txn FOREIGN KEY (txn_id)
        REFERENCES gcash_txn(txn_id),
    CONSTRAINT chk_cashout_number_len CHECK (char_length(receiver_number) = 11),
    CONSTRAINT chk_cashout_number_prefix CHECK (receiver_number LIKE '09%')
);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_sale_user ON sale(user_id);
CREATE INDEX IF NOT EXISTS idx_saleitem_sale ON sale_item(sale_id);
CREATE INDEX IF NOT EXISTS idx_saleitem_product ON sale_item(product_id);
CREATE INDEX IF NOT EXISTS idx_gcashtxn_user ON gcash_txn(user_id);
CREATE INDEX IF NOT EXISTS idx_alert_product ON inventory_alert(product_id);
CREATE INDEX IF NOT EXISTS idx_product_name ON product(product_name);
CREATE INDEX IF NOT EXISTS idx_sale_date ON sale(sale_date);

RESET search_path;
