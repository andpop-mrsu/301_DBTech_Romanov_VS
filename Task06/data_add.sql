PRAGMA foreign_keys = ON;
BEGIN TRANSACTION;

INSERT OR IGNORE INTO occupations (name) VALUES ('student');

INSERT OR IGNORE INTO genres (name) VALUES
('Comedy'),
('Drama'),
('Sci-Fi');

INSERT INTO users
(first_name, last_name, email, gender_id, register_date, occupation_id)
VALUES
('Владислав', 'Романов', 'romanouvlad@gmail.com',
 (SELECT id FROM genders WHERE name = 'male'), CURRENT_DATE,
 (SELECT id FROM occupations WHERE name = 'student')),

('Максим', 'Шапошников', 'elprimotop13@gmail.com',
 (SELECT id FROM genders WHERE name = 'male'), CURRENT_DATE,
 (SELECT id FROM occupations WHERE name = 'student')),

('Станислав', 'Серов', 'bossofthegym@mail.ru',
 (SELECT id FROM genders WHERE name = 'male'), CURRENT_DATE,
 (SELECT id FROM occupations WHERE name = 'student')),

('Максим', 'Зиняев', 'zinyaevmax@gmail.com',
 (SELECT id FROM genders WHERE name = 'male'), CURRENT_DATE,
 (SELECT id FROM occupations WHERE name = 'student')),

('Роман', 'Бахлов', 'bahlovromchik@gmail.com',
 (SELECT id FROM genders WHERE name = 'male'), CURRENT_DATE,
 (SELECT id FROM occupations WHERE name = 'student'));

INSERT INTO movies (title, year) VALUES
('The Glass Orchard', 2024),
('Midnight at the Station', 2023),
('Beyond the Red Moon', 2025);

INSERT INTO movie_genres (movie_id, genre_id)
VALUES
(
 (SELECT id FROM movies WHERE title = 'The Glass Orchard' AND year = 2024),
 (SELECT id FROM genres WHERE name = 'Comedy')
),
(
 (SELECT id FROM movies WHERE title = 'Midnight at the Station' AND year = 2023),
 (SELECT id FROM genres WHERE name = 'Drama')
),
(
 (SELECT id FROM movies WHERE title = 'Beyond the Red Moon' AND year = 2025),
 (SELECT id FROM genres WHERE name = 'Sci-Fi')
);

INSERT INTO ratings (user_id, movie_id, rating, timestamp)
VALUES
(
 (SELECT id FROM users WHERE email = 'romanouvlad@gmail.com'),
 (SELECT id FROM movies WHERE title = 'The Glass Orchard' AND year = 2024),
 4.5, strftime('%s', 'now')
),
(
 (SELECT id FROM users WHERE email = 'romanouvlad@gmail.com'),
 (SELECT id FROM movies WHERE title = 'Midnight at the Station' AND year = 2023),
 4.0, strftime('%s', 'now')
),
(
 (SELECT id FROM users WHERE email = 'romanouvlad@gmail.com'),
 (SELECT id FROM movies WHERE title = 'Beyond the Red Moon' AND year = 2025),
 5.0, strftime('%s', 'now')
);

COMMIT;
