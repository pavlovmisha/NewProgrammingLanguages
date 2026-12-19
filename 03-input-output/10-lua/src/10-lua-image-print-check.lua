#!/usr/bin/env lua
-- Задание 10. Lua — Проверка размеров изображений для печати.
--
-- Читает файл со списком изображений: имя, ширина и высота в пикселях,
-- желаемый формат печати (например, A4, 10x15, Letter). DPI задаётся
-- аргументом командной строки.
--
-- Для каждого изображения вычисляется физический размер в сантиметрах:
--     cm = px / DPI * 2.54
-- и сравнивается с форматом печати (с учётом ориентации: альбомная или
-- портретная). Выводится таблица «подходит / не подходит» с реальным
-- размером; результат дублируется в файл report.txt.

-- ---------------------------------------------------------------------------
-- Форматы печати: [имя] = { width_cm, height_cm }  (портретная ориентация)
-- ---------------------------------------------------------------------------
local PRINT_FORMATS = {
    ["A3"]     = { 29.7, 42.0 },
    ["A4"]     = { 21.0, 29.7 },
    ["A5"]     = { 14.8, 21.0 },
    ["A6"]     = { 10.5, 14.8 },
    ["10x15"]  = { 10.0, 15.0 },
    ["13x18"]  = { 13.0, 18.0 },
    ["Letter"] = { 21.59, 27.94 },
}

-- Допустимое отклонение (см) — «подходит», если размер не меньше
-- требуемого (перекрытие ≥ 100%) с небольшим запасом на округление.
local EPS = 0.05

-- ---------------------------------------------------------------------------
-- Аргументы: [input_file] [dpi]
-- ---------------------------------------------------------------------------
local input_file = arg[1] or "images.txt"
local dpi        = tonumber(arg[2]) or 300

if dpi <= 0 then
    io.stderr:write("Ошибка: DPI должно быть положительным числом\n")
    os.exit(2)
end

-- ---------------------------------------------------------------------------
-- Если файла нет — генерируем демо-набор
-- ---------------------------------------------------------------------------
local function file_exists(name)
    local f = io.open(name, "r")
    if f then f:close(); return true end
    return false
end

if not file_exists(input_file) then
    io.write(string.format(
        "Файл %s не найден — генерирую демо-набор (DPI = %d).\n", input_file, dpi))
    local f = assert(io.open(input_file, "w"))
    f:write([[
# имя                        ширина  высота  формат
photo_portrait.jpg           2400    3600    A4
photo_landscape.jpg          3508    2480    A4
snapshot_small.jpg            800    1200    A4
postcard_10x15.jpg           1181    1772    10x15
postcard_too_big.jpg         2362    3543    10x15
wide_banner.jpg              5000    1000    A4
a4_landscape_exact.jpg       2480    3508    A4
low_dpi_small.png             600     800    A5
perfect_letter.jpg           2550    3300    Letter
]])
    f:close()
end

-- ---------------------------------------------------------------------------
-- Разбор строки: имя + 2 целых + формат
-- ---------------------------------------------------------------------------
local function parse_line(line)
    line = line:gsub("#.*", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if line == "" then return nil end
    local name, w, h, fmt = line:match("^(%S+)%s+(%d+)%s+(%d+)%s+(%S+)$")
    if not name then
        io.stderr:write(string.format("Нераспознанная строка: %q\n", line))
        return nil
    end
    return {
        name = name,
        w    = tonumber(w),
        h    = tonumber(h),
        fmt  = fmt,
    }
end

-- ---------------------------------------------------------------------------
-- Проверка соответствия формату: с учётом обеих ориентаций
-- ---------------------------------------------------------------------------
local function fits(w_cm, h_cm, fmt_w, fmt_h)
    -- портрет: w <= fmt_w и h <= fmt_h
    local portrait  = (w_cm <= fmt_w + EPS) and (h_cm <= fmt_h + EPS)
    -- альбом:  w <= fmt_h и h <= fmt_w
    local landscape = (w_cm <= fmt_h + EPS) and (h_cm <= fmt_w + EPS)
    return portrait or landscape
end

-- ---------------------------------------------------------------------------
-- Чтение и обработка
-- ---------------------------------------------------------------------------
local images = {}
local lineno = 0
for line in assert(io.open(input_file, "r")):lines() do
    lineno = lineno + 1
    local img = parse_line(line)
    if img then
        img.line = lineno
        images[#images + 1] = img
    end
end

local rows = {}
local total   = 0
local fitted  = 0
local failed  = 0

for _, img in ipairs(images) do
    total = total + 1

    -- физический размер в сантиметрах
    local w_cm = img.w / dpi * 2.54
    local h_cm = img.h / dpi * 2.54

    local fmt = PRINT_FORMATS[img.fmt]
    local ok, note

    if not fmt then
        ok    = false
        note  = string.format("неизвестный формат %q", img.fmt)
    else
        ok   = fits(w_cm, h_cm, fmt[1], fmt[2])
        note = string.format("%.1f×%.1f см", fmt[1], fmt[2])
    end

    if ok then fitted = fitted + 1 else failed = failed + 1 end

    rows[#rows + 1] = {
        name  = img.name,
        px    = string.format("%d×%d", img.w, img.h),
        cm    = string.format("%.2f×%.2f см", w_cm, h_cm),
        fmt   = img.fmt,
        want  = note,
        ok    = ok,
    }
end

-- ---------------------------------------------------------------------------
-- Отчёт: консоль + report.txt
-- ---------------------------------------------------------------------------
local out = {}
local function emit(s) out[#out + 1] = s end

emit("=== Проверка размеров изображений для печати ===")
emit(string.format("DPI: %d    Формат: %s    Изображений: %d",
                   dpi, input_file, total))
emit("")

-- Ширины колонок
local col_name = 26
local col_px   = 12
local col_cm   = 18
local col_fmt  = 10
local col_want = 22
local col_ok   = 12

local function pad(s, w, right)
    s = tostring(s)
    if #s >= w then return s end
    local fill = string.rep(" ", w - #s)
    return right and (fill .. s) or (s .. fill)
end

emit(pad("изображение", col_name)   ..
     pad("пиксели",     col_px)     ..
     pad("физически",   col_cm)     ..
     pad("формат",      col_fmt)    ..
     pad("нужно",       col_want)   ..
     pad("статус",      col_ok))
emit(string.rep("-", col_name + col_px + col_cm + col_fmt + col_want + col_ok))

for _, r in ipairs(rows) do
    emit(pad(r.name, col_name)    ..
         pad(r.px,   col_px)      ..
         pad(r.cm,   col_cm)      ..
         pad(r.fmt,  col_fmt)     ..
         pad(r.want, col_want)    ..
         pad(r.ok and "подходит" or "НЕ подходит", col_ok))
end

emit("")
emit(string.format("Итого: %d  |  подходит: %d  |  не подходит: %d",
                   total, fitted, failed))

local report = table.concat(out, "\n") .. "\n"
io.write(report)

local fout = assert(io.open("report.txt", "w"))
fout:write(report)
fout:close()
io.write("Отчёт записан в report.txt\n")

-- Код возврата: 0 — все подходят, 1 — есть не подходящие
os.exit(failed == 0 and 0 or 1)