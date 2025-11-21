-- База данных «Музыкальная коллекция»
-- Задание 2. Триггеры (SQLite)

PRAGMA foreign_keys = ON;

------------------------------------------------------------
-- 1. Таблица альбомов
------------------------------------------------------------

DROP TABLE IF EXISTS albums;

CREATE TABLE albums (
    id     INTEGER PRIMARY KEY AUTOINCREMENT,
    title  TEXT NOT NULL,      -- название альбома
    artist TEXT NOT NULL,      -- исполнитель
    genre  TEXT NOT NULL,      -- музыкальный стиль
    year   INTEGER             -- год выпуска
);

------------------------------------------------------------
-- 2. Таблица архива удалённых дисков
------------------------------------------------------------

DROP TABLE IF EXISTS archive;

CREATE TABLE archive (
    id         INTEGER,        -- id удалённого диска из albums
    title      TEXT NOT NULL,
    artist     TEXT NOT NULL,
    genre      TEXT NOT NULL,
    year       INTEGER,
    deleted_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

------------------------------------------------------------
-- ТРИГГЕР 1
-- Запретить добавление уже существующего в коллекции альбома.
-- Допущение: "один и тот же альбом" = совпадают title + artist.
------------------------------------------------------------

DROP TRIGGER IF EXISTS trg_prevent_duplicate_album;

CREATE TRIGGER trg_prevent_duplicate_album
BEFORE INSERT ON albums
FOR EACH ROW
BEGIN
    SELECT
        CASE
            WHEN EXISTS (
                SELECT 1
                FROM albums a
                WHERE a.title  = NEW.title
                  AND a.artist = NEW.artist
            )
            THEN RAISE(ABORT, 'Такой альбом уже есть в коллекции')
        END;
END;

------------------------------------------------------------
-- ТРИГГЕР 2
-- Запретить добавлять в коллекцию диски группы Beatles.
-- Допущение: исполнитель записывается как 'Beatles'
-- (регистр не важен, используем LOWER()).
------------------------------------------------------------

DROP TRIGGER IF EXISTS trg_block_beatles;

CREATE TRIGGER trg_block_beatles
BEFORE INSERT ON albums
FOR EACH ROW
BEGIN
    SELECT
        CASE
            WHEN LOWER(NEW.artist) = 'beatles'
            THEN RAISE(ABORT, 'Добавление альбомов группы Beatles запрещено')
        END;
END;

------------------------------------------------------------
-- ТРИГГЕР 3
-- При удалении диска переносить информацию об удалённом диске
-- в таблицу «Архив».
------------------------------------------------------------

DROP TRIGGER IF EXISTS trg_move_deleted_to_archive;

CREATE TRIGGER trg_move_deleted_to_archive
AFTER DELETE ON albums
FOR EACH ROW
BEGIN
    INSERT INTO archive (id, title, artist, genre, year)
    VALUES (OLD.id, OLD.title, OLD.artist, OLD.genre, OLD.year);
END;

------------------------------------------------------------
-- ТРИГГЕР 4
-- Запретить добавлять в коллекцию диски музыкального стиля
-- «Dark Power Pop».
------------------------------------------------------------

DROP TRIGGER IF EXISTS trg_block_dark_power_pop;

CREATE TRIGGER trg_block_dark_power_pop
BEFORE INSERT ON albums
FOR EACH ROW
BEGIN
    SELECT
        CASE
            WHEN LOWER(NEW.genre) = 'dark power pop'
            THEN RAISE(ABORT, 'Добавление дисков жанра Dark Power Pop запрещено')
        END;
END;
