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

   procedure Reverse_Range (Seq : in out Sequence; Lo, Hi : Index_Type) is
      I : Index_Type := Lo;
      J : Index_Type := Hi;
   begin
      while Index_Type'Pos (I) < Index_Type'Pos (J) loop
         Swap (Seq, I, J);
         I := Index_Type'Succ (I);
         J := Index_Type'Pred (J);
      end loop;
   end Reverse_Range;

   procedure Sort (Seq : in out Sequence) is
      N : constant Natural := Length (Seq);
      F, K : Index_Type;
   begin
      if N <= 1 then
         return;
      end if;
      F := First (Seq);
      for Off in 1 .. N - 1 loop
         K := At_Off (F, Off);
         while K /= F
           and then Element (Seq, K) < Element (Seq, Index_Type'Pred (K))
         loop
            Swap (Seq, Index_Type'Pred (K), K);
            K := Index_Type'Pred (K);
         end loop;
      end loop;
   end Sort;

   function Factorial (N : Natural) return Long_Long_Integer is
      R : Long_Long_Integer := 1;
   begin
      for I in 2 .. N loop
         if R > Long_Long_Integer'Last / Long_Long_Integer (I) then
            raise Constraint_Error with "n! does not fit in Long_Long_Integer";
         end if;
         R := R * Long_Long_Integer (I);
      end loop;
      return R;
   end Factorial;

   function Next_Permutation (Seq : in out Sequence) return Boolean is
      N     : constant Natural := Length (Seq);
      Lo, Hi, I, J : Index_Type;
   begin
      if N <= 1 then
         return False;
      end if;

      Lo := First (Seq);
      Hi := At_Off (Lo, N - 1);
      I  := Index_Type'Pred (Hi);
      loop
         if Element (Seq, I) < Element (Seq, Index_Type'Succ (I)) then
            exit;
         end if;
         if I = Lo then
            return False;
         end if;
         I := Index_Type'Pred (I);
      end loop;

      J := Hi;
      while not (Element (Seq, I) < Element (Seq, J)) loop
         J := Index_Type'Pred (J);
      end loop;

      Swap (Seq, I, J);
      Reverse_Range (Seq, Index_Type'Succ (I), Hi);
      return True;
   end Next_Permutation;

   procedure Generate (Seq : in out Sequence) is
      Stop     : Boolean;
      Has_Next : Boolean;
      Is_First : Boolean;
      Count    : Positive;
      Next     : Sequence := Seq;
   begin
      Swaps := 0;
      if Length (Seq) <= 1 then
         Stop := False;
         Visit (Seq, True, True, 1, Stop);
         return;
      end if;

      Sort (Seq);
      Is_First := True;
      Count    := 1;
      loop
         Next     := Seq;
         Has_Next := Next_Permutation (Next);
         Stop     := False;
         Visit (Seq, Is_First, not Has_Next, Count, Stop);
         exit when Stop or else not Has_Next;
         Seq      := Next;
         Is_First := False;
         Count    := Count + 1;
      end loop;
   end Generate;

   procedure Generate_Heap (Seq : in out Sequence) is
      N     : constant Natural := Length (Seq);
      Stop  : Boolean          := False;
      Count : Positive;
      Total : Long_Long_Integer;
      I     : Natural;
   begin
      Swaps := 0;
      if N <= 1 then
         Visit (Seq, True, True, 1, Stop);
         return;
      end if;

      declare
         C  : array (0 .. N - 1) of Natural := [others => 0];
         Lo : constant Index_Type           := First (Seq);
         function Off (K : Natural) return Index_Type is
         begin
            return At_Off (Lo, K);
         end Off;
      begin
         Total := Factorial (N);
         Count := 1;
         Visit (Seq, True, Long_Long_Integer (Count) = Total, Count, Stop);
         if Stop then
            return;
         end if;

         I := 0;
         while I < N loop
            if C (I) < I then
               if I mod 2 = 0 then
                  Swap (Seq, Off (0), Off (I));
               else
                  Swap (Seq, Off (C (I)), Off (I));
               end if;
               Count := Count + 1;
               Stop  := False;
               Visit
                 (Seq, False, Long_Long_Integer (Count) = Total, Count, Stop);
               exit when Stop;
               C (I) := C (I) + 1;
               I     := 0;
            else
               C (I) := 0;
               I     := I + 1;
            end if;
         end loop;
      end;
   end Generate_Heap;

   procedure Generate_SJT (Seq : in out Sequence) is
      N     : constant Natural := Length (Seq);
      Stop  : Boolean          := False;
      Count : Positive         := 1;
   begin
      Swaps := 0;
      if N <= 1 then
         Visit (Seq, True, True, 1, Stop);
         return;
      end if;

      declare
         type Rank_Array is array (0 .. N - 1) of Positive;
         type Dir_Array is array (0 .. N - 1) of Integer;
         Rank       : Rank_Array;
         Dir        : Dir_Array := [others => -1];
         Lo         : constant Index_Type := First (Seq);
         Mobile     : Integer;
         Neighbor   : Integer;
         Moved_Rank : Positive;
         Is_First   : Boolean := True;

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
         for K in 0 .. N - 1 loop
            Rank (K) := K + 1;
         end loop;

         loop
            Mobile := Largest_Mobile;
            Stop   := False;
            Visit (Seq, Is_First, Mobile < 0, Count, Stop);
            exit when Stop or else Mobile < 0;

            Neighbor := Mobile + Dir (Mobile);
            Swap (Seq, Off (Mobile), Off (Neighbor));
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
            for K in 0 .. N - 1 loop
               if Rank (K) > Moved_Rank then
                  Dir (K) := -Dir (K);
               end if;
            end loop;

            Is_First := False;
            Count    := Count + 1;
         end loop;
      end;
   end Generate_SJT;

end Permutations;
