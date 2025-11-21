-- База данных «Продажи»
-- Задание 3. Триггеры (SQLite)

PRAGMA foreign_keys = ON;

------------------------------------------------------------
-- ТАБЛИЦЫ
------------------------------------------------------------

-- Покупатели
DROP TABLE IF EXISTS customers;

CREATE TABLE customers (
    id         INTEGER PRIMARY KEY AUTOINCREMENT,
    last_name  TEXT NOT NULL,     -- фамилия
    first_name TEXT NOT NULL,     -- имя
    phone      TEXT,
    email      TEXT
);

-- Продавцы
DROP TABLE IF EXISTS sellers;

CREATE TABLE sellers (
    id         INTEGER PRIMARY KEY AUTOINCREMENT,
    last_name  TEXT NOT NULL,
    first_name TEXT NOT NULL,
    hired_at   DATE
);

-- Товары
DROP TABLE IF EXISTS products;

CREATE TABLE products (
    id       INTEGER PRIMARY KEY AUTOINCREMENT,
    name     TEXT NOT NULL,       -- наименование товара
    category TEXT,
    price    REAL NOT NULL
);

-- Продажи
DROP TABLE IF EXISTS sales;

CREATE TABLE sales (
    id          INTEGER PRIMARY KEY AUTOINCREMENT,
    customer_id INTEGER NOT NULL,
    seller_id   INTEGER NOT NULL,
    product_id  INTEGER NOT NULL,
    sale_date   DATE,
    quantity    INTEGER NOT NULL DEFAULT 1,
    total_amount REAL NOT NULL,
    FOREIGN KEY (customer_id) REFERENCES customers(id) ON DELETE CASCADE,
    FOREIGN KEY (seller_id)   REFERENCES sellers(id),
    FOREIGN KEY (product_id)  REFERENCES products(id)
);

-- Специальная таблица для фиксации совпадений по фамилии покупателей
DROP TABLE IF EXISTS customer_duplicates_log;

CREATE TABLE customer_duplicates_log (
    id                 INTEGER PRIMARY KEY AUTOINCREMENT,
    new_customer_id    INTEGER,      -- только что добавленный покупатель
    existing_customer_id INTEGER,    -- уже существующий покупатель с той же фамилией
    last_name          TEXT NOT NULL,
    logged_at          DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- Таблица «История покупок» (для переноса при удалении покупателя)
DROP TABLE IF EXISTS purchase_history;

CREATE TABLE purchase_history (
    id            INTEGER PRIMARY KEY AUTOINCREMENT,
    customer_id   INTEGER,
    seller_id     INTEGER,
    product_id    INTEGER,
    sale_date     DATE,
    quantity      INTEGER,
    total_amount  REAL,
    moved_at      DATETIME DEFAULT CURRENT_TIMESTAMP
);

------------------------------------------------------------
-- ТРИГГЕР 1
-- При добавлении нового покупателя триггер проверяет наличие
-- покупателей с такой же фамилией. При совпадении записывает
-- информацию в специальную таблицу customer_duplicates_log.
------------------------------------------------------------

DROP TRIGGER IF EXISTS trg_log_same_last_name;

CREATE TRIGGER trg_log_same_last_name
AFTER INSERT ON customers
FOR EACH ROW
WHEN EXISTS (
    SELECT 1
    FROM customers c
    WHERE c.last_name = NEW.last_name
      AND c.id <> NEW.id
)
BEGIN
    INSERT INTO customer_duplicates_log (new_customer_id, existing_customer_id, last_name)
    SELECT NEW.id, c.id, NEW.last_name
    FROM customers c
    WHERE c.last_name = NEW.last_name
      AND c.id <> NEW.id;
END;

------------------------------------------------------------
-- ТРИГГЕР 2
-- При удалении покупателя переносит его историю покупок
-- в таблицу «История покупок», после чего продажи этого
-- покупателя удаляются из таблицы sales.
------------------------------------------------------------

DROP TRIGGER IF EXISTS trg_move_history_on_delete_customer;

CREATE TRIGGER trg_move_history_on_delete_customer
AFTER DELETE ON customers
FOR EACH ROW
BEGIN
    -- Переносим все продажи покупателя в таблицу истории
    INSERT INTO purchase_history (
        customer_id, seller_id, product_id, sale_date, quantity, total_amount
    )
    SELECT
        s.customer_id,
        s.seller_id,
        s.product_id,
        s.sale_date,
        s.quantity,
        s.total_amount
    FROM sales s
    WHERE s.customer_id = OLD.id;

    -- Удаляем его продажи из основной таблицы
    DELETE FROM sales
    WHERE customer_id = OLD.id;
END;

------------------------------------------------------------
-- ТРИГГЕР 3
-- При добавлении продавца проверяет, есть ли он в таблице покупателей.
-- Если такой человек уже есть среди покупателей (совпадают фамилия и имя),
-- добавление продавца отменяется.
------------------------------------------------------------

DROP TRIGGER IF EXISTS trg_block_seller_if_customer_exists;

CREATE TRIGGER trg_block_seller_if_customer_exists
BEFORE INSERT ON sellers
FOR EACH ROW
WHEN EXISTS (
    SELECT 1
    FROM customers c
    WHERE c.last_name  = NEW.last_name
      AND c.first_name = NEW.first_name
)
BEGIN
    SELECT RAISE(ABORT, 'Нельзя добавить продавца: такой человек уже есть среди покупателей');
END;

------------------------------------------------------------
-- ТРИГГЕР 4
-- При добавлении покупателя проверяет, есть ли он в таблице продавцов.
-- Если такой человек уже есть среди продавцов, добавление покупателя
-- отменяется.
------------------------------------------------------------

DROP TRIGGER IF EXISTS trg_block_customer_if_seller_exists;

CREATE TRIGGER trg_block_customer_if_seller_exists
BEFORE INSERT ON customers
FOR EACH ROW
WHEN EXISTS (
    SELECT 1
    FROM sellers s
    WHERE s.last_name  = NEW.last_name
      AND s.first_name = NEW.first_name
)
BEGIN
    SELECT RAISE(ABORT, 'Нельзя добавить покупателя: такой человек уже есть среди продавцов');
END;

------------------------------------------------------------
-- ТРИГГЕР 5
-- Триггер не позволяет вставлять информацию о продаже таких товаров:
-- "яблоки", "груши", "сливы", "кинза".
-- Проверка выполняется по названию товара в таблице products.
------------------------------------------------------------

DROP TRIGGER IF EXISTS trg_block_forbidden_products;

CREATE TRIGGER trg_block_forbidden_products
BEFORE INSERT ON sales
FOR EACH ROW
WHEN EXISTS (
    SELECT 1
    FROM products p
    WHERE p.id = NEW.product_id
      AND LOWER(p.name) IN ('яблоки', 'груши', 'сливы', 'кинза')
)
BEGIN
    SELECT RAISE(ABORT, 'Продажа этого товара запрещена (яблоки, груши, сливы, кинза)');
END;
