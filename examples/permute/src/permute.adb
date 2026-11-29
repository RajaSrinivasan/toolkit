with Ada.Command_Line;        use Ada.Command_Line;
with Ada.Containers;
with Ada.Integer_Text_IO;     use Ada.Integer_Text_IO;
with Ada.Long_Float_Text_IO;  use Ada.Long_Float_Text_IO;
with Ada.Real_Time;           use Ada.Real_Time;
with Ada.Strings.Unbounded;
with Ada.Text_IO;             use Ada.Text_IO;

with Character_Vector_Permutations;
with Character_Vectors;
with Permutations;
with String_Permutations;
with Unbounded_String_Permutations;

procedure Permute is

   Max_Length     : constant Natural := 10;
   Warn_At_Length : constant Natural := 8;

   type Algorithm is (Lex, Heap, Sjt);
   type Seq_Kind is (String_Kind, Ustring_Kind, Vector_Kind);

   Usage : constant String :=
     "Usage: permute [-a lex|heap|sjt] [-t string|ustring|vector] [-k K] [-A] [-q] [-c] <string>";

   procedure Put_Usage is
   begin
      Put_Line (Current_Error, Usage);
      Put_Line
        (Current_Error,
         "  -a, --algorithm   lex (default: sorted order), heap, or sjt");
      Put_Line
        (Current_Error,
         "  -t, --type        sequence instantiation (default: string)");
      Put_Line
        (Current_Error,
         "  -q, --quiet       print only FIRST/LAST lines and the totals");
      Put_Line
        (Current_Error,
         "  -k, --k           arrangement length K (default: n, the full sequence)");
      Put_Line
        (Current_Error,
         "  -A, --all-lengths generate every length k = 1 .. n");
      Put_Line
        (Current_Error,
         "  -c, --compare     run all three; print P(n,k) counts, swaps, elapsed");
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

   function Image (Kind : Seq_Kind) return String is
   begin
      case Kind is
         when String_Kind  => return "string";
         when Ustring_Kind => return "ustring";
         when Vector_Kind  => return "vector";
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

   function Parse_Kind (Name : String) return Seq_Kind is
   begin
      if Name = "string" then
         return String_Kind;
      elsif Name = "ustring" then
         return Ustring_Kind;
      elsif Name = "vector" then
         return Vector_Kind;
      else
         raise Constraint_Error with "unknown type: " & Name;
      end if;
   end Parse_Kind;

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

   procedure Put_Totals
     (Algo        : Algorithm;
      Kind        : Seq_Kind;
      Count, Swaps : Natural;
      K           : Natural := 0;
      All_Lengths : Boolean := False;
      With_Swaps  : Boolean := True)
   is
   begin
      Put (Count, Width => 0);
      if Count = 1 then
         Put (" permutation");
      else
         Put (" permutations");
      end if;
      if All_Lengths and then K = 0 then
         Put ("  all lengths");
      elsif K > 0 then
         Put ("  k=");
         Put (K, Width => 0);
      end if;
      Put ("  type=");
      Put (Image (Kind));
      Put ("  algorithm=");
      Put (Image (Algo));
      if With_Swaps then
         Put ("  swaps=");
         Put (Swaps, Width => 0);
      end if;
      New_Line;
   end Put_Totals;

   function Has_Repeated_Character (S : String) return Boolean is
   begin
      if S'Length <= 1 then
         return False;
      end if;
      for I in S'First .. S'Last - 1 loop
         for J in I + 1 .. S'Last loop
            if S (I) = S (J) then
               return True;
            end if;
         end loop;
      end loop;
      return False;
   end Has_Repeated_Character;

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

   function Identity (S : String) return String is (S);

   function Make_String (Input : String) return String is (Input);

   function Make_Ustring
     (Input : String) return Ada.Strings.Unbounded.Unbounded_String
   is (Ada.Strings.Unbounded.To_Unbounded_String (Input));

   function Make_Vector
     (Input : String) return Character_Vectors.Vector
   is
      Cap : constant Ada.Containers.Count_Type :=
        Ada.Containers.Count_Type (Natural'Max (Input'Length, 1));
      V   : Character_Vectors.Vector (Capacity => Cap);
   begin
      for C of Input loop
         V.Append (C);
      end loop;
      return V;
   end Make_Vector;

   function Vector_Image (V : Character_Vectors.Vector) return String is
      Result : String (1 .. Natural (V.Length));
      Idx    : Positive := 1;
   begin
      if Result'Length = 0 then
         return "";
      end if;
      for I in V.First_Index .. V.Last_Index loop
         Result (Idx) := V.Element (I);
         Idx          := Idx + 1;
      end loop;
      return Result;
   end Vector_Image;

   generic
      with package Perms is new Permutations (<>);
      with function To_Str (Seq : Perms.Sequence) return String;
      with function Make (Input : String) return Perms.Sequence;
   procedure Run_With
     (Algo        : Algorithm;
      Kind        : Seq_Kind;
      Input       : String;
      Quiet       : Boolean;
      K           : Natural;
      All_Lengths : Boolean);

   procedure Run_With
     (Algo        : Algorithm;
      Kind        : Seq_Kind;
      Input       : String;
      Quiet       : Boolean;
      K           : Natural;
      All_Lengths : Boolean)
   is
      Work        : constant Perms.Sequence := Make (Input);
      Grand_Count : Natural := 0;

      procedure Visit
        (Seq      : Perms.Sequence;
         Is_First : Boolean;
         Is_Last  : Boolean;
         Count    : Positive;
         Stop     : in out Boolean)
      is
         pragma Unreferenced (Stop);
         This_K : constant Natural := To_Str (Seq)'Length;
      begin
         Last_Count  := Count;
         Grand_Count := Grand_Count + 1;
         if (not Quiet) or else Is_First or else Is_Last then
            Put_Visit_Line (To_Str (Seq), Is_First, Is_Last, Count);
         end if;
         if All_Lengths and then Is_Last then
            Put_Totals
              (Algo, Kind, Count, 0, K => This_K,
               All_Lengths => False, With_Swaps => False);
         end if;
      end Visit;

      procedure Gen_Lex is new Perms.Generate (Visit);
      procedure Gen_Lex_K is new Perms.Generate_K (Visit);
      procedure Gen_Lex_All is new Perms.Generate_All (Visit);
      procedure Gen_Heap is new Perms.Generate_Heap (Visit);
      procedure Gen_Heap_K is new Perms.Generate_Heap_K (Visit);
      procedure Gen_Heap_All is new Perms.Generate_Heap_All (Visit);
      procedure Gen_Sjt is new Perms.Generate_SJT (Visit);
      procedure Gen_Sjt_K is new Perms.Generate_SJT_K (Visit);
      procedure Gen_Sjt_All is new Perms.Generate_SJT_All (Visit);
   begin
      Last_Count  := 0;
      Grand_Count := 0;
      if All_Lengths then
         case Algo is
            when Lex  => Gen_Lex_All (Work);
            when Heap => Gen_Heap_All (Work);
            when Sjt  => Gen_Sjt_All (Work);
         end case;
         Put_Totals
           (Algo, Kind, Grand_Count, Perms.Swap_Count,
            K => 0, All_Lengths => True);
      elsif K > 0 and then K < Input'Length then
         case Algo is
            when Lex  => Gen_Lex_K (Work, K);
            when Heap => Gen_Heap_K (Work, K);
            when Sjt  => Gen_Sjt_K (Work, K);
         end case;
         Put_Totals (Algo, Kind, Last_Count, Perms.Swap_Count, K => K);
      else
         -- k = n (default), including the empty n = 0 special case
         case Algo is
            when Lex  => Gen_Lex (Work);
            when Heap => Gen_Heap (Work);
            when Sjt  => Gen_Sjt (Work);
         end case;
         if K > 0 then
            Put_Totals (Algo, Kind, Last_Count, Perms.Swap_Count, K => K);
         else
            Put_Totals (Algo, Kind, Last_Count, Perms.Swap_Count);
         end if;
      end if;
   end Run_With;

   generic
      with package Perms is new Permutations (<>);
      with function Make (Input : String) return Perms.Sequence;
   procedure Compare_With
     (Kind : Seq_Kind; Input : String; K : Natural; All_Lengths : Boolean);

   procedure Compare_With
     (Kind : Seq_Kind; Input : String; K : Natural; All_Lengths : Boolean)
   is
      type Row is record
         Algo    : Algorithm;
         Count   : Natural   := 0;
         Swaps   : Natural   := 0;
         Elapsed : Duration  := 0.0;
      end record;
      Rows : array (Algorithm) of Row;

      procedure Time_One (Algo : Algorithm) is
         Work        : constant Perms.Sequence := Make (Input);
         T0, T1      : Time;
         Grand_Count : Natural := 0;

         procedure Visit
           (Seq      : Perms.Sequence;
            Is_First : Boolean;
            Is_Last  : Boolean;
            Count    : Positive;
            Stop     : in out Boolean)
         is
            pragma Unreferenced (Seq, Is_First, Is_Last, Count, Stop);
         begin
            Grand_Count       := Grand_Count + 1;
            Rows (Algo).Count := Grand_Count;
         end Visit;

         procedure Gen_Lex is new Perms.Generate (Visit);
         procedure Gen_Lex_K is new Perms.Generate_K (Visit);
         procedure Gen_Lex_All is new Perms.Generate_All (Visit);
         procedure Gen_Heap is new Perms.Generate_Heap (Visit);
         procedure Gen_Heap_K is new Perms.Generate_Heap_K (Visit);
         procedure Gen_Heap_All is new Perms.Generate_Heap_All (Visit);
         procedure Gen_Sjt is new Perms.Generate_SJT (Visit);
         procedure Gen_Sjt_K is new Perms.Generate_SJT_K (Visit);
         procedure Gen_Sjt_All is new Perms.Generate_SJT_All (Visit);
      begin
         Rows (Algo).Algo := Algo;
         T0               := Clock;
         if All_Lengths then
            case Algo is
               when Lex  => Gen_Lex_All (Work);
               when Heap => Gen_Heap_All (Work);
               when Sjt  => Gen_Sjt_All (Work);
            end case;
         elsif K > 0 and then K < Input'Length then
            case Algo is
               when Lex  => Gen_Lex_K (Work, K);
               when Heap => Gen_Heap_K (Work, K);
               when Sjt  => Gen_Sjt_K (Work, K);
            end case;
         else
            case Algo is
               when Lex  => Gen_Lex (Work);
               when Heap => Gen_Heap (Work);
               when Sjt  => Gen_Sjt (Work);
            end case;
         end if;
         T1                  := Clock;
         Rows (Algo).Swaps   := Perms.Swap_Count;
         Rows (Algo).Elapsed := To_Duration (T1 - T0);
      end Time_One;

      procedure Put_Ms (D : Duration) is
         Ms : constant Long_Float := Long_Float (D) * 1_000.0;
      begin
         Put (Ms, Fore => 8, Aft => 3, Exp => 0);
         Put (" ms");
      end Put_Ms;
      procedure Put_Count_Table is
         N     : constant Natural := Input'Length;
         Total : Long_Long_Integer := 0;
         P     : Long_Long_Integer;
         Lo    : Natural;
         Hi    : Natural;
      begin
         Put_Line ("k          P(n,k)");
         if All_Lengths then
            Lo := 1;
            Hi := N;
         elsif K > 0 then
            Lo := K;
            Hi := K;
         else
            Lo := N;
            Hi := N;
         end if;
         if N = 0 and then not All_Lengths then
            Put ("        0");
            Put ("          1");
            New_Line;
            Put_Line ("total               1");
            return;
         end if;
         for Len in Lo .. Hi loop
            if Len = 0 then
               P := 1;
            else
               P := Perms.Arrangements (N, Len);
            end if;
            Total := Total + P;
            Put (Len, Width => 9);
            Put (Natural (P), Width => 11);
            New_Line;
         end loop;
         Put ("total    ");
         Put (Natural (Total), Width => 11);
         New_Line;
      end Put_Count_Table;
   begin
      Put (Current_Output, "type=");
      Put_Line (Image (Kind));
      Put_Count_Table;
      for Algo in Algorithm loop
         Time_One (Algo);
      end loop;

      Put_Line ("algorithm    count      swaps         elapsed");
      for Algo in Algorithm loop
         Put (Image (Algo));
         for K in Image (Algo)'Length + 1 .. 12 loop
            Put (' ');
         end loop;
         Put (Rows (Algo).Count, Width => 8);
         Put (Rows (Algo).Swaps, Width => 11);
         Put ("  ");
         Put_Ms (Rows (Algo).Elapsed);
         New_Line;
      end loop;
   end Compare_With;

   procedure Run_String is new Run_With
     (Perms  => String_Permutations,
      To_Str => Identity,
      Make   => Make_String);

   procedure Run_Ustring is new Run_With
     (Perms  => Unbounded_String_Permutations,
      To_Str => Ada.Strings.Unbounded.To_String,
      Make   => Make_Ustring);

   procedure Run_Vector is new Run_With
     (Perms  => Character_Vector_Permutations,
      To_Str => Vector_Image,
      Make   => Make_Vector);

   procedure Compare_String is new Compare_With
     (Perms => String_Permutations, Make => Make_String);

   procedure Compare_Ustring is new Compare_With
     (Perms => Unbounded_String_Permutations, Make => Make_Ustring);

   procedure Compare_Vector is new Compare_With
     (Perms => Character_Vector_Permutations, Make => Make_Vector);

   function Equals_Option (Arg, Short, Long : String) return Boolean is
   begin
      return Arg = Short or else Arg = Long;
   end Equals_Option;

   function Prefixed
     (Arg : String; Prefix : String; Rest : out Natural) return Boolean
   is
   begin
      if Arg'Length > Prefix'Length
        and then Arg (Arg'First .. Arg'First + Prefix'Length - 1) = Prefix
      then
         Rest := Arg'First + Prefix'Length;
         return True;
      end if;
      Rest := Arg'First;
      return False;
   end Prefixed;

   Algo         : Algorithm := Lex;
   Kind         : Seq_Kind  := String_Kind;
   Quiet        : Boolean   := False;
   Do_Compare   : Boolean   := False;
   All_Lengths  : Boolean   := False;
   K_Set        : Boolean   := False;
   K_Val        : Natural   := 0;
   Have_Input   : Boolean   := False;
   Input_Index  : Natural   := 0;
   I           : Positive  := 1;
   Show_Help   : Boolean   := False;
   After       : Natural;
begin
   while I <= Argument_Count loop
      declare
         Arg : constant String := Argument (I);
      begin
         if Arg = "-h" or else Arg = "--help" then
            Show_Help := True;
            I         := I + 1;
         elsif Equals_Option (Arg, "-q", "--quiet") then
            Quiet := True;
            I     := I + 1;
         elsif Equals_Option (Arg, "-c", "--compare") then
            Do_Compare := True;
            I          := I + 1;
         elsif Equals_Option (Arg, "-A", "--all-lengths") then
            All_Lengths := True;
            I           := I + 1;
         elsif Equals_Option (Arg, "-a", "--algorithm") then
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
         elsif Prefixed (Arg, "-a=", After) then
            begin
               Algo := Parse_Algorithm (Arg (After .. Arg'Last));
            exception
               when Constraint_Error =>
                  Fail ("unknown algorithm: " & Arg (After .. Arg'Last));
                  return;
            end;
            I := I + 1;
         elsif Prefixed (Arg, "--algorithm=", After) then
            begin
               Algo := Parse_Algorithm (Arg (After .. Arg'Last));
            exception
               when Constraint_Error =>
                  Fail ("unknown algorithm: " & Arg (After .. Arg'Last));
                  return;
            end;
            I := I + 1;
         elsif Equals_Option (Arg, "-t", "--type") then
            if I = Argument_Count then
               Fail ("missing argument for " & Arg);
               return;
            end if;
            begin
               Kind := Parse_Kind (Argument (I + 1));
            exception
               when Constraint_Error =>
                  Fail ("unknown type: " & Argument (I + 1));
                  return;
            end;
            I := I + 2;
         elsif Prefixed (Arg, "-t=", After) then
            begin
               Kind := Parse_Kind (Arg (After .. Arg'Last));
            exception
               when Constraint_Error =>
                  Fail ("unknown type: " & Arg (After .. Arg'Last));
                  return;
            end;
            I := I + 1;
         elsif Prefixed (Arg, "--type=", After) then
            begin
               Kind := Parse_Kind (Arg (After .. Arg'Last));
            exception
               when Constraint_Error =>
                  Fail ("unknown type: " & Arg (After .. Arg'Last));
                  return;
            end;
            I := I + 1;
         elsif Equals_Option (Arg, "-k", "--k") then
            if I = Argument_Count then
               Fail ("missing argument for " & Arg);
               return;
            end if;
            begin
               K_Val := Natural'Value (Argument (I + 1));
               K_Set := True;
            exception
               when Constraint_Error =>
                  Fail ("invalid k: " & Argument (I + 1));
                  return;
            end;
            I := I + 2;
         elsif Prefixed (Arg, "-k=", After) then
            begin
               K_Val := Natural'Value (Arg (After .. Arg'Last));
               K_Set := True;
            exception
               when Constraint_Error =>
                  Fail ("invalid k: " & Arg (After .. Arg'Last));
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
         Put_Line (Current_Error, " (10! = 3628800 permutations)");
         Set_Exit_Status (Failure);
         return;
      end if;

      if Has_Repeated_Character (Input) then
         Put_Line
           (Current_Error,
            "refused: input has repeated characters; each element must be unique");
         Set_Exit_Status (Failure);
         return;
      end if;

      Warn_If_Long (Input'Length);

      declare
         N        : constant Natural := Input'Length;
         K        : Natural;
         Use_All  : constant Boolean := All_Lengths;
      begin
         if Use_All then
            K := 0;
         elsif K_Set then
            if K_Val = 0 or else K_Val > N then
               Put (Current_Error, "refused: k must be between 1 and ");
               Put (Current_Error, N, Width => 0);
               Put_Line (Current_Error, " (the input length)");
               Set_Exit_Status (Failure);
               return;
            end if;
            K := K_Val;
         else
            K := N;  -- default; 0 for the empty-input special case
         end if;

         if Do_Compare then
            case Kind is
               when String_Kind  => Compare_String (Kind, Input, K, Use_All);
               when Ustring_Kind => Compare_Ustring (Kind, Input, K, Use_All);
               when Vector_Kind  => Compare_Vector (Kind, Input, K, Use_All);
            end case;
         else
            case Kind is
               when String_Kind =>
                  Run_String (Algo, Kind, Input, Quiet, K, Use_All);
               when Ustring_Kind =>
                  Run_Ustring (Algo, Kind, Input, Quiet, K, Use_All);
               when Vector_Kind =>
                  Run_Vector (Algo, Kind, Input, Quiet, K, Use_All);
            end case;
         end if;
      end;
   end;
end Permute;
