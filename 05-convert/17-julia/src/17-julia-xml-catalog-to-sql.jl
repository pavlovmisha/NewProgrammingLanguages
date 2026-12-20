#!/usr/bin/env julia
# Задание 17. Julia — XML-каталог → SQL INSERT.
#
# Читает XML-файл с каталогом товаров (<product><name>..</name>...),
# парсит его ВРУЧНУЮ строковыми операциями (без пакетов), учитывая
# вложенные теги, экранирует одинарные кавычки для SQL и генерирует
# скрипт с INSERT'ами. Пишет в catalog.sql и печатает в консоль
# количество записей и содержимое сгенерированного файла.

# ---------------------------------------------------------------------------
# XML: снятие сущностей
# ---------------------------------------------------------------------------
function xml_unescape(s::AbstractString)
    s = replace(s, "&lt;"   => "<")
    s = replace(s, "&gt;"   => ">")
    s = replace(s, "&quot;" => "\"")
    s = replace(s, "&apos;" => "'")
    s = replace(s, "&#39;"  => "'")
    s = replace(s, "&#34;"  => "\"")
    s = replace(s, "&amp;"  => "&")   # именно последним, чтобы не было двойного снятия
    return String(s)
end

# ---------------------------------------------------------------------------
# SQL: экранирование одинарных кавычек
# ---------------------------------------------------------------------------
sql_escape(s::AbstractString) = replace(s, "'" => "''")

# ---------------------------------------------------------------------------
# Снятие вложенных тегов (<b>…</b> и т.п.): всё, что между < и >, выбрасываем
# ---------------------------------------------------------------------------
strip_tags(s::AbstractString) = replace(s, r"<[^>]+>" => "")

# ---------------------------------------------------------------------------
# Разбор блока <product>…</product>
# Возвращает упорядоченный список (поле => значение) в порядке появления в XML.
# ---------------------------------------------------------------------------
function parse_product_block(block::AbstractString)
    fields = Pair{String,String}[]
    # ВНИМАНИЕ: backreference \1 — PCRE-фича, поддерживается в Julia
    # [^>]* после имени тега позволяет атрибуты (<name lang="en">)
    # флаг s — чтобы . захватывал переводы строк
    for m in eachmatch(r"<(\w+)[^>]*>(.*?)</\1>"s, block)
        tag = String(m.captures[1])
        raw = String(m.captures[2])
        text = xml_unescape(strip(strip_tags(raw)))
        push!(fields, tag => text)
    end
    return fields
end

# ---------------------------------------------------------------------------
# Разбор всего каталога: ищем блоки <product …>…</product> (атрибуты допускаются)
# ---------------------------------------------------------------------------
function parse_catalog(xml::AbstractString)
    products = Vector{Pair{String,String}}[]
    for m in eachmatch(r"<product\b[^>]*>(.*?)</product>"s, xml)
        push!(products, parse_product_block(m.captures[1]))
    end
    return products
end

# ---------------------------------------------------------------------------
# Поля, которые ожидаются числовыми (не оборачиваются в кавычки)
# ---------------------------------------------------------------------------
const NUMERIC_FIELDS = Set(["id", "price", "quantity", "stock", "weight", "year"])

function sql_value(field::String, value::String)
    v = strip(value)
    if field in NUMERIC_FIELDS && tryparse(Float64, v) !== nothing
        return v                                       # 79999.50, 1, …
    else
        return "'" * sql_escape(v) * "'"              # 'строка с ''экранированием'''
    end
end

# ---------------------------------------------------------------------------
# Объединение колонок в порядке первого появления
# ---------------------------------------------------------------------------
function collect_columns(products)
    cols = String[]
    seen = Set{String}()
    for p in products
        for (k, _) in p
            if !(k in seen)
                push!(cols, k)
                push!(seen, k)
            end
        end
    end
    return cols
end

# ---------------------------------------------------------------------------
# Генерация SQL
# ---------------------------------------------------------------------------
function generate_sql(products)
    isempty(products) && return "-- no products found\n"
    cols = collect_columns(products)
    isempty(cols) && return "-- no columns found\n"

    col_list = join(cols, ", ")
    lines = ["-- Generated SQL: $(length(products)) record(s)", ""]

    for p in products
        d = Dict(p)   # для быстрого доступа по имени колонки
        vals = [haskey(d, c) ? sql_value(c, d[c]) : "NULL" for c in cols]
        push!(lines,
              "INSERT INTO products ($col_list) VALUES ($(join(vals, ", ")));")
    end

    return join(lines, "\n") * "\n"
end

# ---------------------------------------------------------------------------
# Демо-XML (если входного файла нет). Покрывает:
#   * вложенный тег <b>…</b> в description,
#   * одинарную кавычку (O'Brien) → потребует '' в SQL,
#   * XML-сущность &amp; → должна стать &,
#   * двойные кавычки внутри текста (15.6", "Programming Julia") — в SQL
#     не экранируются (это не одиночная кавычка).
# ---------------------------------------------------------------------------
const DEMO_XML = """
<?xml version="1.0" encoding="UTF-8"?>
<catalog>
  <product>
    <id>1</id>
    <name>Ноутбук Lenovo IdeaPad</name>
    <price>79999.50</price>
    <description>Профессиональный ноутбук с экраном 15.6"</description>
    <category>Электроника</category>
  </product>
  <product>
    <id>2</id>
    <name>Мышь Logitech O'Brien Edition</name>
    <price>1990.00</price>
    <description>Беспроводная мышь с <b>долгим</b> временем работы</description>
    <category>Электроника</category>
  </product>
  <product>
    <id>3</id>
    <name>Книга "Programming Julia"</name>
    <price>2500.00</price>
    <description>Продвинутое руководство по языку Julia &amp; экосистеме</description>
    <category>Книги</category>
  </product>
  <product>
    <id>4</id>
    <name>Чайник электрический</name>
    <price>3500.00</price>
    <description>Мощность 2 кВт, объём 1.7 л</description>
    <category>Бытовая техника</category>
  </product>
  <product>
    <id>5</id>
    <name>Кресло офисное</name>
    <price>12990.00</price>
    <description>Ортопедическое кресло с поясничной поддержкой</description>
    <category>Мебель</category>
  </product>
</catalog>
"""

# ---------------------------------------------------------------------------
# main
# ---------------------------------------------------------------------------
function main()
    input_file  = "catalog.xml"
    output_file = "catalog.sql"

    xml = if isfile(input_file)
        println("Читаю XML: $input_file")
        read(input_file, String)
    else
        println("Файл $input_file не найден — генерирую демо-набор.")
        write(input_file, DEMO_XML)
        DEMO_XML
    end

    products = parse_catalog(xml)
    println("Обработано записей: $(length(products))")

    sql = generate_sql(products)
    write(output_file, sql)
    println("Сгенерирован SQL: $output_file")
    println()
    println("--- Содержимое $output_file ---")
    print(sql)
end

main()