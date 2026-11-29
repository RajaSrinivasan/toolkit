with Ada.Command_Line;        use Ada.Command_Line;
with Ada.Text_IO;             use Ada.Text_IO;
with Ada.Integer_Text_IO;     use Ada.Integer_Text_IO;
with Ada.Long_Float_Text_IO;  use Ada.Long_Float_Text_IO;
with Ada.Real_Time;           use Ada.Real_Time;
with Permutations;

procedure Permute is

   Max_Length     : constant Natural := 10;
   Warn_At_Length : constant Natural := 8;

   type Algorithm is (Lex, Heap, Sjt);

   Usage : constant String :=
     "Usage: permute [-a lex|heap|sjt] [-q] [-c] <string>";

   procedure Put_Usage is
   begin
      Put_Line (Current_Error, Usage);
      Put_Line
        (Current_Error,
         "  -a, --algorithm   lex (default: distinct, sorted), heap, or sjt");
      Put_Line
        (Current_Error,
         "  -q, --quiet       print only FIRST/LAST lines and the totals");
      Put_Line
        (Current_Error,
         "  -c, --compare     run all three; print count, swaps, elapsed");
   end Put_Usage;

   procedure Fail (Message : String) is
   begin
      Put_Line (Current_Error, Message);
      Put_Usage;
      Set_Exit_Status (Failure);
   end Fail;

   function Image (Algo : Algorithm) return String is
   begin
      case Algo is
         when Lex  => return "lex";
         when Heap => return "heap";
         when Sjt  => return "sjt";
      end case;
   end Image;

   function Parse_Algorithm (Name : String) return Algorithm is
   begin
      if Name = "lex" then
         return Lex;
      elsif Name = "heap" then
         return Heap;
      elsif Name = "sjt" then
         return Sjt;
      else
         raise Constraint_Error with "unknown algorithm: " & Name;
      end if;
   end Parse_Algorithm;

   package Char_Perms is new Permutations (Character, Positive, String);

   procedure Put_Visit_Line
     (Seq : String; Is_First, Is_Last : Boolean; Count : Positive)
   is
      Tag : String (1 .. 5) := "     ";
   begin
      if Is_First and Is_Last then
         Tag := "BOTH ";
      elsif Is_First then
         Tag := "FIRST";
      elsif Is_Last then
         Tag := "LAST ";
      end if;
      Put (Count, Width => 6);
      Put ("  ");
      Put (Tag);
      Put ("  ");
      Put (Seq);
      New_Line;
   end Put_Visit_Line;

   procedure Put_Totals (Algo : Algorithm; Count : Natural) is
   begin
      Put (Count, Width => 0);
      if Count = 1 then
         Put (" permutation");
      else
         Put (" permutations");
      end if;
      Put ("  algorithm=");
      Put (Image (Algo));
      Put ("  swaps=");
      Put (Char_Perms.Swap_Count, Width => 0);
      New_Line;
   end Put_Totals;

   procedure Warn_If_Long (N : Natural) is
   begin
      if N > Max_Length then
         return;
      end if;
      if N >= Warn_At_Length then
         Put (Current_Error, "warning: length ");
         Put (Current_Error, N, Width => 0);
         Put_Line
           (Current_Error,
            " generates many permutations (8! = 40320, 9! = 362880, 10! = 3628800)");
      end if;
   end Warn_If_Long;

   Last_Count : Natural := 0;

   procedure Run
     (Algo  : Algorithm;
      Input : String;
      Quiet : Boolean)
   is
      Work : String := Input;

      procedure Visit
        (Seq      : String;
         Is_First : Boolean;
         Is_Last  : Boolean;
         Count    : Positive;
         Stop     : in out Boolean)
      is
         pragma Unreferenced (Stop);
      begin
         Last_Count := Count;
         if (not Quiet) or else Is_First or else Is_Last then
            Put_Visit_Line (Seq, Is_First, Is_Last, Count);
         end if;
      end Visit;

      procedure Gen_Lex is new Char_Perms.Generate (Visit);
      procedure Gen_Heap is new Char_Perms.Generate_Heap (Visit);
      procedure Gen_Sjt is new Char_Perms.Generate_SJT (Visit);
   begin
      Last_Count := 0;
      case Algo is
         when Lex  => Gen_Lex (Work);
         when Heap => Gen_Heap (Work);
         when Sjt  => Gen_Sjt (Work);
      end case;
      Put_Totals (Algo, Last_Count);
   end Run;

   procedure Compare (Input : String) is
      type Row is record
         Algo  : Algorithm;
         Count : Natural := 0;
         Swaps : Natural := 0;
         Elapsed : Duration := 0.0;
      end record;
      Rows : array (Algorithm) of Row;

      procedure Time_One (Algo : Algorithm) is
         Work  : String  := Input;
         T0, T1 : Time;

         procedure Visit
           (Seq      : String;
            Is_First : Boolean;
            Is_Last  : Boolean;
            Count    : Positive;
            Stop     : in out Boolean)
         is
            pragma Unreferenced (Seq, Is_First, Is_Last, Stop);
         begin
            Rows (Algo).Count := Count;
         end Visit;

         procedure Gen_Lex is new Char_Perms.Generate (Visit);
         procedure Gen_Heap is new Char_Perms.Generate_Heap (Visit);
         procedure Gen_Sjt is new Char_Perms.Generate_SJT (Visit);
      begin
         Rows (Algo).Algo := Algo;
         T0 := Clock;
         case Algo is
            when Lex  => Gen_Lex (Work);
            when Heap => Gen_Heap (Work);
            when Sjt  => Gen_Sjt (Work);
         end case;
         T1 := Clock;
         Rows (Algo).Swaps   := Char_Perms.Swap_Count;
         Rows (Algo).Elapsed := To_Duration (T1 - T0);
      end Time_One;

      procedure Put_Ms (D : Duration) is
         Ms : constant Long_Float := Long_Float (D) * 1_000.0;
      begin
         Put (Ms, Fore => 8, Aft => 3, Exp => 0);
         Put (" ms");
      end Put_Ms;
   begin
      for Algo in Algorithm loop
         Time_One (Algo);
      end loop;

      Put_Line
        ("algorithm    count      swaps         elapsed");
      for Algo in Algorithm loop
         Put (Image (Algo));
         -- pad name to 12
         for K in Image (Algo)'Length + 1 .. 12 loop
            Put (' ');
         end loop;
         Put (Rows (Algo).Count, Width => 8);
         Put (Rows (Algo).Swaps, Width => 11);
         Put ("  ");
         Put_Ms (Rows (Algo).Elapsed);
         New_Line;
      end loop;
   end Compare;

   Algo        : Algorithm := Lex;
   Quiet       : Boolean   := False;
   Do_Compare  : Boolean   := False;
   Have_Input  : Boolean   := False;
   Input_Index : Natural   := 0;
   I           : Positive  := 1;
   Show_Help   : Boolean   := False;
begin
   while I <= Argument_Count loop
      declare
         Arg : constant String := Argument (I);
      begin
         if Arg = "-h" or else Arg = "--help" then
            Show_Help := True;
            I := I + 1;
         elsif Arg = "-q" or else Arg = "--quiet" then
            Quiet := True;
            I     := I + 1;
         elsif Arg = "-c" or else Arg = "--compare" then
            Do_Compare := True;
            I          := I + 1;
         elsif Arg = "-a" or else Arg = "--algorithm" then
            if I = Argument_Count then
               Fail ("missing argument for " & Arg);
               return;
            end if;
            begin
               Algo := Parse_Algorithm (Argument (I + 1));
            exception
               when Constraint_Error =>
                  Fail ("unknown algorithm: " & Argument (I + 1));
                  return;
            end;
            I := I + 2;
         elsif Arg'Length > 3 and then Arg (Arg'First .. Arg'First + 2) = "-a="
         then
            begin
               Algo :=
                 Parse_Algorithm (Arg (Arg'First + 3 .. Arg'Last));
            exception
               when Constraint_Error =>
                  Fail ("unknown algorithm: " & Arg (Arg'First + 3 .. Arg'Last));
                  return;
            end;
            I := I + 1;
         elsif Arg'Length > 13
           and then Arg (Arg'First .. Arg'First + 12) = "--algorithm="
         then
            begin
               Algo :=
                 Parse_Algorithm (Arg (Arg'First + 13 .. Arg'Last));
            exception
               when Constraint_Error =>
                  Fail
                    ("unknown algorithm: "
                     & Arg (Arg'First + 13 .. Arg'Last));
                  return;
            end;
            I := I + 1;
         elsif Arg'Length > 0 and then Arg (Arg'First) = '-' then
            Fail ("unknown option: " & Arg);
            return;
         else
            if Have_Input then
               Fail ("only one string argument is accepted");
               return;
            end if;
            Have_Input  := True;
            Input_Index := I;
            I           := I + 1;
         end if;
      end;
   end loop;

   if Show_Help then
      Put_Usage;
      return;
   end if;

   if not Have_Input then
      Fail ("missing string argument");
      return;
   end if;

   declare
      Input : constant String := Argument (Input_Index);
   begin
      if Input'Length > Max_Length then
         Put (Current_Error, "refused: length ");
         Put (Current_Error, Input'Length, Width => 0);
         Put (Current_Error, " exceeds ");
         Put (Current_Error, Max_Length, Width => 0);
         Put_Line
           (Current_Error, " (10! = 3628800 permutations)");
         Set_Exit_Status (Failure);
         return;
      end if;

      Warn_If_Long (Input'Length);

      if Do_Compare then
         Compare (Input);
      else
         Run (Algo, Input, Quiet);
      end if;
   end;
end Permute;
