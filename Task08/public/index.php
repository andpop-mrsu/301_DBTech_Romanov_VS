<?php require __DIR__ . '/../app.php'; ?>
<!doctype html>
<html lang="ru">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title><?= h($title) ?> · Автомойка</title>
    <link rel="stylesheet" href="style.css">
</head>
<body>
<header><a href="index.php"><span>///</span> Автомойка</a></header>
<main>
    <?php if (!$isMain): ?>
        <a href="index.php">← Все мастера</a>
        <p><?= h($employee['last_name'] . ' ' . $employee['first_name']) ?></p>
    <?php endif; ?>

    <?php if ($action === 'list'): ?>
        <h1><?= h($title) ?> <small><?= count($rows) ?></small></h1>
        <?php if ($rows): ?>
            <div class="panel">
                <table>
                    <thead>
                    <tr>
                        <?php foreach ($fields as [$label]): ?>
                            <th><?= h($label) ?></th>
                        <?php endforeach; ?>
                        <th>Действия</th>
                    </tr>
                    </thead>
                    <tbody>
                    <?php foreach ($rows as $row): ?>
                        <tr>
                            <?php foreach ($fields as $key => $field): ?>
                                <td><?= h($key === 'day' ? implode('.', array_reverse(explode('-', $row[$key]))) : displayValue($key, $row[$key])) ?></td>
                            <?php endforeach; ?>
                            <td>
                                <div class="actions">
                                    <?php if ($isMain): ?>
                                        <a href="index.php?section=shifts&amp;employee=<?= $row['id'] ?>">График</a>
                                        <a href="index.php?section=works&amp;employee=<?= $row['id'] ?>">Выполненные работы</a>
                                    <?php endif; ?>
                                    <a href="<?= h($url) ?>&amp;action=edit&amp;id=<?= $row['id'] ?>">Редактировать</a>
                                    <a class="danger" href="<?= h($url) ?>&amp;action=delete&amp;id=<?= $row['id'] ?>">Удалить</a>
                                </div>
                            </td>
                        </tr>
                    <?php endforeach; ?>
                    </tbody>
                </table>
            </div>
        <?php else: ?>
            <p>Пока нет записей.</p>
        <?php endif; ?>
        <a class="button" href="<?= h($url) ?>&amp;action=add">+ Добавить</a>
    <?php else: ?>
        <h1><?= h($buttons[$action] . ' ' . $object) ?><?= $action === 'delete' ? '?' : '' ?></h1>
        <form method="post">
            <input type="hidden" name="token" value="<?= h($_SESSION['token']) ?>">
            <?php if ($error): ?>
                <p class="danger" role="alert"><?= h($error) ?></p>
            <?php endif; ?>
            <?php foreach ($fields as $key => [$label, $type]): ?>
                <?php if ($action === 'delete'): ?>
                    <p><?= h($label) ?> — <strong><?= h($values[$key]) ?></strong></p>
                <?php else: ?>
                    <label>
                        <?= h($label) ?>
                        <input type="<?= $type ?>" name="<?= $key ?>" value="<?= h($values[$key]) ?>" required
                            <?php if ($type === 'number'): ?>
                                min="0" max="999999999.99" step="0.01"
                            <?php endif; ?>>
                    </label>
                <?php endif; ?>
            <?php endforeach; ?>
            <?php if ($action === 'delete' && $isMain): ?>
                <p class="danger">Все смены и выполненные работы мастера тоже будут удалены.</p>
            <?php endif; ?>
            <div class="actions">
                <?php if ($action === 'delete'): ?>
                    <button class="remove">Удалить</button>
                <?php else: ?>
                    <button>Сохранить</button>
                <?php endif; ?>
                <a href="<?= h($url) ?>">Отмена</a>
            </div>
        </form>
    <?php endif; ?>
</main>
</body>
</html>
