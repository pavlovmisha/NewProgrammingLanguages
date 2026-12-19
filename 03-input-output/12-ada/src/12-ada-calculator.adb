-----------------------------------------------------------------------------
-- Задание 12. Ada — Калькулятор с чтением команд из файла.
--
-- Читает из файла commands.txt строки вида "a op b" (op ∈ {+, -, *, /}),
-- вычисляет результат каждой операции и записывает в results.txt.
-- Результаты дублируются в консоль.
-- Ошибки: деление на ноль и некорректный формат строки — диагностика
-- записывается в тот же выходной файл и в консоль.
-----------------------------------------------------------------------------
with Ada.Text_IO;            use Ada.Text_IO;
with Ada.Long_Float_Text_IO; use Ada.Long_Float_Text_IO;
with Ada.Strings;            use Ada.Strings;
with Ada.Strings.Fixed;      use Ada.Strings.Fixed;

procedure Calculator is

   Input_Name  : constant String := "commands.txt";
   Output_Name : constant String := "results.txt";

   In_F  : File_Type;
   Out_F : File_Type;

   ---------------------------------------------------------------------
   -- Демо-набор (если входного файла нет)
   ---------------------------------------------------------------------
   procedure Generate_Demo is
      F : File_Type;
   begin
      Create (F, Out_File, Input_Name);
      Put_Line (F, "10 + 20");
      Put_Line (F, "100 - 45");
      Put_Line (F, "6 * 7");
      Put_Line (F, "22 / 7");
      Put_Line (F, "5 / 0");
      Put_Line (F, "10 +");
      Put_Line (F, "abc * 3");
      Put_Line (F, "1.5 + 2.5");
      Put_Line (F, "3.14 * 2");
      Put_Line (F, "100 / 4");
      Put_Line (F, "not a valid line at all");
      Put_Line (F, "-5 * -3");
      Close (F);
   end Generate_Demo;

   function Exists (Name : String) return Boolean is
      F : File_Type;
   begin
      Open (F, In_File, Name);
      Close (F);
      return True;
   exception
      when Name_Error => return False;
   end Exists;

   function Img (N : Natural) return String is
   begin
      return Trim (Natural'Image (N), Both);
   end Img;

   function Format_Float (V : Long_Float) return String is
      S : String (1 .. 64);
   begin
      Put (S, V, Aft => 4, Exp => 0);
      return Trim (S, Both);
   end Format_Float;

   procedure Report (S : String) is
   begin
      Put_Line (Out_F, S);
      Put_Line (S);
   end Report;

   Line_No : Natural := 0;

begin
   if not Exists (Input_Name) then
      Put_Line ("File " & Input_Name & " not found — generating demo");
      Generate_Demo;
   end if;

   Open (In_F, In_File, Input_Name);
   Create (Out_F, Out_File, Output_Name);

   while not End_Of_File (In_F) loop
      declare
         Line   : constant String := Get_Line (In_F);
         S      : constant String := Trim (Line, Both);
         N      : Natural := 0;
         Tokens : array (1 .. 4) of String (1 .. 64) := (others => (others => ' '));
         TLens  : array (1 .. 4) of Natural := (others => 0);
         I      : Positive := S'First;
         Extra  : Boolean := False;
      begin
         Line_No := Line_No + 1;

         -- Токенизация по пробелам/табуляциям (не более 4 токенов)
         while I <= S'Last loop
            while I <= S'Last and then (S (I) = ' ' or else S (I) = ASCII.HT) loop
               I := I + 1;
            end loop;
            exit when I > S'Last;
            N := N + 1;
            if N > 4 then
               Extra := True;
               exit;
            end if;
            while I <= S'Last and then S (I) /= ' ' and then S (I) /= ASCII.HT loop
               TLens (N) := TLens (N) + 1;
               if TLens (N) <= 64 then
                  Tokens (N) (TLens (N)) := S (I);
               end if;
               I := I + 1;
            end loop;
         end loop;

         if N = 0 then
            -- пустая строка — молча пропускаем
            null;
         elsif Extra or else N /= 3 then
            Report ("Line " & Img (Line_No)
                    & ": ERROR — invalid format: " & S);
         else
            declare
               Op     : constant String := Tokens (2) (1 .. TLens (2));
               A, B   : Long_Float;
               LA, LB : Positive;
               OK     : Boolean := True;
               Result : Long_Float;
            begin
               -- Первое число
               begin
                  Get (Tokens (1) (1 .. TLens (1)), A, LA);
               exception
                  when others =>
                     OK := False;
                     Report ("Line " & Img (Line_No)
                             & ": ERROR — bad number: "
                             & Tokens (1) (1 .. TLens (1)));
               end;

               -- Второе число
               if OK then
                  begin
                     Get (Tokens (3) (1 .. TLens (3)), B, LB);
                  exception
                     when others =>
                        OK := False;
                        Report ("Line " & Img (Line_No)
                                & ": ERROR — bad number: "
                                & Tokens (3) (1 .. TLens (3)));
                  end;
               end if;

               -- Операция
               if OK then
                  if Op = "+" then
                     Result := A + B;
                  elsif Op = "-" then
                     Result := A - B;
                  elsif Op = "*" then
                     Result := A * B;
                  elsif Op = "/" then
                     if B = 0.0 then
                        OK := False;
                        Report ("Line " & Img (Line_No)
                                & ": ERROR — division by zero: " & S);
                     else
                        Result := A / B;
                     end if;
                  else
                     OK := False;
                     Report ("Line " & Img (Line_No)
                             & ": ERROR — unknown operator: " & Op);
                  end if;

                  if OK then
                     Report ("Line " & Img (Line_No) & ": " & S
                             & " = " & Format_Float (Result));
                  end if;
               end if;
            end;
         end if;
      end;
   end loop;

   Close (In_F);
   Close (Out_F);
   Put_Line ("Report written to " & Output_Name);
end Calculator;