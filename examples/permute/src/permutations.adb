package body Permutations is

   Swaps : Natural := 0;

   function Swap_Count return Natural is
   begin
      return Swaps;
   end Swap_Count;

   function At_Off (Lo : Index_Type; Off : Natural) return Index_Type is
   begin
      return Index_Type'Val (Index_Type'Pos (Lo) + Off);
   end At_Off;

   procedure Swap (Seq : in out Sequence; I, J : Index_Type) is
      T : Element_Type;
   begin
      if I = J then
         return;
      end if;
      T := Element (Seq, I);
      Replace_Element (Seq, I, Element (Seq, J));
      Replace_Element (Seq, J, T);
      Swaps := Swaps + 1;
   end Swap;

   function Equivalent (A, B : Element_Type) return Boolean is
   begin
      return not (A < B) and then not (B < A);
   end Equivalent;

   procedure Ensure_Unique (Seq : Sequence) is
      N  : constant Natural := Length (Seq);
      Lo : Index_Type;
   begin
      if N <= 1 then
         return;
      end if;
      Lo := First (Seq);
      for I in 0 .. N - 2 loop
         for J in I + 1 .. N - 1 loop
            if Equivalent
              (Element (Seq, At_Off (Lo, I)), Element (Seq, At_Off (Lo, J)))
            then
               raise Duplicate_Element;
            end if;
         end loop;
      end loop;
   end Ensure_Unique;

   function Arrangements (N, K : Natural) return Long_Long_Integer is
      R : Long_Long_Integer := 1;
   begin
      if K > N then
         raise Invalid_K;
      end if;
      for I in 0 .. Integer (K) - 1 loop
         declare
            Term : constant Long_Long_Integer := Long_Long_Integer (N - I);
         begin
            if Term > 0 and then R > Long_Long_Integer'Last / Term then
               raise Constraint_Error with "P(n,k) does not fit in Long_Long_Integer";
            end if;
            R := R * Term;
         end;
      end loop;
      return R;
   end Arrangements;

   type Elem_Array is array (Positive range <>) of Element_Type;
   type Offset_Array is array (Positive range <>) of Natural;

   function Copy_Elements (Src : Sequence) return Elem_Array is
      N  : constant Natural := Length (Src);
      A  : Elem_Array (1 .. N);
      Lo : Index_Type;
   begin
      if N = 0 then
         return A;
      end if;
      Lo := First (Src);
      for I in 0 .. N - 1 loop
         A (I + 1) := Element (Src, At_Off (Lo, I));
      end loop;
      return A;
   end Copy_Elements;

   procedure Sort_Elems (A : in out Elem_Array) is
      J : Natural;
      T : Element_Type;
   begin
      for I in A'First + 1 .. A'Last loop
         T := A (I);
         J := I;
         while J > A'First and then T < A (J - 1) loop
            A (J) := A (J - 1);
            Swaps := Swaps + 1;
            J     := J - 1;
         end loop;
         A (J) := T;
      end loop;
   end Sort_Elems;

   function To_Sequence (A : Elem_Array) return Sequence is
      S  : Sequence := Create (A'Length);
      Lo : Index_Type;
   begin
      if A'Length = 0 then
         return S;
      end if;
      Lo := First (S);
      for I in A'Range loop
         Replace_Element (S, At_Off (Lo, I - A'First), A (I));
      end loop;
      return S;
   end To_Sequence;

   function In_Prefix
     (U : Element_Type; Arr : Elem_Array; Last : Natural) return Boolean
   is
   begin
      for I in 1 .. Last loop
         if Equivalent (Arr (I), U) then
            return True;
         end if;
      end loop;
      return False;
   end In_Prefix;

   function Next_K_Lex
     (Arr : in out Elem_Array; Universe : Elem_Array) return Boolean
   is
      K : constant Natural := Arr'Length;
   begin
      for I in reverse 1 .. K loop
         declare
            Found : Boolean := False;
            Best  : Element_Type;
         begin
            for J in Universe'Range loop
               if Arr (I) < Universe (J)
                 and then not In_Prefix (Universe (J), Arr, I - 1)
               then
                  if not Found then
                     Best  := Universe (J);
                     Found := True;
                  elsif Universe (J) < Best then
                     Best := Universe (J);
                  end if;
               end if;
            end loop;
            if Found then
               Arr (I) := Best;
               declare
                  Slot : Natural := I + 1;
               begin
                  for J in Universe'Range loop
                     exit when Slot > K;
                     if not In_Prefix (Universe (J), Arr, I) then
                        Arr (Slot) := Universe (J);
                        Slot       := Slot + 1;
                     end if;
                  end loop;
               end;
               return True;
            end if;
         end;
      end loop;
      return False;
   end Next_K_Lex;

   procedure First_Combination (C : out Offset_Array) is
   begin
      for I in C'Range loop
         C (I) := I - C'First;
      end loop;
   end First_Combination;

   function Next_Combination
     (C : in out Offset_Array; N : Natural) return Boolean
   is
      K : constant Natural := C'Length;
      I : Integer;
   begin
      I := Integer (K);
      while I >= 1 and then C (I) = N - K + I - 1 loop
         I := I - 1;
      end loop;
      if I < 1 then
         return False;
      end if;
      C (I) := C (I) + 1;
      for J in I + 1 .. Integer (K) loop
         C (J) := C (J - 1) + 1;
      end loop;
      return True;
   end Next_Combination;

   function Extract (Src : Sequence; C : Offset_Array) return Sequence is
      A  : Elem_Array (1 .. C'Length);
      Lo : constant Index_Type := First (Src);
   begin
      for I in C'Range loop
         A (I - C'First + 1) := Element (Src, At_Off (Lo, C (I)));
      end loop;
      return To_Sequence (A);
   end Extract;

   procedure Heap_Emit_All
     (Work    : in out Sequence;
      On_Perm : not null access procedure
        (S : Sequence; Stop : in out Boolean))
   is
      N    : constant Natural := Length (Work);
      Stop : Boolean          := False;
      I    : Natural;
   begin
      if N = 0 then
         return;
      end if;
      On_Perm (Work, Stop);
      if Stop or else N = 1 then
         return;
      end if;

      declare
         C  : array (0 .. N - 1) of Natural := [others => 0];
         Lo : constant Index_Type           := First (Work);
         function Off (K : Natural) return Index_Type is
         begin
            return At_Off (Lo, K);
         end Off;
      begin
         I := 0;
         while I < N loop
            if C (I) < I then
               if I mod 2 = 0 then
                  Swap (Work, Off (0), Off (I));
               else
                  Swap (Work, Off (C (I)), Off (I));
               end if;
               Stop := False;
               On_Perm (Work, Stop);
               exit when Stop;
               C (I) := C (I) + 1;
               I     := 0;
            else
               C (I) := 0;
               I     := I + 1;
            end if;
         end loop;
      end;
   end Heap_Emit_All;

   procedure SJT_Emit_All
     (Work    : in out Sequence;
      On_Perm : not null access procedure
        (S : Sequence; Stop : in out Boolean))
   is
      N    : constant Natural := Length (Work);
      Stop : Boolean          := False;
   begin
      if N = 0 then
         return;
      end if;
      if N = 1 then
         On_Perm (Work, Stop);
         return;
      end if;

      declare
         type Rank_Array is array (0 .. N - 1) of Positive;
         type Dir_Array is array (0 .. N - 1) of Integer;
         Rank       : Rank_Array;
         Dir        : Dir_Array := [others => -1];
         Lo         : constant Index_Type := First (Work);
         Mobile     : Integer;
         Neighbor   : Integer;
         Moved_Rank : Positive;

         function Off (K : Natural) return Index_Type is
         begin
            return At_Off (Lo, K);
         end Off;

         function Largest_Mobile return Integer is
            Best : Integer := -1;
            Nb   : Integer;
         begin
            for P in 0 .. N - 1 loop
               Nb := P + Dir (P);
               if Nb in 0 .. N - 1 and then Rank (P) > Rank (Nb) then
                  if Best < 0 or else Rank (P) > Rank (Best) then
                     Best := P;
                  end if;
               end if;
            end loop;
            return Best;
         end Largest_Mobile;
      begin
         for Offs in 0 .. N - 1 loop
            Rank (Offs) := Offs + 1;
         end loop;

         loop
            Mobile := Largest_Mobile;
            Stop   := False;
            On_Perm (Work, Stop);
            exit when Stop or else Mobile < 0;

            Neighbor := Mobile + Dir (Mobile);
            Swap (Work, Off (Mobile), Off (Neighbor));
            declare
               TR : constant Positive := Rank (Mobile);
               TD : constant Integer  := Dir (Mobile);
            begin
               Rank (Mobile)   := Rank (Neighbor);
               Rank (Neighbor) := TR;
               Dir (Mobile)    := Dir (Neighbor);
               Dir (Neighbor)  := TD;
            end;
            Moved_Rank := Rank (Neighbor);
            for Offs in 0 .. N - 1 loop
               if Rank (Offs) > Moved_Rank then
                  Dir (Offs) := -Dir (Offs);
               end if;
            end loop;
         end loop;
      end;
   end SJT_Emit_All;

   procedure Lex_K_From_Universe
     (Universe : Elem_Array;
      K        : Positive;
      On_Visit : not null access procedure
        (Arr      : Sequence;
         Is_First : Boolean;
         Is_Last  : Boolean;
         Count    : Positive;
         Stop     : in out Boolean))
   is
      N        : constant Natural := Universe'Length;
      Arr      : Elem_Array (1 .. K);
      Next     : Elem_Array (1 .. K);
      Has_Next : Boolean;
      Is_First : Boolean;
      Count    : Positive;
      Stop     : Boolean;
      Work     : Sequence := Create (K);
   begin
      if K > N then
         raise Invalid_K;
      end if;
      Arr      := Universe (1 .. K);
      Is_First := True;
      Count    := 1;
      loop
         Next     := Arr;
         Has_Next := Next_K_Lex (Next, Universe);
         Stop     := False;
         Work     := To_Sequence (Arr);
         On_Visit (Work, Is_First, not Has_Next, Count, Stop);
         exit when Stop or else not Has_Next;
         Arr      := Next;
         Is_First := False;
         Count    := Count + 1;
      end loop;
   end Lex_K_From_Universe;

   procedure Subset_Permute
     (Src      : Sequence;
      K        : Positive;
      By_Heap  : Boolean;
      On_Visit : not null access procedure
        (Arr      : Sequence;
         Is_First : Boolean;
         Is_Last  : Boolean;
         Count    : Positive;
         Stop     : in out Boolean))
   is
      N        : constant Natural := Length (Src);
      Total    : Long_Long_Integer;
      C        : Offset_Array (1 .. K);
      Count    : Natural          := 0;
      Stop_All : Boolean          := False;
      Work     : Sequence         := Create (K);
   begin
      if K > N then
         raise Invalid_K;
      end if;
      Total := Arrangements (N, K);
      First_Combination (C);

      loop
         Work := Extract (Src, C);

         declare
            procedure On_Perm (S : Sequence; Stop : in out Boolean) is
               Is_First : Boolean;
               Is_Last  : Boolean;
            begin
               Count    := Count + 1;
               Is_First := Count = 1;
               Is_Last  := Long_Long_Integer (Count) = Total;
               On_Visit (S, Is_First, Is_Last, Count, Stop);
               if Stop then
                  Stop_All := True;
               end if;
            end On_Perm;
         begin
            if By_Heap then
               Heap_Emit_All (Work, On_Perm'Access);
            else
               SJT_Emit_All (Work, On_Perm'Access);
            end if;
         end;
         exit when Stop_All;
         exit when not Next_Combination (C, N);
      end loop;
   end Subset_Permute;

   procedure Generate (Seq : Sequence) is
      procedure On_Visit
        (Arr      : Sequence;
         Is_First : Boolean;
         Is_Last  : Boolean;
         Count    : Positive;
         Stop     : in out Boolean)
      is
      begin
         Visit (Arr, Is_First, Is_Last, Count, Stop);
      end On_Visit;

   begin
      Swaps := 0;
      Ensure_Unique (Seq);
      if Length (Seq) = 0 then
         declare
            Stop : Boolean := False;
         begin
            Visit (Seq, True, True, 1, Stop);
         end;
         return;
      end if;
      declare
         Universe : Elem_Array := Copy_Elements (Seq);
      begin
         Sort_Elems (Universe);
         Lex_K_From_Universe (Universe, Length (Seq), On_Visit'Access);
      end;
   end Generate;

   procedure Generate_K (Seq : Sequence; K : Positive) is
      procedure On_Visit
        (Arr      : Sequence;
         Is_First : Boolean;
         Is_Last  : Boolean;
         Count    : Positive;
         Stop     : in out Boolean)
      is
      begin
         Visit (Arr, Is_First, Is_Last, Count, Stop);
      end On_Visit;

      Universe : Elem_Array := Copy_Elements (Seq);
   begin
      Swaps := 0;
      Ensure_Unique (Seq);
      if K > Length (Seq) then
         raise Invalid_K;
      end if;
      Sort_Elems (Universe);
      Lex_K_From_Universe (Universe, K, On_Visit'Access);
   end Generate_K;

   procedure Generate_All (Seq : Sequence) is
      procedure On_Visit
        (Arr      : Sequence;
         Is_First : Boolean;
         Is_Last  : Boolean;
         Count    : Positive;
         Stop     : in out Boolean)
      is
      begin
         Visit (Arr, Is_First, Is_Last, Count, Stop);
      end On_Visit;

      N        : constant Natural := Length (Seq);
      Universe : Elem_Array       := Copy_Elements (Seq);
   begin
      Swaps := 0;
      Ensure_Unique (Seq);
      if N = 0 then
         return;
      end if;
      Sort_Elems (Universe);
      for K in 1 .. N loop
         Lex_K_From_Universe (Universe, K, On_Visit'Access);
      end loop;
   end Generate_All;

   procedure Generate_Heap (Seq : Sequence) is
      procedure On_Visit
        (Arr      : Sequence;
         Is_First : Boolean;
         Is_Last  : Boolean;
         Count    : Positive;
         Stop     : in out Boolean)
      is
      begin
         Visit (Arr, Is_First, Is_Last, Count, Stop);
      end On_Visit;

   begin
      Swaps := 0;
      Ensure_Unique (Seq);
      if Length (Seq) = 0 then
         declare
            Stop : Boolean := False;
         begin
            Visit (Seq, True, True, 1, Stop);
         end;
         return;
      end if;
      Subset_Permute (Seq, Length (Seq), True, On_Visit'Access);
   end Generate_Heap;

   procedure Generate_Heap_K (Seq : Sequence; K : Positive) is
      procedure On_Visit
        (Arr      : Sequence;
         Is_First : Boolean;
         Is_Last  : Boolean;
         Count    : Positive;
         Stop     : in out Boolean)
      is
      begin
         Visit (Arr, Is_First, Is_Last, Count, Stop);
      end On_Visit;

   begin
      Swaps := 0;
      Ensure_Unique (Seq);
      Subset_Permute (Seq, K, True, On_Visit'Access);
   end Generate_Heap_K;

   procedure Generate_Heap_All (Seq : Sequence) is
      procedure On_Visit
        (Arr      : Sequence;
         Is_First : Boolean;
         Is_Last  : Boolean;
         Count    : Positive;
         Stop     : in out Boolean)
      is
      begin
         Visit (Arr, Is_First, Is_Last, Count, Stop);
      end On_Visit;

      N : constant Natural := Length (Seq);
   begin
      Swaps := 0;
      Ensure_Unique (Seq);
      for K in 1 .. N loop
         Subset_Permute (Seq, K, True, On_Visit'Access);
      end loop;
   end Generate_Heap_All;

   procedure Generate_SJT (Seq : Sequence) is
      procedure On_Visit
        (Arr      : Sequence;
         Is_First : Boolean;
         Is_Last  : Boolean;
         Count    : Positive;
         Stop     : in out Boolean)
      is
      begin
         Visit (Arr, Is_First, Is_Last, Count, Stop);
      end On_Visit;

   begin
      Swaps := 0;
      Ensure_Unique (Seq);
      if Length (Seq) = 0 then
         declare
            Stop : Boolean := False;
         begin
            Visit (Seq, True, True, 1, Stop);
         end;
         return;
      end if;
      Subset_Permute (Seq, Length (Seq), False, On_Visit'Access);
   end Generate_SJT;

   procedure Generate_SJT_K (Seq : Sequence; K : Positive) is
      procedure On_Visit
        (Arr      : Sequence;
         Is_First : Boolean;
         Is_Last  : Boolean;
         Count    : Positive;
         Stop     : in out Boolean)
      is
      begin
         Visit (Arr, Is_First, Is_Last, Count, Stop);
      end On_Visit;

   begin
      Swaps := 0;
      Ensure_Unique (Seq);
      Subset_Permute (Seq, K, False, On_Visit'Access);
   end Generate_SJT_K;

   procedure Generate_SJT_All (Seq : Sequence) is
      procedure On_Visit
        (Arr      : Sequence;
         Is_First : Boolean;
         Is_Last  : Boolean;
         Count    : Positive;
         Stop     : in out Boolean)
      is
      begin
         Visit (Arr, Is_First, Is_Last, Count, Stop);
      end On_Visit;

      N : constant Natural := Length (Seq);
   begin
      Swaps := 0;
      Ensure_Unique (Seq);
      for K in 1 .. N loop
         Subset_Permute (Seq, K, False, On_Visit'Access);
      end loop;
   end Generate_SJT_All;

end Permutations;
