# Plan: Ada Cobra-style CLI library and `cloner` (revision 2)

Status: design only. Nothing is implemented.

This revision replaces the placeholder design in revision 1 (`plans/cloner.md` on PR #10). Raja decided on Dec 23, 2026:

- Placeholders such as `{{name}}` will not be used. A template must build as it stands, for example with the Ada compiler.
- Modifications are Python statements written inside comments in the template files, marked `--$`.
- The comment marker depends on the file type: `.ads` and `.adb` use `--`, C++ files (`.cxx`, `.cpp`, `.c++`) use `//`, and every other file uses `#` by default. C files (`.c`, `.h`) also use `//` (Raja, Dec 23, 2026).
- `.gpr` files use `--` (Raja, Dec 23, 2026).
- Each directive runs its Python code. A one-character tag after the `$` selects one of three cases: no tag replaces the line, `=` is a file operation on the output file, and `>` inserts the output into the output file (Raja chose this, Dec 23, 2026).
- Restrictions on the Python are deferred; they can be considered later.
- Good documentation is a key requirement.
- For a line directive (`--$` and the other markers with no tag), whatever the Python code returns replaces the entire line (Raja, Dec 23, 2026).
- In each of the three cases, the directive (`--$`, `--$>`, `--$=`, and the same with the other comment markers) can optionally be kept in the output (Raja, Dec 23, 2026).
- Once a project is generated, it can no longer be used as a template (Raja, Dec 23, 2026).
- Templates are special (Raja, Dec 23, 2026). Only a template is a source for `create` and `update`.
- Templates are buildable, but hand constructed to generate a custom project (Raja, Dec 23, 2026).
- Part of the task is to create a simple template for testing. It could be cloner itself, stripped of all implementation, leaving only stubs (Raja, Dec 23, 2026).
- Cloner uses a config file, `cloner.toml`, which lists a name and a repo reference for each template. Template names include `guitemplate`, `clitemplate`, `mqtttemplate`, and others (Raja, Dec 23, 2026).
- The Ada command-line library is named `cmdtree/`, not `cobra/` (Raja, Dec 23, 2026).
- C files (`.c`, `.h`) use `//`, like C++ (Raja, Dec 23, 2026).
- Cloner does not rename binary files. When the generated project is built, the build uses the new name. Directories follow standard conventions only (Raja, Dec 23, 2026).
- By default, directives are stripped from the output. `--keep-directives` keeps them (Raja, Dec 23, 2026).
- The insert case inserts only what the code prints (Raja, Dec 23, 2026).
- A line directive that is the only thing on its line does nothing (Raja, Dec 23, 2026).
- In `create`, `DIRECTORY` is the destination path and defaults to `./NAME` (Raja, Dec 23, 2026).
- One template in `cloner.toml` may be marked as the default (Raja, Dec 23, 2026).
- `cloner.toml` is read from the same directory as the `cloner` binary (Raja, Dec 23, 2026).
- `cloner index` is dropped (Raja, Dec 23, 2026).
- On `update --replace`, a file the user has edited is left alone unless `--force` is given. The stamp file `.cloner.toml` tells an edited file from an untouched one (Raja, Dec 23, 2026).
- Wherever an Alire crate exists for a function, it is used, including `ada_toml` for TOML (Raja, Dec 23, 2026).

Items marked **Proposal** are suggestions that Raja has not confirmed.

## 1. What stays from revision 1

- The Ada Cobra-style library: command tree, subcommands, persistent and local typed flags, positional checks, generated help, `--version`. The library is a new Alire crate `cmdtree/`, next to `adalib/` (Raja, Dec 23, 2026). See section 1.1.
- `cloner` lives in `utilities/cloner/` and is built with Alire.
- Templates are a git repo or a directory inside a git repo, local or remote, for example `toolkit/templates/clitool`. The goal is a new project, mostly Ada, that supports AdaSkills.
- Commands: `create`, `list`, `update` (`--new-files`, `--replace`). `index` is dropped (Raja, Dec 23, 2026).
- CI on GitHub Actions with the `ghcr.io/rajasrinivasan/devops` image. Every job saves logs and test outputs as artifacts, including on failure. `.gitlab-ci.yml` is not changed.

### 1.1 Name of the command-line library

The library is named `cmdtree/` (Raja, Dec 23, 2026), because it is a tree of commands and subcommands. It replaces the revision 1 name `cobra/`. The other candidates considered were `adacli/`, `clicmd/`, and `adacmd/`.

None of `cmdtree`, `adacli`, `clicmd`, or `adacmd` is a crate name in the Alire index checked on Dec 23, 2026. That index does have `clic` and `cmd_ada`, which are existing command-line crates, so those two names are not candidates. 

## 2. Buildable templates

Templates are special (Raja, Dec 23, 2026). A template is buildable, but it is hand constructed to generate a custom project. It is the only kind of project cloner reads as a source for `create` and `update`. What sets it apart is its directives: cloner runs them when it generates a project. It contains no placeholder text. Its modification instructions are comments, so the compiler, Alire, Make, and TOML readers ignore them.

`templates/clitool` today uses the real name `clitool` in `alire.toml`, `clitool.gpr`, and `src/clitool.adb`. Cloning `myproject` from it means replacing the real text `clitool` with `myproject`, guided by the comment instructions.

### 2.1 A simple template for testing

Part of the task is to create a simple template for testing (Raja, Dec 23, 2026). Raja suggested that cloner itself could be that template, stripped of all implementation, leaving only stubs.

**Proposal.** `templates/cloner` is a hand-constructed copy of the `cloner` command-line project. It keeps the project files, the command structure from the Cobra-style library, and the entry points, and every body is a stub. It uses the real name `cloner` throughout, so it builds as it stands. It carries directives for each of the three cases:

- Line directives that replace `cloner` with `name` in `alire.toml`, `cloner.gpr`, and the Ada sources.
- A file directive, `$= rename(...)`, that renames `cloner.gpr` and the source files named after the project.
- An insert directive, `$>`, that writes a short generated note.

The tests clone it under a new name, build the template before cloning, and build the generated project after cloning. Because it has the same shape as a real command-line tool, it also serves as the worked example in the documentation.

## 3. Modification syntax

### 3.1 Comment marker by file type

| File type | Marker | Directive starts with |
| --- | --- | --- |
| `.ads`, `.adb`, `.gpr` | `--` | `--$` |
| C and C++: `.c`, `.h`, `.cxx`, `.cpp`, `.c++` | `//` | `//$` |
| Everything else (`.toml`, `Makefile`, `.md`, `.hpp`, scripts, no extension) | `#` | `#$` |

**Proposal.** Match extensions case-insensitively. Files named `Makefile`, `GNUmakefile`, or ending in `.mk` use `#`.

### 3.2 Form of a directive

A directive is the file's comment marker, immediately followed by `$`, an optional one-character tag, and Python code:

```
<comment marker>$<tag> <python code>
```

Every directive runs its Python code. The tag says what happens with the result:

| Tag | Case | Effect |
| --- | --- | --- |
| none | Line | Whatever the code returns replaces the entire line. |
| `=` | File operation | The code applies to the output file, for example renaming or deleting it. |
| `>` | Insert | The output is inserted into the output file in place of the directive line. |

**Line case (Raja, Dec 23, 2026).** Whatever the Python code returns replaces the entire line. The code is an expression, or a call, whose return value is the new line. The text of the line without the directive is available as `line`, so `--$ line.replace("Clitool", name.capitalize())` returns the edited line. The returned text is the whole output line, including any code that stood before the directive. **Proposal.** If the returned value is an empty string, the line is dropped. If the code returns nothing (`None`), that is an error, reported with the file and line.

**Proposal, file case.** `$=` code runs for its effect on the output file, through functions such as `rename(new_name)` and `remove()`. The directive line itself is dropped from the output. A `$=` directive may appear anywhere in the file.

**Insert case (Raja, Dec 23, 2026).** `$>` inserts only what the code prints, at the position of the directive line. A value the code returns is not inserted. The directive line itself is dropped, unless `--keep-directives` is given.

Examples:

```ada
--$= rename(f"{name}.gpr")
with Ada.Text_IO;

procedure Clitool is   --$ line.replace("Clitool", name.capitalize())
   VERSION : constant String := "0.1";   --$ line.replace("0.1", version)
--> "generated for " & name
```

```toml
name = "clitool"   #$ line.replace("clitool", name)
```

```cpp
int sample = 0;   //$ line.replace("sample", name)
//> print(datetime.date.today().isoformat())
```

A line may carry one directive.

**Line directive alone on its line (Raja, Dec 23, 2026).** If a line directive is the only thing on its line, there is nothing to do: it changes no line, and it does not apply to the following line. By default that directive line is removed with the other directives. With `--keep-directives`, it stays as written. A line directive does its work only when it sits at the end of a line that also has code.

### 3.3 Directives in the output

Raja decided that, in each of the three cases, the directive (`--$`, `--$>`, `--$=`, and the same with `//` and `#`) can optionally be kept in the output.

By default, cloner removes every directive and the comment marker that introduces it (Raja, Dec 23, 2026). In the line case, the value the code returns replaces the entire line, including any code that stood before the directive and the directive itself. A directive that is the whole line is replaced by the inserted output (insert case) or by nothing (file case). The generated project then builds without template instructions.

Once a project is generated, it can no longer be used as a template (Raja, Dec 23, 2026). Templates are special, and a generated project is not one. A kept directive is only a record in the output. Cloner does not read directives from a generated project, and `update` works from the original template.

`--keep-directives` keeps them (Raja, Dec 23, 2026):

- Line case, directive at the end of a code line: the returned text is written, followed by the original directive comment. For example, `procedure Clitool is   --$ line.replace("Clitool", name.capitalize())` becomes `procedure Myproject is   --$ line.replace("Clitool", name.capitalize())`.
- Line case, directive on a line of its own: the directive does nothing, and the directive line is kept as written.
- Insert case: the `$>` directive line is kept, and the inserted text is written after it.
- File case: the `$=` directive line is kept in the output file. A rename keeps it in the renamed file. If the file is deleted, the directive goes with it.

The kept directive is the original text, copied as written. It may no longer match the generated text, for example `line.replace("Clitool", ...)` after the line has become `Myproject`. That is harmless, because the generated project is not used as a template.

### 3.4 Macros

Macros are optional values given on the command line, as in the original spec. They are Python variables inside the statements.

- Built-in macro `name`: the new project name.
- **Proposal.** Also built in: `template` (the template name) and `year`.
- User macros: **Proposal** `--macro author=Raja`, repeatable.

There is no placeholder expansion. A macro changes the output only where a Python statement uses it.

### 3.5 Functions available to statements

**Proposal.** A small, fixed set, mapped from the original `$[...]` commands:

| Function | Original command | Effect |
| --- | --- | --- |
| `line.replace(old, new)` | `s/old/new/` | Python's own string method. Literal text. |
| `line.replace(text, "")` | `d/old_text/` | Remove every occurrence of `text` from the line. |
| `""` | | A line result of the empty string drops the line. |
| `rename(new_name)` | `f//` | File case (`$=`). Rename the current output file. |
| `remove()` | | File case (`$=`). Delete the current output file. |
| any code that prints text | `x/command/` | Insert case (`$>`). Only what the code prints is inserted. For example `$> print(subprocess.check_output("git rev-parse --short HEAD", shell=True, text=True), end="")`. |

Variables visible to a statement: `line` (the target line text), `filename`, and the macros.

Normal Python expressions are allowed inside the arguments, for example f-strings, `name.capitalize()`, `name.upper()`, and slicing.

Statements run as ordinary Python, with no restrictions (Raja, Dec 23, 2026). Directives may import modules, access files, and run commands.

### 3.5.1 Names available to statements

Raja asked which Python modules the statements need. Strings, paths, and environment variables should be enough. The driver puts these names in scope before it runs any statement, so a directive never needs an `import`:

| Name | Purpose |
| --- | --- |
| String methods (`name.upper()`, `name.capitalize()`, `name.replace()`, f-strings) | Built into Python strings. No import needed. |
| `string` | Extra helpers such as `string.capwords`. |
| `os.path` and `pathlib` | Split and join paths, and get a base name or extension. Used by `rename(...)` and directory names. |
| `os.environ` | Read environment variables, for example `os.environ.get("USER", "")` for an author name. |
| `os.name`, `sys.platform` | Optional. Only if a template must differ between macOS, Linux, and Windows. |

These names are provided for convenience. Directives may also `import` any module they need.

Directives can read every environment variable.

### 3.6 File and directory names

**Proposal.** A file is renamed by a `$= rename(...)` directive inside that file.

Binary files are not renamed by cloner (Raja, Dec 23, 2026). When the generated project is built, the build uses the new name.

Directories follow standard conventions only (Raja, Dec 23, 2026). A template uses the conventional directory names, such as `src`, which do not contain the template's own name, so cloner does not rename directories.

### 3.7 Running the statements

**Proposal.** Cloner, written in Ada, collects the directives, writes them with the target lines to a small Python driver, and runs `python3`. The driver returns the modified lines and any rename. This needs `python3` wherever cloner runs. The devops image already has Python.

### 3.8 Binary files

Copied unchanged, and not renamed (Raja, Dec 23, 2026). A binary file cannot carry directives. When the generated project is built, the build uses the new name.

## 4. Commands

Unchanged from revision 1 except that macros feed the Python statements instead of placeholders.

```
cloner create NAME [DIRECTORY] [TEMPLATE] [--macro NAME=VALUE]... [--keep-directives]
cloner list
cloner update PROJECT [TEMPLATE] (--new-files | --replace) [--macro NAME=VALUE]... [--keep-directives]
```

In `create`, `DIRECTORY` is the destination path and defaults to `./NAME` (Raja, Dec 23, 2026). If `TEMPLATE` is omitted, the template marked as default in `cloner.toml` is used.

The `--new-files` rules stay as proposed in revision 1. On `--replace`, a file the user has edited is left alone and reported, unless `--force` is given (Raja, Dec 23, 2026). The stamp file `.cloner.toml` in the generated project records a hash of each file cloner wrote, so `update` can tell an edited file from an untouched one.

`cloner index` is dropped (Raja, Dec 23, 2026).

The catalog is the config file `cloner.toml`, in section 4.1.

Wherever an Alire crate exists for a function, it is used (Raja, Dec 23, 2026). For TOML, that is `ada_toml`.

### 4.1 Config file `cloner.toml`

Cloner uses a config file, `cloner.toml` (Raja, Dec 23, 2026). It lists a name and a repo reference for each template. The template names will be `guitemplate`, `clitemplate`, `mqtttemplate`, and others.

**Proposal.** One entry per template:

```toml
[[templates]]
name = "guitemplate"
repo = "https://github.com/RajaSrinivasan/toolkit"
path = "templates/guitemplate"

[[templates]]
name = "clitemplate"
default = true
repo = "https://github.com/RajaSrinivasan/toolkit"
path = "templates/clitemplate"

[[templates]]
name = "mqtttemplate"
repo = "https://github.com/RajaSrinivasan/mqtttemplate"
```

`name` is the template name given on the command line. One entry may set `default = true` (Raja, Dec 23, 2026). That template is used when `create` names no template. **Proposal.** If no template is marked default and `create` names none, cloner stops and lists the template names. If more than one entry is marked default, that is an error in `cloner.toml`. `repo` is the repo reference. **Proposal.** When the template is a directory inside the repo, `path` names that directory, and when `path` is omitted the whole repo is the template. A branch or tag can be added later if needed.

The config file `cloner.toml` is separate from the stamp file `.cloner.toml`, which `create` writes into a generated project.

`cloner.toml` is read from the same directory as the `cloner` binary (Raja, Dec 23, 2026).

## 5. Phases

1. `cmdtree` library with tests.
2. Config file `cloner.toml` beside the binary, and `list`.
3. Fetch a template and copy it unchanged. Refuse an existing destination. Create the simple test template, `templates/cloner` with stubs only (section 2.1).
4. Comment directives: find `--$`, `//$`, `#$` by file type, run the Python statements, strip directives.
5. Renames of files. Binary files and directories are not renamed.
6. Stamp and `update`.
7. Documentation and CI jobs that save artifacts always. See section 6.

Tests include building each template before cloning and building the generated project after cloning, which checks the buildable-template rule.

## 6. Documentation

Raja said good documentation is key. **Proposal.** `utilities/cloner/README.md` is the user guide, and a `docs/` page or README section is the template author's guide. Together they cover:

- Installing and running `cloner`, with every command and flag and an example of each.
- The comment marker for each file type, in one table.
- The three directive cases, with the tag, the effect, and a before-and-after example for each: line, file operation, insert.
- The macros: built-in `name` and any others, and how to pass `--macro`.
- The names available to Python code: `line`, `filename`, the macros, `string`, `os.path`, `pathlib`, `os.environ`.
- A worked example: `templates/clitool` turned into a new project, showing the template before, the command, and the generated files.
- Errors: unknown tag, Python error with file and line, rename conflict.
- `update` with `--new-files` and `--replace`.
- `--keep-directives`, and what a kept directive looks like in each of the three cases.
- The config file `cloner.toml`: each template's name and repo reference, the optional default, and that the file sits beside the `cloner` binary.

The tests' fixture templates double as documentation examples, so the examples stay correct.

## 7. Open questions

Answered by Raja on Dec 23, 2026:

1. C files (`.c`, `.h`) use `//`. Yes.
2. Binary files are not renamed by the tool. When the project is built, it uses the new name. Directories follow standard conventions only.
3. Directives are stripped by default, and `--keep-directives` keeps them. Yes.
4. The insert case inserts only what the code prints.
5. A line directive alone on its line: there is nothing to do.

Also answered by Raja on Dec 23, 2026:

6. The `create` positionals: `DIRECTORY` is the destination path and defaults to `./NAME`. Good.
7. One template may be marked as the default.
8. `cloner.toml` is read from the same directory as the `cloner` binary.
9. `cloner index` is ignored.
10. On `--replace`, edited files are kept unless `--force` is given, and the stamp file `.cloner.toml` is acceptable. Sounds reasonable.
11. Use `ada_toml`. Wherever there is an Alire crate for a function, it should be used.

No open questions remain from this list.
