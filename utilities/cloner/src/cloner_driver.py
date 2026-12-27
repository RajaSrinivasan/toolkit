# Python driver for cloner. Written by the cloner binary to a temporary file
# and run with python3 once per template text file that has directives.
#
# Input (stdin), all text UTF-8:
#   KEEP 0|1
#   FILENAME <len>\n<bytes>
#   MACROS <count>
#   then count times: <name> <len>\n<bytes>
#   LINES <count>
#   then count times:
#     <KIND> <code len> <text len> <directive len>\n
#     <code><text><directive>
#   KIND is P (plain), L (line), A (line directive alone on its line),
#   F (file operation), I (insert).
# Output (stdout):
#   OK <rename len or -1> <remove 0|1>\n<rename>
#   LINES <count>\n then count times: <len>\n<bytes>
# or
#   ERROR <source line number> <message>
import io
import os
import os.path
import pathlib
import string
import sys
import traceback

data = sys.stdin.buffer.read()
pos = 0


def read_line():
    global pos
    end = data.index(b"\n", pos)
    s = data[pos:end].decode("utf-8")
    pos = end + 1
    return s


def read_bytes(n):
    global pos
    b = data[pos:pos + n]
    pos += n
    return b.decode("utf-8")


def fail(lineno, message):
    sys.stdout.write("ERROR %d %s\n" % (lineno, message.replace("\n", " ")))
    sys.exit(0)


keep = read_line().split()[1] == "1"
_, n = read_line().split()
filename = read_bytes(int(n))
macros = {}
count = int(read_line().split()[1])
for _ in range(count):
    name, n = read_line().split()
    macros[name] = read_bytes(int(n))

records = []
count = int(read_line().split()[1])
for _ in range(count):
    kind, c, t, d = read_line().split()
    code = read_bytes(int(c))
    text = read_bytes(int(t))
    directive = read_bytes(int(d))
    records.append((kind, code, text, directive))

state = {"rename": None, "remove": False}


def rename(new_name):
    new_name = os.fspath(new_name)
    if not new_name or "/" in new_name or new_name in (".", ".."):
        raise ValueError("rename(%r): the new name must be a file name, "
                         "not a path" % new_name)
    if state["rename"] is not None and state["rename"] != new_name:
        raise ValueError("two different renames in one file: %r and %r"
                         % (state["rename"], new_name))
    state["rename"] = new_name


def remove():
    state["remove"] = True


out = []
for index, (kind, code, text, directive) in enumerate(records, start=1):
    env = dict(macros)
    env.update({
        "line": text,
        "filename": filename,
        "rename": rename,
        "remove": remove,
        "string": string,
        "os": os,
        "pathlib": pathlib,
        "sys": sys,
    })
    if kind == "P":
        out.append(text)
    elif kind == "A":
        if keep:
            out.append(text + directive)
    elif kind == "L":
        try:
            value = eval(code, env)
        except Exception:
            fail(index, "Python error: " + traceback.format_exc(limit=0)
                 .strip().splitlines()[-1])
        if value is None:
            fail(index, "line directive returned nothing (None)")
        if not isinstance(value, str):
            fail(index, "line directive returned %s, not a string"
                 % type(value).__name__)
        if value == "":
            if keep:
                out.append(directive.lstrip())
            continue
        out.append(value + (directive if keep else ""))
    elif kind == "I":
        captured = io.StringIO()
        saved = sys.stdout
        try:
            sys.stdout = captured
            exec(code, env)
        except Exception:
            sys.stdout = saved
            fail(index, "Python error: " + traceback.format_exc(limit=0)
                 .strip().splitlines()[-1])
        finally:
            sys.stdout = saved
        if keep:
            out.append(text + directive)
        printed = captured.getvalue()
        if printed != "":
            if printed.endswith("\n"):
                printed = printed[:-1]
            out.extend(printed.split("\n"))
    elif kind == "F":
        try:
            exec(code, env)
        except Exception:
            fail(index, "Python error: " + traceback.format_exc(limit=0)
                 .strip().splitlines()[-1])
        if keep:
            out.append(text + directive)

result = io.StringIO()
rename_value = state["rename"]
result.write("OK %d %d\n" % (-1 if rename_value is None else len(rename_value.encode()),
                            1 if state["remove"] else 0))
if rename_value is not None:
    result.write(rename_value)
result.write("LINES %d\n" % len(out))
for l in out:
    result.write("%d\n" % len(l.encode("utf-8")))
    result.write(l)
sys.stdout.buffer.write(result.getvalue().encode("utf-8"))
