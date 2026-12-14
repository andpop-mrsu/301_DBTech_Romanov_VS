PRAGMA foreign_keys = ON;

BEGIN TRANSACTION;

CREATE TABLE employees (
    id INTEGER PRIMARY KEY,
    first_name TEXT NOT NULL,
    last_name TEXT NOT NULL,
    patronymic TEXT,
    phone TEXT NOT NULL UNIQUE,
    hire_date TEXT NOT NULL DEFAULT CURRENT_DATE,
    dismissal_date TEXT DEFAULT NULL,
    salary_percent REAL NOT NULL
        CHECK (salary_percent BETWEEN 0 AND 100),

    CHECK (
        dismissal_date IS NULL
        OR dismissal_date >= hire_date
    )
);

CREATE TABLE car_categories (
    id INTEGER PRIMARY KEY,
    name TEXT NOT NULL UNIQUE
);

CREATE TABLE services (
    id INTEGER PRIMARY KEY,
    name TEXT NOT NULL UNIQUE,
    description TEXT
);

CREATE TABLE service_prices (
    id INTEGER PRIMARY KEY,
    service_id INTEGER NOT NULL,
    category_id INTEGER NOT NULL,
    price INTEGER NOT NULL CHECK (price >= 0),
    duration INTEGER NOT NULL CHECK (duration > 0),

    UNIQUE (service_id, category_id),

    FOREIGN KEY (service_id)
        REFERENCES services(id)
        ON DELETE RESTRICT,

    FOREIGN KEY (category_id)
        REFERENCES car_categories(id)
        ON DELETE RESTRICT
);

CREATE TABLE wash_boxes (
    id INTEGER PRIMARY KEY,
    number INTEGER NOT NULL UNIQUE
        CHECK (number > 0),
    is_active INTEGER NOT NULL DEFAULT 1
        CHECK (is_active IN (0, 1))
);

CREATE TABLE customers (
    id INTEGER PRIMARY KEY,
    full_name TEXT NOT NULL,
    phone TEXT NOT NULL UNIQUE
);

CREATE TABLE appointments (
    id INTEGER PRIMARY KEY,
    customer_id INTEGER NOT NULL,
    employee_id INTEGER NOT NULL,
    box_id INTEGER NOT NULL,
    category_id INTEGER NOT NULL,
    car_number TEXT NOT NULL,
    start_time TEXT NOT NULL,
    end_time TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'scheduled'
        CHECK (status IN (
            'scheduled',
            'in_progress',
            'completed',
            'cancelled'
        )),

    CHECK (
        datetime(start_time) IS NOT NULL
        AND datetime(end_time) IS NOT NULL
        AND datetime(end_time) > datetime(start_time)
    ),

    FOREIGN KEY (customer_id)
        REFERENCES customers(id)
        ON DELETE RESTRICT,

    FOREIGN KEY (employee_id)
        REFERENCES employees(id)
        ON DELETE RESTRICT,

    FOREIGN KEY (box_id)
        REFERENCES wash_boxes(id)
        ON DELETE RESTRICT,

    FOREIGN KEY (category_id)
        REFERENCES car_categories(id)
        ON DELETE RESTRICT
);

CREATE TABLE appointment_services (
    id INTEGER PRIMARY KEY,
    appointment_id INTEGER NOT NULL,
    service_price_id INTEGER NOT NULL,
    price INTEGER NOT NULL CHECK (price >= 0),
    duration INTEGER NOT NULL CHECK (duration > 0),
    salary_percent REAL NOT NULL
        CHECK (salary_percent BETWEEN 0 AND 100),
    completed_at TEXT DEFAULT NULL,

    FOREIGN KEY (appointment_id)
        REFERENCES appointments(id)
        ON DELETE RESTRICT,

    FOREIGN KEY (service_price_id)
        REFERENCES service_prices(id)
        ON DELETE RESTRICT
);

CREATE INDEX idx_appointments_employee
    ON appointments(employee_id, start_time, end_time);

CREATE INDEX idx_appointments_box
    ON appointments(box_id, start_time, end_time);

CREATE INDEX idx_appointments_customer
    ON appointments(customer_id);

CREATE INDEX idx_appointment_services_appointment
    ON appointment_services(appointment_id);

CREATE INDEX idx_appointment_services_tariff
    ON appointment_services(service_price_id);

CREATE INDEX idx_appointment_services_completed
    ON appointment_services(completed_at);

-- Проверка новой записи
CREATE TRIGGER check_appointment_insert
BEFORE INSERT ON appointments
WHEN NEW.status != 'cancelled'
BEGIN
    SELECT RAISE(ABORT, 'Мастер недоступен')
    WHERE NOT EXISTS (
        SELECT 1
        FROM employees
        WHERE id = NEW.employee_id
          AND hire_date <= DATE(NEW.start_time)
          AND (
              dismissal_date IS NULL
              OR dismissal_date > DATE(NEW.end_time)
          )
    );

    SELECT RAISE(ABORT, 'Бокс недоступен')
    WHERE NOT EXISTS (
        SELECT 1
        FROM wash_boxes
        WHERE id = NEW.box_id
          AND is_active = 1
    );

    SELECT RAISE(ABORT, 'Бокс уже занят в указанное время')
    WHERE EXISTS (
        SELECT 1
        FROM appointments
        WHERE box_id = NEW.box_id
          AND status != 'cancelled'
          AND DATETIME(NEW.start_time) < DATETIME(end_time)
          AND DATETIME(NEW.end_time) > DATETIME(start_time)
    );

    SELECT RAISE(ABORT, 'Мастер уже занят в указанное время')
    WHERE EXISTS (
        SELECT 1
        FROM appointments
        WHERE employee_id = NEW.employee_id
          AND status != 'cancelled'
          AND DATETIME(NEW.start_time) < DATETIME(end_time)
          AND DATETIME(NEW.end_time) > DATETIME(start_time)
    );
END;


-- Проверка при изменении записи
CREATE TRIGGER check_appointment_update
BEFORE UPDATE OF employee_id, box_id, start_time,
                 end_time, status ON appointments
WHEN NEW.status != 'cancelled'
BEGIN
    SELECT RAISE(ABORT, 'Мастер недоступен')
    WHERE NOT EXISTS (
        SELECT 1
        FROM employees
        WHERE id = NEW.employee_id
          AND hire_date <= DATE(NEW.start_time)
          AND (
              dismissal_date IS NULL
              OR dismissal_date > DATE(NEW.end_time)
          )
    );

    SELECT RAISE(ABORT, 'Бокс недоступен')
    WHERE NOT EXISTS (
        SELECT 1
        FROM wash_boxes
        WHERE id = NEW.box_id
          AND is_active = 1
    );

    SELECT RAISE(ABORT, 'Бокс уже занят в указанное время')
    WHERE EXISTS (
        SELECT 1
        FROM appointments
        WHERE id != OLD.id
          AND box_id = NEW.box_id
          AND status != 'cancelled'
          AND DATETIME(NEW.start_time) < DATETIME(end_time)
          AND DATETIME(NEW.end_time) > DATETIME(start_time)
    );

    SELECT RAISE(ABORT, 'Мастер уже занят в указанное время')
    WHERE EXISTS (
        SELECT 1
        FROM appointments
        WHERE id != OLD.id
          AND employee_id = NEW.employee_id
          AND status != 'cancelled'
          AND DATETIME(NEW.start_time) < DATETIME(end_time)
          AND DATETIME(NEW.end_time) > DATETIME(start_time)
    );
END;


-- Проверка категории автомобиля при добавлении услуги
CREATE TRIGGER check_service_category_insert
BEFORE INSERT ON appointment_services
BEGIN
    SELECT RAISE(ABORT, 'Услуга не соответствует категории автомобиля')
    WHERE NOT EXISTS (
        SELECT 1
        FROM appointments AS a
        JOIN service_prices AS sp
            ON sp.category_id = a.category_id
        WHERE a.id = NEW.appointment_id
          AND sp.id = NEW.service_price_id
    );
END;


-- Проверка категории автомобиля при изменении услуги
CREATE TRIGGER check_service_category_update
BEFORE UPDATE OF appointment_id, service_price_id
ON appointment_services
BEGIN
    SELECT RAISE(ABORT, 'Услуга не соответствует категории автомобиля')
    WHERE NOT EXISTS (
        SELECT 1
        FROM appointments AS a
        JOIN service_prices AS sp
            ON sp.category_id = a.category_id
        WHERE a.id = NEW.appointment_id
          AND sp.id = NEW.service_price_id
    );
END;


-- Проверка при изменении категории автомобиля в записи
CREATE TRIGGER check_appointment_category_update
BEFORE UPDATE OF category_id ON appointments
BEGIN
    SELECT RAISE(ABORT, 'Категория автомобиля не соответствует выбранным услугам')
    WHERE EXISTS (
        SELECT 1
        FROM appointment_services AS aps
        JOIN service_prices AS sp
            ON sp.id = aps.service_price_id
        WHERE aps.appointment_id = OLD.id
          AND sp.category_id != NEW.category_id
    );
END;


-- Запрет изменения категории используемого тарифа
CREATE TRIGGER check_tariff_category_update
BEFORE UPDATE OF category_id ON service_prices
BEGIN
    SELECT RAISE(ABORT, 'Нельзя изменить категорию используемого тарифа')
    WHERE NEW.category_id != OLD.category_id
      AND EXISTS (
          SELECT 1
          FROM appointment_services
          WHERE service_price_id = OLD.id
      );
END;


-- Сохранение истории завершённых записей
CREATE TRIGGER protect_completed_appointment
BEFORE DELETE ON appointments
WHEN OLD.status = 'completed'
BEGIN
    SELECT RAISE(ABORT, 'Нельзя удалить завершённую запись');
END;


-- Сохранение истории выполненных услуг
CREATE TRIGGER protect_completed_service
BEFORE DELETE ON appointment_services
WHEN OLD.completed_at IS NOT NULL
BEGIN
    SELECT RAISE(ABORT, 'Нельзя удалить выполненную услугу');
END;

-- Проверка продолжительности при добавлении услуги
CREATE TRIGGER check_service_duration_insert
BEFORE INSERT ON appointment_services
BEGIN
    SELECT RAISE(ABORT, 'Продолжительность услуг превышает время записи')
    WHERE NEW.duration + COALESCE(
        (
            SELECT SUM(duration)
            FROM appointment_services
            WHERE appointment_id = NEW.appointment_id
        ), 0
    ) > (
        SELECT (UNIXEPOCH(end_time) - UNIXEPOCH(start_time)) / 60.0
        FROM appointments
        WHERE id = NEW.appointment_id
    );
END;


-- Проверка продолжительности при изменении услуги
CREATE TRIGGER check_service_duration_update
BEFORE UPDATE OF duration, appointment_id
ON appointment_services
BEGIN
    SELECT RAISE(ABORT, 'Продолжительность услуг превышает время записи')
    WHERE NEW.duration + COALESCE(
        (
            SELECT SUM(duration)
            FROM appointment_services
            WHERE appointment_id = NEW.appointment_id
              AND id != OLD.id
        ), 0
    ) > (
        SELECT (UNIXEPOCH(end_time) - UNIXEPOCH(start_time)) / 60.0
        FROM appointments
        WHERE id = NEW.appointment_id
    );
END;


-- Проверка при изменении времени записи
CREATE TRIGGER check_appointment_duration_update
BEFORE UPDATE OF start_time, end_time ON appointments
BEGIN
    SELECT RAISE(ABORT, 'Недостаточно времени для выполнения услуг')
    WHERE COALESCE(
        (
            SELECT SUM(duration)
            FROM appointment_services
            WHERE appointment_id = OLD.id
        ), 0
    ) > (
        (UNIXEPOCH(NEW.end_time) -
         UNIXEPOCH(NEW.start_time)) / 60.0
    );
END;


-- Запрет изменения выполненной услуги
CREATE TRIGGER protect_completed_service_update
BEFORE UPDATE ON appointment_services
WHEN OLD.completed_at IS NOT NULL
BEGIN
    SELECT RAISE(ABORT, 'Нельзя изменить выполненную услугу');
END;


-- Запрет изменения завершённой записи
CREATE TRIGGER protect_completed_appointment_update
BEFORE UPDATE ON appointments
WHEN OLD.status = 'completed'
BEGIN
    SELECT RAISE(ABORT, 'Нельзя изменить завершённую запись');
END;


-- Защита истории работы мастера
CREATE TRIGGER protect_employee_history
BEFORE UPDATE OF employee_id, status ON appointments
WHEN NEW.employee_id != OLD.employee_id
     OR NEW.status = 'cancelled'
BEGIN
    SELECT RAISE(ABORT, 'По записи уже имеются выполненные услуги')
    WHERE EXISTS (
        SELECT 1
        FROM appointment_services
        WHERE appointment_id = OLD.id
          AND completed_at IS NOT NULL
    );
END;


-- Запрет замены услуги в используемом тарифе
CREATE TRIGGER protect_tariff_service_update
BEFORE UPDATE OF service_id ON service_prices
WHEN NEW.service_id != OLD.service_id
BEGIN
    SELECT RAISE(ABORT, 'Нельзя заменить услугу в используемом тарифе')
    WHERE EXISTS (
        SELECT 1
        FROM appointment_services
        WHERE service_price_id = OLD.id
    );
END;

-- Работники автомойки
INSERT INTO employees
    (id, first_name, last_name, patronymic, phone,
     hire_date, dismissal_date, salary_percent)
VALUES
    (1, 'Алексей', 'Иванов', 'Сергеевич', 'TEST-001',
     '2025-01-15', NULL, 35),
    (2, 'Дмитрий', 'Петров', 'Андреевич', 'TEST-002',
     '2025-03-10', NULL, 40),
    (3, 'Максим', 'Сидоров', 'Олегович', 'TEST-003',
     '2025-06-01', NULL, 30),
    (4, 'Андрей', 'Смирнов', 'Игоревич', 'TEST-004',
     '2025-02-01', '2026-11-30', 45);


-- Категории автомобилей
INSERT INTO car_categories (id, name)
VALUES
    (1, 'Седан'),
    (2, 'Кроссовер'),
    (3, 'Внедорожник'),
    (4, 'Микроавтобус');


-- Предоставляемые услуги
INSERT INTO services (id, name, description)
VALUES
    (1, 'Мойка кузова', 'Наружная мойка автомобиля'),
    (2, 'Уборка салона', 'Очистка салона автомобиля'),
    (3, 'Комплексная мойка', 'Мойка кузова и салона'),
    (4, 'Полировка кузова', 'Полировка кузова автомобиля'),
    (5, 'Мойка ковриков', 'Очистка автомобильных ковриков');


-- Тарифы: стоимость в копейках, время в минутах
INSERT INTO service_prices
    (id, service_id, category_id, price, duration)
VALUES
    (1, 1, 1, 50000, 20),
    (2, 1, 2, 65000, 25),
    (3, 1, 3, 80000, 30),
    (4, 1, 4, 100000, 40),

    (5, 2, 1, 70000, 30),
    (6, 2, 2, 85000, 35),
    (7, 2, 3, 100000, 45),
    (8, 2, 4, 130000, 60),

    (9, 3, 1, 110000, 50),
    (10, 3, 2, 140000, 60),
    (11, 3, 3, 170000, 75),
    (12, 3, 4, 220000, 100),

    (13, 4, 1, 200000, 90),
    (14, 4, 2, 250000, 110),
    (15, 4, 3, 300000, 120),
    (16, 4, 4, 400000, 150),

    (17, 5, 1, 15000, 10),
    (18, 5, 2, 20000, 10),
    (19, 5, 3, 25000, 15),
    (20, 5, 4, 30000, 20);


-- Боксы автомойки
INSERT INTO wash_boxes (id, number, is_active)
VALUES
    (1, 1, 1),
    (2, 2, 1),
    (3, 3, 1),
    (4, 4, 0);


-- Клиенты
INSERT INTO customers (id, full_name, phone)
VALUES
    (1, 'Иван Николаев', 'TEST-101'),
    (2, 'Сергей Волков', 'TEST-102'),
    (3, 'Ольга Морозова', 'TEST-103'),
    (4, 'Антон Козлов', 'TEST-104'),
    (5, 'Елена Павлова', 'TEST-105'),
    (6, 'Роман Васильев', 'TEST-106');


-- Записи клиентов
INSERT INTO appointments
    (id, customer_id, employee_id, box_id,
     category_id, car_number, start_time, end_time, status)
VALUES
    (1, 1, 1, 1, 1, 'А123АА13',
     '2026-12-10 09:00:00',
     '2026-12-10 09:50:00', 'completed'),

    (2, 2, 2, 2, 3, 'В456ВВ13',
     '2026-12-10 09:00:00',
     '2026-12-10 10:15:00', 'completed'),

    (3, 3, 3, 3, 2, 'С789СС13',
     '2026-12-10 10:00:00',
     '2026-12-10 11:00:00', 'completed'),

    (4, 4, 4, 1, 1, 'Е321ЕЕ13',
     '2026-11-25 12:00:00',
     '2026-11-25 13:30:00', 'completed'),

    (5, 5, 1, 1, 4, 'К654КК13',
     '2026-12-15 10:00:00',
     '2026-12-15 11:40:00', 'scheduled'),

    (6, 6, 2, 2, 2, 'М987ММ13',
     '2026-12-15 10:00:00',
     '2026-12-15 10:25:00', 'scheduled'),

    (7, 1, 1, 1, 1, 'А123АА13',
     '2026-12-15 10:00:00',
     '2026-12-15 10:20:00', 'cancelled'),

    (8, 3, 3, 3, 2, 'С789СС13',
     '2026-12-12 15:00:00',
     '2026-12-12 15:35:00', 'in_progress');


-- Услуги в рамках записей
INSERT INTO appointment_services
    (id, appointment_id, service_price_id,
     price, duration, salary_percent, completed_at)
VALUES
    (1, 1, 1, 50000, 20, 35,
     '2026-12-10 09:20:00'),

    (2, 1, 5, 70000, 30, 35,
     '2026-12-10 09:50:00'),

    (3, 2, 11, 170000, 75, 40,
     '2026-12-10 10:15:00'),

    (4, 3, 10, 140000, 60, 30,
     '2026-12-10 11:00:00'),

    (5, 4, 13, 200000, 90, 45,
     '2026-11-25 13:30:00'),

    (6, 5, 12, 220000, 100, 35, NULL),

    (7, 6, 2, 65000, 25, 40, NULL),

    (8, 7, 1, 50000, 20, 35, NULL),

    (9, 8, 6, 85000, 35, 30, NULL);

COMMIT;