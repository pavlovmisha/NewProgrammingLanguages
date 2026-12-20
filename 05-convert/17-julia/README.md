# Задание 17. Julia — XML-каталог → SQL INSERT

Программа читает XML-файл с каталогом товаров
(`<product><name>..</name><price>..</price>...</product>`), **вручную**
парсит его строковыми операциями (без пакетов, с учётом вложенных тегов),
экранирует одинарные кавычки для SQL и генерирует скрипт с операторами
`INSERT INTO products (...) VALUES (...)`. Результат записывается
в `catalog.sql`; в консоль выводятся количество обработанных записей
и содержимое сгенерированного файла.

## Запуск

    julia src/17-julia-xml-catalog-to-sql.jl
    # или
    chmod +x src/17-julia-xml-catalog-to-sql.jl && ./src/17-julia-xml-catalog-to-sql.jl

При первом запуске без `catalog.xml` программа сама создаст демо-файл
из 5 товаров.

## Ожидаемый вывод

    Файл catalog.xml не найден — генерирую демо-набор.
    Обработано записей: 5
    Сгенерирован SQL: catalog.sql

    --- Содержимое catalog.sql ---
    -- Generated SQL: 5 record(s)

    INSERT INTO products (id, name, price, description, category) VALUES (1, 'Ноутбук Lenovo IdeaPad', 79999.50, 'Профессиональный ноутбук с экраном 15.6"', 'Электроника');
    INSERT INTO products (id, name, price, description, category) VALUES (2, 'Мышь Logitech O''Brien Edition', 1990.00, 'Беспроводная мышь с долгим временем работы', 'Электроника');
    INSERT INTO products (id, name, price, description, category) VALUES (3, 'Книга "Programming Julia"', 2500.00, 'Продвинутое руководство по языку Julia & экосистеме', 'Книги');
    INSERT INTO products (id, name, price, description, category) VALUES (4, 'Чайник электрический', 3500.00, 'Мощность 2 кВт, объём 1.7 л', 'Бытовая техника');
    INSERT INTO products (id, name, price, description, category) VALUES (5, 'Кресло офисное', 12990.00, 'Ортопедическое кресло с поясничной поддержкой', 'Мебель');

