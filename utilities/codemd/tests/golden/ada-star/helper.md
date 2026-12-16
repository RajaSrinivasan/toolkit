File : sample.adb

```{.ada .bg-beige .numberLines startFrom="14" #lst-helper lst-cap="Helper function"}
function Helper (Flag : Boolean) return Integer is
begin
   if Flag then
      return 1;
   else
      return 0;
   end if;
end Helper;
```
