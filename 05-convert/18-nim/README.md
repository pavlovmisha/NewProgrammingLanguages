# Задание 18. Nim — TOML → .env с развёрнутыми именами ключей

Программа читает TOML-файл с секциями и вложенными таблицами и преобразует
его в формат `.env`: каждый ключ получает развёрнутое имя через
подчёркивание в UPPER_CASE (`[server.http] port = 80` → `SERVER_HTTP_PORT=80`).
Поддерживаются строки, целые и вещественные числа, булевы значения и
вложенные таблицы произвольной глубины. Значения-строки выводятся
в двойных кавычках «как есть». Результат записывается в `.env`-файл и
дублируется в консоль.

## Запуск

    nim r src/18-nim-toml-to-env.nim
    # или с явными путями
    nim r src/18-nim-toml-to-env.nim config.toml .env
    # или собрать бинарь
    nim c -o:toml_to_env src/18-nim-toml-to-env.nim && ./toml_to_env

Первый аргумент — имя TOML-файла (по умолчанию `config.toml`), второй —
имя выходного `.env`-файла (по умолчанию `.env`). При первом запуске без
входного файла программа сама создаст `config.toml` с демо-набором.

## Ожидаемый вывод

    File config.toml not found — generating demo.
    Processed 12 entry/entries
    Written to .env

    --- Contents of .env ---
    # Generated from config.toml

    DATABASE_CREDENTIALS_PASSWORD="s3cr3t"
    DATABASE_CREDENTIALS_USER="admin"
    DATABASE_POOL_SIZE=10
    DATABASE_URL="postgres://localhost/db"
    SERVER_DEBUG=true
    SERVER_HOST="0.0.0.0"
    SERVER_HTTP_PORT=80
    SERVER_HTTP_TIMEOUT=30.5
    SERVER_HTTP_TLS_CERT="/etc/ssl/cert.pem"
    SERVER_HTTP_TLS_ENABLED=true
    SERVER_PORT=8080
    TITLE="TOML Example"


## Идея решения

### 1. Разбор TOML

`std/toml` возвращает `TomlValueRef` — узел дерева. Его поле `kind` —
одно из `tpkTable`, `tpkString`, `tpkInteger`, `tpkFloat`, `tpkBool`,
`tpkDatetime`, `tpkArray`. Для таблиц `tableVal` даёт
`Table[string, TomlValueRef]`; для скаляров — `stringVal`, `intVal`,
`floatVal`, `boolVal` соответственно.

`parseString(content, filename)` парсит текст и включает имя файла
в сообщения об ошибках; при синтаксической ошибке возбуждается исключение
(`TomlError`, наследник `CatchableError`), которое мы перехватываем
в `main`.

### 2. Рекурсивный flatten

Функция `flatten(data, prefix, acc)` обходит дерево сверху вниз:

- на узле-таблице перебирает ключи, для каждого строит новый префикс
  `prefix & "_" & key.toUpperAscii()` и рекурсивно вызывает себя;
- на скалярном узле добавляет в `acc` пару `(prefix, отформатированное_значение)`.

Начальный префикс — пустая строка, поэтому для ключей верхнего уровня
(`title`) получается просто `TITLE`.

### 3. Форматирование значений

| Тип TOML          | Как выводится в `.env`                  |
|-------------------|------------------------------------------|
| строка            | `KEY="value"` (в двойных кавычках)       |
| целое             | `KEY=8080`                               |
| вещественное      | `KEY=30.5`                               |
| булево            | `KEY=true` / `KEY=false`                 |

Строки выводятся в двойных кавычках — «значения в кавычках без
изменений»: содержимое строки сохраняется как есть, добавляются только
обрамляющие кавычки. Для чисел и булевых кавычки не нужны — и не
ставятся.

Массивы (`tpkArray`) и даты (`tpkDatetime`) заданием не требуются —
пропускаются (ветка `else: discard`).

### 4. Детерминированный порядок

`Table[string, TomlValueRef]` — хэш-таблица, порядок обхода не
гарантирован. Чтобы вывод был стабильным и совпадал между запусками,
на каждом уровне ключи сортируются:
`sorted(toSeq(data.tableVal.keys))`. В результате ключи внутри каждой
секции идут по алфавиту, а секции верхнего уровня — тоже (сначала
`database`, потом `server`, потом `title`).

### 5. Запись и дублирование

`writeFile(outputFile, output)` пишет текст в файл; `stdout.write(output)`
выводит ровно тот же текст в консоль (без лишнего перевода строки,
который добавил бы `echo`). Заголовок-комментарий `# Generated from …`
безвреден для `.env`-парсеров (стандартный dotenv-формат допускает
`#`-комментарии).

