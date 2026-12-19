(* Задание 11. Standard ML — Отчёт о многострочных фрагментах в кавычках.
 *
 * Читает текстовый файл и находит фрагменты в двойных кавычках, которые
 * захватывают несколько строк. Для каждого фрагмента выводит: начальную
 * и конечную строку, длину (число символов содержимого между кавычками,
 * включая переводы строк). Отдельно фиксирует незакрытые кавычки —
 * строка, где открыта кавычка, не закрыта до конца файла.
 * Отчёт — в консоль и в файл quotes_report.txt.
 *)

(* ---------------------------------------------------------------------------
 * Файловые хелперы
 * ------------------------------------------------------------------------- *)
fun readFile filename =
  let
    val ins     = TextIO.openIn filename
    val content = TextIO.inputAll ins
    val ()      = TextIO.closeIn ins
  in content end

fun writeFile filename content =
  let
    val out = TextIO.openOut filename
    val ()  = TextIO.output(out, content)
    val ()  = TextIO.closeOut out
  in () end

fun fileExists filename =
  OS.FileSys.access(filename, []) handle _ => false

(* ---------------------------------------------------------------------------
 * Строковые хелперы
 * ------------------------------------------------------------------------- *)
fun join _   []      = ""
  | join _   [x]     = x
  | join sep (x::xs) = x ^ sep ^ join sep xs

(* ---------------------------------------------------------------------------
 * Типы
 * ------------------------------------------------------------------------- *)
type fragment = { startLine : int, endLine : int, length : int }
type report   = { frags : fragment list, unclosed : int option }

(* ---------------------------------------------------------------------------
 * Анализ содержимого
 *
 * Проходим строку по символам (i, line — текущие позиция и номер строки),
 * поддерживая состояние inside (открыта ли кавычка), startLine/startPos —
 * где кавычка открылась. При закрывающей кавычке, если startLine < endLine,
 * фиксируем многострочный фрагмент; его длина = i - startPos (содержимое
 * между кавычками, включая переводы строк).
 * ------------------------------------------------------------------------- *)
fun analyze content : report =
  let
    val n = String.size content
    fun loop (i, line, inside, startLine, startPos, frags) =
      if i >= n then
        { frags    = List.rev frags
        , unclosed = if inside then SOME startLine else NONE }
      else
        let val c = String.sub(content, i)
        in
          if c = #"\"" then
            if not inside then
              (* открывающая кавычка *)
              loop (i+1, line, true, line, i+1, frags)
            else
              (* закрывающая кавычка *)
              let
                val endLine = line
                val len     = i - startPos
                val frags'  =
                  if startLine < endLine then
                    { startLine = startLine, endLine = endLine,
                      length = len } :: frags
                  else frags
              in
                loop (i+1, line, false, ~1, ~1, frags')
              end
          else if c = #"\n" then
            loop (i+1, line+1, inside, startLine, startPos, frags)
          else
            loop (i+1, line, inside, startLine, startPos, frags)
        end
  in
    loop (0, 1, false, ~1, ~1, [])
  end

(* ---------------------------------------------------------------------------
 * Формирование отчёта
 * ------------------------------------------------------------------------- *)
fun formatReport (r : report) =
  let
    fun fragLine idx {startLine, endLine, length} =
      "  Fragment " ^ Int.toString idx
      ^ ": lines " ^ Int.toString startLine ^ "-" ^ Int.toString endLine
      ^ ", length " ^ Int.toString length ^ " chars"
    val frags = #frags r
    val fragLines =
      List.tabulate(List.length frags, fn i =>
        fragLine (i+1) (List.nth(frags, i)))
    val fragBlock =
      if null fragLines then ["  (none)"] else fragLines
    val unclosedLine = case #unclosed r of
        NONE   => "  (no unclosed quotes)"
      | SOME L => "  Opened at line " ^ Int.toString L ^ ", never closed"
    val nUnclosed = case #unclosed r of NONE => 0 | SOME _ => 1
    val summary   =
      "Summary: " ^ Int.toString (List.length frags) ^ " multi-line fragment(s), "
      ^ Int.toString nUnclosed ^ " unclosed quote(s)"
  in
    join "\n"
      ([ "=== Multi-line quoted fragments ==="
       , "" ]
       @ fragBlock
       @ [ ""
         , "=== Unclosed quotes ==="
         , unclosedLine
         , ""
         , summary ])
    ^ "\n"
  end

(* ---------------------------------------------------------------------------
 * Демо-содержимое (если входного файла нет)
 * ------------------------------------------------------------------------- *)
val demoContent =
  join "\n"
    [ "Line 1: Plain text without any quotes"
    , "Line 2: Here \"single line quote\" is short"
    , "Line 3: Now start \"multi"
    , "Line 4: line content continues"
    , "Line 5: over here\" end of fragment"
    , "Line 6: Another text between"
    , "Line 7: Another \"cross-line"
    , "Line 8: fragment\" example"
    , "Line 9: And finally \"unclosed at end"
    , "Line 10: still open to the end"
    , "Line 11: more text here too"
    , "" ]

(* ---------------------------------------------------------------------------
 * main
 * ------------------------------------------------------------------------- *)
val () =
  let
    val args      = CommandLine.arguments ()
    val inputFile = case args of
        []        => "quotes_input.txt"
      | (f :: _)  => f
    val () = if fileExists inputFile then ()
              else ( writeFile inputFile demoContent
                   ; print ("File not found, generated demo: "
                            ^ inputFile ^ "\n") )
    val content   = readFile inputFile
    val r         = analyze content
    val formatted = formatReport r
  in
    print formatted;
    writeFile "quotes_report.txt" formatted;
    print "Report written to quotes_report.txt\n"
  end