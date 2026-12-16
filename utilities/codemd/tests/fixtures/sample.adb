with Ada.Text_IO; use Ada.Text_IO;

-- codemd: begin segment=demo caption="Demo procedure"
procedure Demo is
begin
   -- codemd: skipbegin
   Put_Line ("hidden");
   -- codemd: skipend
   null;
end Demo;
-- codemd: end

-- codemd: begin segment=helper caption="Helper function"
function Helper (Flag : Boolean) return Integer is
begin
   if Flag then
      return 1;
   else
      return 0;
   end if;
end Helper;
-- codemd: end

-- codemd: begin segment=lead caption="Starts with a skip"
-- codemd: skipbegin
-- hidden lead-in
-- codemd: skipend
   null;
-- codemd: end

-- codemd: begin segment=empty caption="Empty segment"
-- codemd: end
