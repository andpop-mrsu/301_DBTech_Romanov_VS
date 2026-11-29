
echo "1. Для каждого фильма вывести название, год выпуска, средний рейтинг и ранг по среднему рейтингу. Оставить 10 фильмов с наибольшим рейтингом."
echo "--------------------------------------------------"
sqlite3 movies_rating.db -box -echo "
SELECT
    m.title,
    m.year,
    ROUND(AVG(r.rating), 3) AS avg_rating,
    RANK() OVER (ORDER BY AVG(r.rating) DESC) AS rank_by_avg_rating
FROM movies m
LEFT JOIN ratings r ON r.movie_id = m.id
GROUP BY m.id, m.title, m.year
ORDER BY avg_rating DESC
LIMIT 10;
"
echo " "


echo "2. Выделить все жанры с помощью рекурсивного CTE, рассчитать средний рейтинг фильмов в каждом жанре и ранг жанра."
echo "--------------------------------------------------"
sqlite3 movies_rating.db -box -echo "
WITH RECURSIVE genre_split(movie_id, genre, rest) AS (
    SELECT id, '', genres || '|'
    FROM movies
    WHERE genres IS NOT NULL AND genres <> ''

    UNION ALL

    SELECT
        movie_id,
        substr(rest, 1, instr(rest, '|') - 1),
        substr(rest, instr(rest, '|') + 1)
    FROM genre_split
    WHERE rest <> ''
),
movie_genres AS (
    SELECT DISTINCT movie_id, genre
    FROM genre_split
    WHERE genre <> ''
),
genre_ratings AS (
    SELECT
        mg.genre,
        AVG(r.rating) AS avg_rating
    FROM movie_genres mg
    JOIN ratings r ON r.movie_id = mg.movie_id
    GROUP BY mg.genre
)
SELECT
    genre,
    ROUND(avg_rating, 3) AS avg_rating,
    RANK() OVER (ORDER BY avg_rating DESC) AS genre_rank
FROM genre_ratings
ORDER BY genre_rank, genre;
"
echo " "

echo "3. Посчитать количество фильмов в каждом жанре. Вывести genre и movie_count, отсортировать по убыванию количества фильмов."
echo "--------------------------------------------------"
sqlite3 movies_rating.db -box -echo "
WITH RECURSIVE genre_split(movie_id, genre, rest) AS (
    SELECT id, '', genres || '|'
    FROM movies
    WHERE genres IS NOT NULL AND genres <> ''

    UNION ALL

    SELECT movie_id,
           substr(rest, 1, instr(rest, '|') - 1),
           substr(rest, instr(rest, '|') + 1)
    FROM genre_split
    WHERE rest <> ''
)
SELECT
    genre,
    COUNT(DISTINCT movie_id) AS movie_count
FROM genre_split
WHERE genre <> ''
GROUP BY genre
ORDER BY movie_count DESC;
"
echo " "


echo "4. Найти жанры, в которых чаще всего оставляют теги. Вывести genre, tag_count и долю жанра в общем числе тегов в процентах."
echo "--------------------------------------------------"
sqlite3 movies_rating.db -box -echo "
WITH RECURSIVE genre_split(movie_id, genre, rest) AS (
    SELECT id, '', genres || '|'
    FROM movies
    WHERE genres IS NOT NULL AND genres <> ''

    UNION ALL

    SELECT movie_id,
           substr(rest, 1, instr(rest, '|') - 1),
           substr(rest, instr(rest, '|') + 1)
    FROM genre_split
    WHERE rest <> ''
),
movie_genres AS (
    SELECT DISTINCT movie_id, genre
    FROM genre_split
    WHERE genre <> ''
),
genre_tags AS (
    SELECT
        mg.genre,
        COUNT(t.id) AS tag_count
    FROM movie_genres mg
    JOIN tags t ON t.movie_id = mg.movie_id
    GROUP BY mg.genre
)
SELECT
    genre,
    tag_count,
    ROUND(
        100.0 * tag_count / (SELECT COUNT(*) FROM tags),
        2
    ) AS tag_share
FROM genre_tags
ORDER BY tag_count DESC;
"
echo " "


echo "5. Для каждого пользователя рассчитать количество оценок, средний рейтинг, дату первой и последней оценки. Вывести 10 пользователей с наибольшим количеством оценок."
echo "--------------------------------------------------"
sqlite3 movies_rating.db -box -echo "
SELECT
    user_id,
    COUNT(*) AS rating_count,
    ROUND(AVG(rating), 3) AS avg_rating,
    DATE(MIN(timestamp), 'unixepoch') AS first_rating_date,
    DATE(MAX(timestamp), 'unixepoch') AS last_rating_date
FROM ratings
GROUP BY user_id
ORDER BY rating_count DESC
LIMIT 10;
"
echo " "


echo "7. Для каждого пользователя вывести имя и последний фильм, который он оценил. Пользователи без оценок тоже должны присутствовать."
echo "--------------------------------------------------"
sqlite3 movies_rating.db -box -echo "
WITH ranked_ratings AS (
    SELECT
        user_id,
        movie_id,
        timestamp,
        ROW_NUMBER() OVER (
            PARTITION BY user_id
            ORDER BY timestamp DESC, id DESC
        ) AS rn
    FROM ratings
)
SELECT
    u.id AS user_id,
    u.name,
    m.title AS last_rated_movie_title,
    rr.timestamp AS last_rating_timestamp
FROM users u
LEFT JOIN ranked_ratings rr
    ON u.id = rr.user_id AND rr.rn = 1
LEFT JOIN movies m
    ON rr.movie_id = m.id
ORDER BY u.id;
"
echo " "
