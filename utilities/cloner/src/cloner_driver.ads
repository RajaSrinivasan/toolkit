--  Generated from src/cloner_driver.py by gen_driver.py. Do not edit.

package Cloner_Driver is

   Source : constant String :=
     "# Python driver for cloner. Written by the cloner binary to a temporary file" & ASCII.LF
     & "# and run with python3 once per template text file that has directives." & ASCII.LF
     & "#" & ASCII.LF
     & "# Input (stdin), all text UTF-8:" & ASCII.LF
     & "#   KEEP 0|1" & ASCII.LF
     & "#   FILENAME <len>\n<bytes>" & ASCII.LF
     & "#   MACROS <count>" & ASCII.LF
     & "#   then count times: <name> <len>\n<bytes>" & ASCII.LF
     & "#   LINES <count>" & ASCII.LF
     & "#   then count times:" & ASCII.LF
     & "#     <KIND> <code len> <text len> <directive len>\n" & ASCII.LF
     & "#     <code><text><directive>" & ASCII.LF
     & "#   KIND is P (plain), L (line), A (line directive alone on its line)," & ASCII.LF
     & "#   F (file operation), I (insert)." & ASCII.LF
     & "# Output (stdout):" & ASCII.LF
     & "#   OK <rename len or -1> <remove 0|1>\n<rename>" & ASCII.LF
     & "#   LINES <count>\n then count times: <len>\n<bytes>" & ASCII.LF
     & "# or" & ASCII.LF
     & "#   ERROR <source line number> <message>" & ASCII.LF
     & "import io" & ASCII.LF
     & "import os" & ASCII.LF
     & "import os.path" & ASCII.LF
     & "import pathlib" & ASCII.LF
     & "import string" & ASCII.LF
     & "import sys" & ASCII.LF
     & "import traceback" & ASCII.LF
     & "" & ASCII.LF
     & "data = sys.stdin.buffer.read()" & ASCII.LF
     & "pos = 0" & ASCII.LF
     & "" & ASCII.LF
     & "" & ASCII.LF
     & "def read_line():" & ASCII.LF
     & "    global pos" & ASCII.LF
     & "    end = data.index(b""\n"", pos)" & ASCII.LF
     & "    s = data[pos:end].decode(""utf-8"")" & ASCII.LF
     & "    pos = end + 1" & ASCII.LF
     & "    return s" & ASCII.LF
     & "" & ASCII.LF
     & "" & ASCII.LF
     & "def read_bytes(n):" & ASCII.LF
     & "    global pos" & ASCII.LF
     & "    b = data[pos:pos + n]" & ASCII.LF
     & "    pos += n" & ASCII.LF
     & "    return b.decode(""utf-8"")" & ASCII.LF
     & "" & ASCII.LF
     & "" & ASCII.LF
     & "def fail(lineno, message):" & ASCII.LF
     & "    sys.stdout.write(""ERROR %d %s\n"" % (lineno, message.replace(""\n"", "" "")))" & ASCII.LF
     & "    sys.exit(0)" & ASCII.LF
     & "" & ASCII.LF
     & "" & ASCII.LF
     & "keep = read_line().split()[1] == ""1""" & ASCII.LF
     & "_, n = read_line().split()" & ASCII.LF
     & "filename = read_bytes(int(n))" & ASCII.LF
     & "macros = {}" & ASCII.LF
     & "count = int(read_line().split()[1])" & ASCII.LF
     & "for _ in range(count):" & ASCII.LF
     & "    name, n = read_line().split()" & ASCII.LF
     & "    macros[name] = read_bytes(int(n))" & ASCII.LF
     & "" & ASCII.LF
     & "records = []" & ASCII.LF
     & "count = int(read_line().split()[1])" & ASCII.LF
     & "for _ in range(count):" & ASCII.LF
     & "    kind, c, t, d = read_line().split()" & ASCII.LF
     & "    code = read_bytes(int(c))" & ASCII.LF
     & "    text = read_bytes(int(t))" & ASCII.LF
     & "    directive = read_bytes(int(d))" & ASCII.LF
     & "    records.append((kind, code, text, directive))" & ASCII.LF
     & "" & ASCII.LF
     & "state = {""rename"": None, ""remove"": False}" & ASCII.LF
     & "" & ASCII.LF
     & "" & ASCII.LF
     & "def rename(new_name):" & ASCII.LF
     & "    new_name = os.fspath(new_name)" & ASCII.LF
     & "    if not new_name or ""/"" in new_name or new_name in (""."", ""..""):" & ASCII.LF
     & "        raise ValueError(""rename(%r): the new name must be a file name, """ & ASCII.LF
     & "                         ""not a path"" % new_name)" & ASCII.LF
     & "    if state[""rename""] is not None and state[""rename""] != new_name:" & ASCII.LF
     & "        raise ValueError(""two different renames in one file: %r and %r""" & ASCII.LF
     & "                         % (state[""rename""], new_name))" & ASCII.LF
     & "    state[""rename""] = new_name" & ASCII.LF
     & "" & ASCII.LF
     & "" & ASCII.LF
     & "def remove():" & ASCII.LF
     & "    state[""remove""] = True" & ASCII.LF
     & "" & ASCII.LF
     & "" & ASCII.LF
     & "out = []" & ASCII.LF
     & "for index, (kind, code, text, directive) in enumerate(records, start=1):" & ASCII.LF
     & "    env = dict(macros)" & ASCII.LF
     & "    env.update({" & ASCII.LF
     & "        ""line"": text," & ASCII.LF
     & "        ""filename"": filename," & ASCII.LF
     & "        ""rename"": rename," & ASCII.LF
     & "        ""remove"": remove," & ASCII.LF
     & "        ""string"": string," & ASCII.LF
     & "        ""os"": os," & ASCII.LF
     & "        ""pathlib"": pathlib," & ASCII.LF
     & "        ""sys"": sys," & ASCII.LF
     & "    })" & ASCII.LF
     & "    if kind == ""P"":" & ASCII.LF
     & "        out.append(text)" & ASCII.LF
     & "    elif kind == ""A"":" & ASCII.LF
     & "        if keep:" & ASCII.LF
     & "            out.append(text + directive)" & ASCII.LF
     & "    elif kind == ""L"":" & ASCII.LF
     & "        try:" & ASCII.LF
     & "            value = eval(code, env)" & ASCII.LF
     & "        except Exception:" & ASCII.LF
     & "            fail(index, ""Python error: "" + traceback.format_exc(limit=0)" & ASCII.LF
     & "                 .strip().splitlines()[-1])" & ASCII.LF
     & "        if value is None:" & ASCII.LF
     & "            fail(index, ""line directive returned nothing (None)"")" & ASCII.LF
     & "        if not isinstance(value, str):" & ASCII.LF
     & "            fail(index, ""line directive returned %s, not a string""" & ASCII.LF
     & "                 % type(value).__name__)" & ASCII.LF
     & "        if value == """":" & ASCII.LF
     & "            if keep:" & ASCII.LF
     & "                out.append(directive.lstrip())" & ASCII.LF
     & "            continue" & ASCII.LF
     & "        out.append(value + (directive if keep else """"))" & ASCII.LF
     & "    elif kind == ""I"":" & ASCII.LF
     & "        captured = io.StringIO()" & ASCII.LF
     & "        saved = sys.stdout" & ASCII.LF
     & "        try:" & ASCII.LF
     & "            sys.stdout = captured" & ASCII.LF
     & "            exec(code, env)" & ASCII.LF
     & "        except Exception:" & ASCII.LF
     & "            sys.stdout = saved" & ASCII.LF
     & "            fail(index, ""Python error: "" + traceback.format_exc(limit=0)" & ASCII.LF
     & "                 .strip().splitlines()[-1])" & ASCII.LF
     & "        finally:" & ASCII.LF
     & "            sys.stdout = saved" & ASCII.LF
     & "        if keep:" & ASCII.LF
     & "            out.append(text + directive)" & ASCII.LF
     & "        printed = captured.getvalue()" & ASCII.LF
     & "        if printed != """":" & ASCII.LF
     & "            if printed.endswith(""\n""):" & ASCII.LF
     & "                printed = printed[:-1]" & ASCII.LF
     & "            out.extend(printed.split(""\n""))" & ASCII.LF
     & "    elif kind == ""F"":" & ASCII.LF
     & "        try:" & ASCII.LF
     & "            exec(code, env)" & ASCII.LF
     & "        except Exception:" & ASCII.LF
     & "            fail(index, ""Python error: "" + traceback.format_exc(limit=0)" & ASCII.LF
     & "                 .strip().splitlines()[-1])" & ASCII.LF
     & "        if keep:" & ASCII.LF
     & "            out.append(text + directive)" & ASCII.LF
     & "" & ASCII.LF
     & "result = io.StringIO()" & ASCII.LF
     & "rename_value = state[""rename""]" & ASCII.LF
     & "result.write(""OK %d %d\n"" % (-1 if rename_value is None else len(rename_value.encode())," & ASCII.LF
     & "                            1 if state[""remove""] else 0))" & ASCII.LF
     & "if rename_value is not None:" & ASCII.LF
     & "    result.write(rename_value)" & ASCII.LF
     & "result.write(""LINES %d\n"" % len(out))" & ASCII.LF
     & "for l in out:" & ASCII.LF
     & "    result.write(""%d\n"" % len(l.encode(""utf-8"")))" & ASCII.LF
     & "    result.write(l)" & ASCII.LF
     & "sys.stdout.buffer.write(result.getvalue().encode(""utf-8""))" & ASCII.LF;

end Cloner_Driver;
