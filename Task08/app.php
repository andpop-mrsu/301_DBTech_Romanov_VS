<?php
session_start();
$_SESSION['token'] ??= bin2hex(random_bytes(32));

$db = new PDO('sqlite:' . __DIR__ . '/data/car_wash.db', null, null, [
    PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
    PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC
]);
$db->exec('PRAGMA foreign_keys = ON');

function queryDb($sql, $params = []) {
    global $db;
    $statement = $db->prepare($sql);
    $statement->execute($params);
    return $statement;
}

function h($value) {
    return htmlspecialchars((string)$value, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
}

// В SQLite NOCASE не учитывает регистр кириллицы. Сравниваем позиции букв.
function nameKey($name) {
    static $weights = [];
    if (!$weights) {
        $upper = preg_split('//u', 'АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ', -1, PREG_SPLIT_NO_EMPTY);
        $lower = preg_split('//u', 'абвгдеёжзийклмнопрстуфхцчшщъыьэюя', -1, PREG_SPLIT_NO_EMPTY);
        foreach ($upper as $i => $letter) {
            $weights[$letter] = $weights[$lower[$i]] = chr(128 + $i);
        }
    }
    return strtr(strtolower($name), $weights);
}

function failRequest($status = 404) {
    http_response_code($status);
    exit('Запрос некорректен или запись не найдена.');
}

function getId($key) {
    $id = filter_input(INPUT_GET, $key, FILTER_VALIDATE_INT);
    if (!$id || $id < 1) failRequest();
    return $id;
}

// Имена таблиц и столбцов берём только из этого списка.
$sections = [
    'employees' => ['Мастера', 'мастера', [
        'last_name' => ['Фамилия', 'text'],
        'first_name' => ['Имя', 'text'],
        'phone' => ['Телефон', 'tel']
    ], 'id'],
    'shifts' => ['График', 'смену', [
        'day' => ['Дата', 'date'],
        'starts' => ['Начало', 'time'],
        'ends' => ['Окончание', 'time']
    ], 'day, starts'],
    'works' => ['Выполненные работы', 'работу', [
        'day' => ['Дата', 'date'],
        'service' => ['Услуга', 'text'],
        'price_kopecks' => ['Стоимость, ₽', 'number']
    ], 'day DESC, id DESC']
];

$table = $_GET['section'] ?? 'employees';
$action = $_GET['action'] ?? 'list';
if (!is_string($table) || !isset($sections[$table]) ||
    !in_array($action, ['list','add','edit','delete'], true)) failRequest();

[$title, $object, $fields, $order] = $sections[$table];
$isMain = $table === 'employees';
$url = 'index.php?section=' . $table;
$scope = '';
$owner = [];
if (!$isMain) {
    $employeeId = getId('employee');
    $employee = queryDb('SELECT * FROM employees WHERE id = ?', [$employeeId])->fetch();
    if (!$employee) failRequest();
    $url .= '&employee=' . $employeeId;
    $scope = ' AND employee_id = ?';
    $owner = [$employeeId];
}

function displayValue($key, $value) {
    if ($key === 'price_kopecks') return number_format($value / 100, 2, '.', '');
    return $value;
}

$values = array_fill_keys(array_keys($fields), '');
if ($action === 'edit' || $action === 'delete') {
    $id = getId('id');
    $params = array_merge([$id], $owner);
    $record = queryDb("SELECT * FROM $table WHERE id = ?$scope", $params)->fetch();
    if (!$record) failRequest();
    foreach ($fields as $key => $field) {
        $values[$key] = displayValue($key, $record[$key]);
    }
}

$error = '';
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    if ($action === 'list' || !is_string($_POST['token'] ?? null)
        || !hash_equals($_SESSION['token'], $_POST['token'])) failRequest(403);

    if ($action === 'delete') {
        queryDb("DELETE FROM $table WHERE id = ?$scope", $params);
    } else {
        foreach ($fields as $key => [$label, $type]) {
            $value = $_POST[$key] ?? '';
            if (!is_string($value)) failRequest(400);
            $values[$key] = trim($value);
        }
        $data = $values;
        if (in_array('', $values, true)) {
            $error = 'Заполните все поля.';
        } elseif ($isMain) {
            if (!preg_match('/^\+?[\d ()-]+$/D', $values['phone']) ||
                !preg_match('/^\d{6,15}$/D', preg_replace('/\D/', '', $values['phone']))) {
                $error = 'Введите телефон с 6–15 цифрами.';
            }
        } else {
            $day = $values['day'];
            $date = DateTime::createFromFormat('!Y-m-d', $day);
            if (!$date || $date->format('Y-m-d') !== $day) {
                $error = 'Проверьте дату.';
            } elseif ($table === 'shifts') {
                $time = '/^(?:[01]\d|2[0-3]):[0-5]\d$/D';
                $start = $values['starts'];
                $end = $values['ends'];
                if (!preg_match($time, $start) || !preg_match($time, $end) || $start >= $end) {
                    $error = 'Окончание смены должно быть позже начала в тот же день.';
                } elseif (queryDb('SELECT 1 FROM shifts WHERE employee_id = ? AND day = ?
                         AND starts < ? AND ends > ? AND id <> ?',
                         [$employeeId, $day, $end, $start, $id ?? 0])->fetchColumn()) {
                    $error = 'У мастера уже есть смена в это время.';
                }
            } else {
                $price = str_replace(',', '.', $values['price_kopecks']);
                if (!preg_match('/^(\d{1,9})(?:\.(\d{1,2}))?$/D', $price, $parts)) {
                    $error = 'Введите неотрицательную стоимость с точностью до копеек.';
                } else {
                    $data['price_kopecks'] = (int)$parts[1] * 100 + (int)str_pad($parts[2] ?? '', 2, '0');
                }
            }
        }

        if ($error === '') {
            if ($action === 'add') {
                if (!$isMain) $data['employee_id'] = $employeeId;
                $columns = implode(', ', array_keys($data));
                $marks = implode(', ', array_fill(0, count($data), '?'));
                queryDb("INSERT INTO $table ($columns) VALUES ($marks)", array_values($data));
            } else {
                $set = implode(' = ?, ', array_keys($data)) . ' = ?';
                queryDb("UPDATE $table SET $set WHERE id = ?$scope", array_merge(array_values($data), $params));
            }
        }
    }
    if ($error === '') {
        header('Location: ' . $url, true, 303);
        exit;
    }
}

if ($action === 'list') {
    $rows = queryDb("SELECT * FROM $table WHERE 1=1$scope ORDER BY $order", $owner)->fetchAll();
    if ($isMain) {
        usort($rows, function ($a, $b) {
            return strcmp(nameKey($a['last_name']), nameKey($b['last_name']))
                ?: strcmp(nameKey($a['first_name']), nameKey($b['first_name']))
                ?: ($a['id'] <=> $b['id']);
        });
    }
}
$buttons = ['add' => 'Добавить', 'edit' => 'Редактировать', 'delete' => 'Удалить'];
