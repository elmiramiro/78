-- База данных «Спортивный магазин»
-- Задание 1. Триггеры (SQLite)

PRAGMA foreign_keys = ON;

------------------------------------------------------------
-- 1. Таблица товаров
------------------------------------------------------------

DROP TABLE IF EXISTS products;

CREATE TABLE products (
    id       INTEGER PRIMARY KEY AUTOINCREMENT,
    name     TEXT    NOT NULL,                -- наименование товара
    category TEXT,                            -- категория товара
    price    REAL    NOT NULL,                -- цена
    quantity INTEGER NOT NULL DEFAULT 0       -- количество на складе
);

------------------------------------------------------------
-- 2. Таблица сотрудников
------------------------------------------------------------

DROP TABLE IF EXISTS employees;

CREATE TABLE employees (
    id         INTEGER PRIMARY KEY AUTOINCREMENT,
    last_name  TEXT NOT NULL,    -- фамилия
    first_name TEXT NOT NULL,    -- имя
    position   TEXT NOT NULL,    -- должность (Продавец и др.)
    hired_at   DATE,             -- дата приема
    fired_at   DATE              -- дата увольнения (если есть)
);

------------------------------------------------------------
-- 3. Таблица архива сотрудников
------------------------------------------------------------

DROP TABLE IF EXISTS employees_archive;

CREATE TABLE employees_archive (
    id          INTEGER,              -- id из employees
    last_name   TEXT NOT NULL,
    first_name  TEXT NOT NULL,
    position    TEXT NOT NULL,
    hired_at    DATE,
    fired_at    DATE,
    archived_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

------------------------------------------------------------
-- ТРИГГЕР 1
-- При добавлении нового товара:
-- если такой товар уже есть на складе и новые данные
-- (name, category, price) совпадают, то:
--   вместо добавления выполняется обновление количества.
------------------------------------------------------------

DROP TRIGGER IF EXISTS trg_products_merge;

CREATE TRIGGER trg_products_merge
BEFORE INSERT ON products
FOR EACH ROW
WHEN EXISTS (
    SELECT 1
    FROM products p
    WHERE p.name     = NEW.name
      AND p.category = NEW.category
      AND p.price    = NEW.price
)
BEGIN
    -- увеличиваем количество существующего товара
    UPDATE products
    SET quantity = quantity + NEW.quantity
    WHERE name     = NEW.name
      AND category = NEW.category
      AND price    = NEW.price;

    -- отменяем вставку новой строки
    SELECT RAISE(IGNORE);
END;

------------------------------------------------------------
-- ТРИГГЕР 2
-- При увольнении сотрудника (удалении строки из employees)
-- переносим информацию об уволенном сотруднике
-- в таблицу «Архив сотрудников» (employees_archive).
------------------------------------------------------------

DROP TRIGGER IF EXISTS trg_employee_to_archive;

CREATE TRIGGER trg_employee_to_archive
AFTER DELETE ON employees
FOR EACH ROW
BEGIN
    INSERT INTO employees_archive (
        id,
        last_name,
        first_name,
        position,
        hired_at,
        fired_at
    )
    VALUES (
        OLD.id,
        OLD.last_name,
        OLD.first_name,
        OLD.position,
        OLD.hired_at,
        OLD.fired_at
    );
END;

------------------------------------------------------------
-- ТРИГГЕР 3
-- Запрет добавления нового продавца, если количество
-- существующих продавцов БОЛЬШЕ 6.
--
-- Допущение: продавец определяется по position = 'Продавец'.
------------------------------------------------------------

DROP TRIGGER IF EXISTS trg_limit_sellers;

CREATE TRIGGER trg_limit_sellers
BEFORE INSERT ON employees
FOR EACH ROW
WHEN NEW.position = 'Продавец'
     AND (
         SELECT COUNT(*)
         FROM employees e
         WHERE e.position = 'Продавец'
     ) > 6
BEGIN
    SELECT RAISE(ABORT, 'Нельзя добавить нового продавца: количество продавцов больше 6');
END;
