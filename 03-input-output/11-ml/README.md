# Задание 11. ML — Отчёт о многострочных фрагментах в кавычках

Программа читает текстовый файл и находит фрагменты в двойных кавычках,
**захватывающие несколько строк**. Для каждого такого фрагмента выводит
начальную и конечную строку и длину (число символов содержимого между
кавычками, включая переводы строк). Отдельно фиксирует **незакрытые
кавычки** — строку, где кавычка открыта и не закрыта до конца файла.
Отчёт дублируется в файл `quotes_report.txt`.

## Запуск

### MLton (рекомендуется)

    mlton -output quotes_report src/11-ml-quotes-report.sml
    ./quotes_report
    # или с явным именем файла
    ./quotes_report path/to/file.txt

### SML/NJ

    sml src/11-ml-quotes-report.sml
    # или
    sml -m sources.mlb    # если используете MLB-описание

### Poly/ML

    poly --script src/11-ml-quotes-report.sml

При запуске без аргументов и при отсутствии `quotes_input.txt` программа
сама создаст демо-файл с несколькими многострочными фрагментами и одной
незакрытой кавычкой.

## Ожидаемый вывод

    File not found, generated demo: quotes_input.txt
    === Multi-line quoted fragments ===

      Fragment 1: lines 3-5, length 38 chars
      Fragment 2: lines 7-8, length 19 chars

    === Unclosed quotes ===
      Opened at line 9, never closed

    Summary: 2 multi-line fragment(s), 1 unclosed quote(s)
    Report written to quotes_report.txt


## Идея решения

### Конечный автомат с состоянием

Проходим содержимое файла **посимвольно**, поддерживая:

- `i` — текущая позиция в строке,
- `line` — номер строки (инкрементируется на `\n`),
- `inside : bool` — открыта ли кавычка,
- `startLine` / `startPos` — где кавычка открылась,
- `frags` — накопленный список многострочных фрагментов.

На каждом символе:

| Символ | Состояние `inside` | Действие                                            |
|--------|--------------------|-----------------------------------------------------|
| `"`    | `false`            | Открыть кавычку: `inside=true`, `startLine=line`, `startPos=i+1` |
| `"`    | `true`             | Закрыть: `endLine=line`, `len = i − startPos`; если `startLine < endLine` — добавить `{startLine, endLine, len}` в список |
| `\n`   | любое              | `line ← line + 1`                                   |
| иначе  | любое              | ничего                                              |

### Многострочность

Фрагмент считается многострочным, если **начальная и конечная строки
различаются** (`startLine < endLine`). Однострочные фрагменты
(`startLine = endLine`) не попадают в отчёт — они не интересуют задание.

### Длина

`len = i − startPos`, где `i` — позиция закрывающей кавычки, `startPos` —
позиция сразу после открывающей. Это число символов **содержимого между
кавычками** (переводы строк учитываются — они входят в длину). Если
хочется длина «с кавычками» — прибавить 2; если без переводов строк —
нужно было бы дополнительно их не считать.

### Незакрытая кавычка

После завершения обхода, если `inside = true`, — сохраняем
`unclosed = SOME startLine`. Если `inside = false` — `unclosed = NONE`.

### Формат вывода

Строки собираются в список и склеиваются через `join "\n"` (своя функция —
`String.concatWith` есть не везде). Один и тот же текст печатается в
консоль и пишется в `quotes_report.txt`.

## Проверка (демо-файл)

Демо-файл (`quotes_input.txt`, 11 строк):

    Line 1: Plain text without any quotes
    Line 2: Here "single line quote" is short
    Line 3: Now start "multi
    Line 4: line content continues
    Line 5: over here" end of fragment
    Line 6: Another text between
    Line 7: Another "cross-line
    Line 8: fragment" example
    Line 9: And finally "unclosed at end
    Line 10: still open to the end
    Line 11: more text here too

### Разбор

| Фрагмент                  | Строки | Длина (содержимое) | Комментарий                        |
|---------------------------|--------|--------------------|------------------------------------|
| `"single line quote"`     | 2-2    | —                  | однострочный → **не** в отчёте     |
| `"multi … over here"`     | 3-5    | `5+1+22+1+9 = 38`  | многострочный → Fragment 1         |
| `"cross-line … fragment"` | 7-8    | `10+1+8 = 19`      | многострочный → Fragment 2         |
| `"unclosed at end …`      | 9-11   | —                  | незакрыта → раздел «Unclosed»      |

### Итог

    2 multi-line fragment(s), 1 unclosed quote(s)

Совпадает с выводом программы.

