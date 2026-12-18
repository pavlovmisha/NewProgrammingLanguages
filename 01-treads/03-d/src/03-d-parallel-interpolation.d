#!/usr/bin/env rdmd
// Задание 3. D — Параллельное восстановление пропущенных отсчётов сигнала.
//
// Читает массив отсчётов (NaN = пропуск), параллельно (std.parallelism.taskPool)
// восстанавливает пропуски линейной интерполяцией между соседними известными
// значениями, пишет результат в выходной файл и печатает статистику.

import std.stdio;
import std.file;
import std.math;
import std.parallelism;
import std.range;
import std.algorithm;
import std.array;
import std.conv;
import std.format;
import std.string;

struct Gap {
    size_t left;   // индекс последнего известного слева; size_t.max = нет
    size_t right;  // индекс первого известного справа; signal.length = нет
}

/// Демо-сигнал: sin(x) с четырьмя пропусками, самый длинный — 40 точек.
void generateExample(string filename) {
    auto f = File(filename, "w");
    f.writeln("# Демо-сигнал: sin(x) с пропусками (NaN)");
    enum N = 200;
    bool[size_t] isGap;
    foreach (i; 20  .. 30 ) isGap[i] = true;   // длина 10
    foreach (i; 50  .. 60 ) isGap[i] = true;   // длина 10
    foreach (i; 100 .. 140) isGap[i] = true;   // длина 40  <- max
    foreach (i; 170 .. 180) isGap[i] = true;   // длина 10
    foreach (i; 0 .. N) {
        if (i in isGap) f.writeln("NaN");
        else f.writeln(format("%.6f", sin(i * 2.0 * PI / 50.0)));
    }
    f.close();
}

/// Чтение сигнала: числа построчно; "NaN" → double.nan; '#' — комментарий.
double[] readSignal(string filename) {
    double[] sig;
    foreach (rawLine; readText(filename).splitLines()) {
        string line = rawLine.strip;
        if (line.length == 0 || line[0] == '#') continue;
        foreach (tok; line.split()) {
            if (tok == "NaN" || tok == "nan") sig ~= double.nan;
            else sig ~= tok.to!double;
        }
    }
    return sig;
}

void main(string[] args) {
    string inputFile  = args.length > 1 ? args[1] : "signal.txt";
    string outputFile = args.length > 2 ? args[2] : "signal_restored.txt";

    if (!exists(inputFile)) {
        writeln("Файл ", inputFile, " не найден — генерирую демо-сигнал.");
        generateExample(inputFile);
    }

    double[] signal = readSignal(inputFile);
    writeln("Прочитано отсчётов: ", signal.length);

    // Индексы всех известных (не-NaN) отсчётов.
    size_t[] known;
    foreach (i, v; signal)
        if (!isNaN(v)) known ~= i;

    if (known.length == 0) {
        writeln("Ошибка: нет ни одного известного отсчёта.");
        return;
    }

    // Разбиваем на независимые группы пропусков.
    Gap[] gaps;
    if (known[0] > 0)
        gaps ~= Gap(size_t.max, known[0]);                  // ведущий
    foreach (k; 1 .. known.length)
        if (known[k] - known[k-1] > 1)
            gaps ~= Gap(known[k-1], known[k]);              // внутренний
    if (known[$-1] < signal.length - 1)
        gaps ~= Gap(known[$-1], signal.length);             // хвостовой

    writeln("Групп пропусков: ", gaps.length);

    // Параллельная обработка через глобальный taskPool.
    // Каждый Gap пишет в свой непересекающийся диапазон индексов — гонок нет.
    foreach (gapIdx; parallel(iota(gaps.length))) {
        auto g = gaps[gapIdx];
        if (g.left == size_t.max) {
            // Ведущий: заполняем первым известным значением.
            foreach (i; 0 .. g.right)
                signal[i] = signal[g.right];
        } else if (g.right == signal.length) {
            // Хвостовой: заполняем последним известным.
            foreach (i; g.left + 1 .. signal.length)
                signal[i] = signal[g.left];
        } else {
            // Внутренний: линейная интерполяция между vL и vR.
            double vL  = signal[g.left];
            double vR  = signal[g.right];
            size_t len = g.right - g.left;
            foreach (i; g.left + 1 .. g.right) {
                double t = double(i - g.left) / double(len);
                signal[i] = vL * (1.0 - t) + vR * t;
            }
        }
    }

    // Статистика.
    size_t totalRestored = 0;
    size_t maxGapLen     = 0;
    foreach (g; gaps) {
        size_t gapLen =
            g.left == size_t.max     ? g.right :
            g.right == signal.length ? signal.length - g.left - 1 :
                                       g.right - g.left - 1;
        totalRestored += gapLen;
        if (gapLen > maxGapLen) maxGapLen = gapLen;
    }

    // Запись результата.
    auto fout = File(outputFile, "w");
    foreach (i, v; signal)
        fout.writefln("%d\t%.6f", i, v);
    fout.close();

    writeln("Восстановлено точек: ", totalRestored);
    writeln("Максимальная длина непрерывного пропуска: ", maxGapLen);
    writeln("Результат записан в: ", outputFile);
}