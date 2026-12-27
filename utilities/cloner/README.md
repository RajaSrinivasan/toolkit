# cloner

`cloner` creates a new, mostly Ada project from a template. A template is a
git repo, or a directory inside one, and it builds as it stands. Its
modifications are Python statements written in comments, so there are no
`{{...}}` placeholders. The design is `plans/cloner.md` (revision 2).

## Build and install

```
cd utilities/cloner
alr build                 # writes ../bin/cloner
cp cloner.toml ../bin/    # the catalog must sit beside the binary
bash tests/run.sh         # tests; output in tests/out/
```

`cloner` needs `git`, `python3`, and `sha256sum` on `PATH`.

## Commands

```
cloner create NAME [DIRECTORY] [TEMPLATE] [--macro NAME=VALUE]... [--keep-directives]
cloner list
cloner update PROJECT [TEMPLATE] (--new-files | --replace) [--force]
               [--macro NAME=VALUE]... [--keep-directives]
```

### create

`DIRECTORY` is the destination and defaults to `./NAME`. `TEMPLATE` is a name
from `cloner.toml`. When it is omitted, the template marked `default = true`
is used. If there is no default, `cloner` stops and lists the template names.
An existing destination is refused. If anything fails after the destination
was created, it is removed again.

```
cloner create mytool
cloner create mytool ../mytool cloner
cloner create mytool --macro author=Raja --keep-directives
```

`create` writes the stamp file `.cloner.toml` in the new project. It records
the project name, the template, the macros, and a SHA-256 of every file
written.

### list

Prints each template name, whether it is the default, and its repo and path.

### update

`update` reads `.cloner.toml` in `PROJECT` and renders the template again,
using the macros stored in the stamp and then any `--macro` on the command
line. The project name does not change. Exactly one of `--new-files` and
`--replace` is required.

- `--new-files` writes only files that do not exist. Existing files are left
  alone.
- `--replace` writes missing files and replaces files whose content still
  matches the stamp. A file the user has edited is left alone and reported as
  `kept edited file: PATH`, unless `--force` is given. Files that are no
  longer in the template are reported as `no longer in template: PATH` and
  left on disk.

```
cloner update mytool --new-files
cloner update mytool --replace
cloner update mytool --replace --force
```

## Catalog cloner.toml

Read from the same directory as the `cloner` binary.

```toml
[[templates]]
name = "cloner"
default = true
repo = "https://github.com/RajaSrinivasan/toolkit"
path = "templates/cloner"
```

`repo` may be a remote URL or a local directory. `path` names a directory
inside the repo; without it the whole repo is the template. At most one
template may be marked default.

## Template author's guide

### Comment marker by file type

| File type | Marker | Directive starts with |
| --- | --- | --- |
| `.ads`, `.adb`, `.gpr` | `--` | `--$` |
| `.c`, `.h`, `.cxx`, `.cpp`, `.c++` | `//` | `//$` |
| Everything else (`.toml`, `Makefile`, `.md`, scripts, no extension) | `#` | `#$` |

Extensions are matched case-insensitively.

### The three cases

A directive is the marker, `$`, an optional tag, and Python code. Every
directive runs its code.

| Tag | Case | Effect |
| --- | --- | --- |
| none | Line | What the code returns replaces the entire line. |
| `=` | File operation | The code acts on the output file: `rename(new_name)` or `remove()`. |
| `>` | Insert | What the code prints is inserted in place of the directive line. |

Line case, at the end of a line of code:

```ada
procedure Cloner is   --$ line.replace("Cloner", name.capitalize())
```

becomes

```ada
procedure Mytool is
```

If the returned text is empty, the line is dropped. If the code returns
nothing (`None`), that is an error.

A line directive that is the only thing on its line does nothing. It is
removed from the output unless `--keep-directives` is given.

File case:

```ada
--$= rename(f"{name}.adb")
```

renames the output file, here `src/cloner.adb` to `src/mytool.adb`. The
directive line is dropped. Binary files are copied unchanged and never
renamed. Directories are not renamed.

Insert case:

```ada
--$> print("--  generated for " + name)
```

becomes

```ada
--  generated for mytool
```

Only what the code prints is inserted. A returned value is not inserted.

A file or insert directive must be the only thing on its line. A line may
carry one directive.

### Macros

Macros are Python variables inside the statements.

- `name`: the new project name.
- `template`: the template name.
- `year`: the current year.
- `--macro NAME=VALUE`: a user macro, repeatable. A later value replaces an
  earlier one. The name must be a Python identifier and not one of `line`,
  `filename`, `rename`, `remove`, `string`, `os`, `pathlib`, `sys`, `print`.

### Names available to Python code

`line` (the line without the directive), `filename` (the template path),
the macros, `rename`, `remove`, `string`, `os`, `os.path`, `os.environ`,
`pathlib`, and `sys`. Directives may import any module.

### Worked example

`templates/cloner` is a stub command-line project named `cloner`. Before:

```ada
--$= rename(f"{name}.adb")
...
--$> print("--  generated for " + name + " from template " + template + " in " + year)
procedure Cloner is   --$ line.replace("Cloner", name.capitalize())
```

Command:

```
cloner create mytool
```

After, in `mytool/src/mytool.adb`:

```ada
...
--  generated for mytool from template cloner in 2026
procedure Mytool is
```

### --keep-directives

By default every directive is removed. With `--keep-directives`:

- Line case: the returned text is followed by the original directive comment.
- Line directive alone on its line: kept as written.
- Insert case: the directive line is kept, and the inserted text follows it.
- File case: the directive line is kept, in the renamed file if it was renamed.

A generated project is not a template. `update` works from the original
template.

### Errors

Errors name the file and line and exit with status 1:

- `a.toml:2: unknown directive tag '!'`
- `a.toml:2: Python error: ZeroDivisionError: division by zero`
- `a.toml:1: line directive returned nothing (None)`
- `rename conflict: PATH would be written twice`

## Files not copied

`.git`, and the build output directories `obj`, `bin`, `alire`, and `config`,
are not copied from a template.
