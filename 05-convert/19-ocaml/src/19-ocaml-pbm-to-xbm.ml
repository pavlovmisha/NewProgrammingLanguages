(* src/19-ocaml-pbm-to-xbm.ml *)
(* Задание 19. OCaml — PBM → XBM.
 *
 * Читает монохромный PBM-файл (формат P1, ASCII: заголовок P1, ширина,
 * высота, затем пиксели 0/1) и конвертирует его в XBM: C-массив байтов
 * в шестнадцатеричном виде с #define для ширины и высоты.
 * Биты упаковываются по 8 в байт, порядок — от младшего бита (LSB first,
 * как принято в XBM). Имя массива — из имени файла.
 * Результат пишется в image.xbm, выводятся размеры и число байт массива. *)

(* ---------------------------------------------------------------------------
 * Демо-PBM (создаётся, если входного файла нет). Картинка 8×8:
 * два «глаза» — 2×2 в верхнем и нижнем рядах.
 * ------------------------------------------------------------------------- *)
let demo_pbm =
"P1
# demo image 8x8 with two 'eyes'
8 8
0 0 0 0 0 0 0 0
0 1 1 0 0 1 1 0
0 1 1 0 0 1 1 0
0 0 0 0 0 0 0 0
0 0 0 0 0 0 0 0
0 1 1 0 0 1 1 0
0 1 1 0 0 1 1 0
0 0 0 0 0 0 0 0
"

(* ---------------------------------------------------------------------------
 * Разбор PBM P1.
 * Комментарии (# до конца строки) снимаются построчно.
 * Все токены (заголовок, размеры, пиксели) собираются в один список,
 * т.к. в P1 пиксели могут идти и в одну строку, и по одному в строке.
 * ------------------------------------------------------------------------- *)
let read_pbm filename =
  let ic = open_in filename in
  let tokens = ref [] in
  (try
     while true do
       let line = input_line ic in
       let line =
         match String.index_opt line '#' with
         | Some i -> String.sub line 0 i
         | None   -> line
       in
       String.split_on_char ' ' line
       |> List.iter (fun s ->
              let s = String.trim s in
              if s <> "" then tokens := s :: !tokens)
     done
   with End_of_file -> ());
  close_in ic;

  let tokens = List.rev !tokens in
  match tokens with
  | "P1" :: w :: h :: rest ->
      let width  = int_of_string w in
      let height = int_of_string h in
      let pixels = Array.of_list (List.map int_of_string rest) in
      let expected = width * height in
      if Array.length pixels <> expected then
        failwith (Printf.sprintf
                    "Invalid pixel count: expected %d, got %d"
                    expected (Array.length pixels));
      (width, height, pixels)
  | _ -> failwith "Not a valid P1 PBM file (missing 'P1' header)"

(* ---------------------------------------------------------------------------
 * Имя массива из имени файла: basename без расширения,
 * всё, что не [A-Za-z0-9_], заменяется на '_';
 * если получилось пусто или первый символ — цифра, добавляем '_'.
 * ------------------------------------------------------------------------- *)
let sanitize_name s =
  let n = String.map (fun c ->
      if (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
         (c >= '0' && c <= '9') || c = '_'
      then c else '_') s in
  if String.length n = 0 then "image"
  else if n.[0] >= '0' && n.[0] <= '9' then "_" ^ n
  else n

let array_name_of_file filename =
  let base = Filename.remove_extension (Filename.basename filename) in
  sanitize_name base

(* ---------------------------------------------------------------------------
 * Упаковка битов LSB-first.
 *
 *   bytes_per_row = ceil(width / 8)
 *   пиксель (x, y) → байт  y * bytes_per_row + x / 8,
 *                    бит   x mod 8   (1 lsl bit).
 *
 * PBM 0 = белый, 1 = чёрный. В XBM 0 = фон, 1 = «чернила».
 * Соответствие прямое, инверсия не нужна.
 * ------------------------------------------------------------------------- *)
let pack_bits width height pixels =
  let bpr    = (width + 7) / 8 in
  let total  = bpr * height in
  let bytes  = Array.make total 0 in
  for y = 0 to height - 1 do
    for x = 0 to width - 1 do
      if pixels.(y * width + x) <> 0 then
        let bi  = y * bpr + x / 8 in
        let bit = x mod 8 in
        bytes.(bi) <- bytes.(bi) lor (1 lsl bit)
    done
  done;
  bytes

(* ---------------------------------------------------------------------------
 * Формирование XBM-текста.
 * Байты печатаются по 12 в строке (как принято в XBM), разделены ", ".
 * ------------------------------------------------------------------------- *)
let format_xbm name width height bytes =
  let buf = Buffer.create 256 in
  Buffer.add_string buf (Printf.sprintf "#define %s_width %d\n"  name width);
  Buffer.add_string buf (Printf.sprintf "#define %s_height %d\n" name height);
  Buffer.add_string buf (Printf.sprintf "static char %s_bits[] = {\n" name);
  let n = Array.length bytes in
  Array.iteri (fun i b ->
      if i > 0 then Buffer.add_string buf ", ";
      Buffer.add_string buf (Printf.sprintf "0x%02x" b);
      if (i + 1) mod 12 = 0 && i + 1 < n then
        Buffer.add_string buf "\n  "
    ) bytes;
  Buffer.add_string buf "\n};\n";
  Buffer.contents buf

(* ---------------------------------------------------------------------------
 * main
 * ------------------------------------------------------------------------- *)
let () =
  let input_file  = if Array.length Sys.argv > 1 then Sys.argv.(1)
                    else "image.pbm" in
  let output_file = "image.xbm" in

  if not (Sys.file_exists input_file) then begin
    print_endline ("File " ^ input_file ^ " not found — generating demo");
    let oc = open_out input_file in
    output_string oc demo_pbm;
    close_out oc
  end;

  let (width, height, pixels) =
    try read_pbm input_file
    with exn ->
      prerr_endline ("Error: " ^ Printexc.to_string exn);
      exit 1
  in

  let bytes = pack_bits width height pixels in
  let name  = array_name_of_file input_file in
  let xbm   = format_xbm name width height bytes in

  let oc = open_out output_file in
  output_string oc xbm;
  close_out oc;

  Printf.printf "Dimensions: %d x %d\n" width height;
  Printf.printf "Array name: %s_bits\n" name;
  Printf.printf "Bytes in array: %d\n" (Array.length bytes);
  Printf.printf "Written to %s\n" output_file;
  print_endline "";
  print_endline ("--- Contents of " ^ output_file ^ " ---");
  print_string xbm