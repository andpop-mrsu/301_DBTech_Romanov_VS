PRAGMA foreign_keys = ON;
BEGIN;
CREATE TABLE employees (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    last_name TEXT NOT NULL CHECK(trim(last_name) <> ''),
    first_name TEXT NOT NULL CHECK(trim(first_name) <> ''),
    phone TEXT NOT NULL CHECK(trim(phone) <> '')
);

CREATE TABLE shifts (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    employee_id INTEGER NOT NULL REFERENCES employees(id) ON DELETE CASCADE,
    day TEXT NOT NULL CHECK(date(day, '+0 days') IS day),
    starts TEXT NOT NULL CHECK(strftime('%H:%M', starts) IS starts AND starts < '24:00'),
    ends TEXT NOT NULL CHECK(strftime('%H:%M', ends) IS ends AND ends < '24:00'),
    CHECK(starts < ends)
);
CREATE INDEX shifts_by_employee ON shifts(employee_id, day);

CREATE TABLE works (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    employee_id INTEGER NOT NULL REFERENCES employees(id) ON DELETE CASCADE,
    day TEXT NOT NULL CHECK(date(day, '+0 days') IS day),
    service TEXT NOT NULL CHECK(trim(service) <> ''),
    price_kopecks INTEGER NOT NULL CHECK(typeof(price_kopecks) = 'integer' AND price_kopecks >= 0)
);
CREATE INDEX works_by_employee ON works(employee_id, day);

INSERT INTO employees(last_name,first_name,phone) VALUES
('Соколов','Илья','+7 900 000-01-01'),
('Волкова','Анна','+7 900 000-01-02'),
('Кузнецов','Максим','+7 900 000-01-03'),
('Белов','Денис','+7 900 000-01-04');
INSERT INTO shifts(employee_id,day,starts,ends) VALUES
(1,'2026-12-18','08:00','16:00'),(2,'2026-12-18','12:00','20:00'),
(3,'2026-12-19','08:00','16:00'),(4,'2026-12-19','10:00','18:00'),
(4,'2026-12-21','09:00','17:00');
INSERT INTO works(employee_id,day,service,price_kopecks) VALUES
(1,'2026-12-18','Мойка кузова',65000),(2,'2026-12-18','Уборка салона',85000),
(3,'2026-12-19','Мойка дисков',35000),(4,'2026-12-19','Комплексная мойка',145000),
(4,'2026-12-19','Нанесение воска',45050);
COMMIT;
