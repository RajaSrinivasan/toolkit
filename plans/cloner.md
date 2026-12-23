# Plan: Ada Cobra-style CLI library and `cloner`

Status: design only. This document does not implement the library or the utility.

Author of the request: Raja Srinivasan. Locations he named:

- this plan: `plans/cloner.md`
- the utility: `utilities/cloner`

New code is Ada, built with Alire. Where the spec leaves a gap, the proposed behavior is marked **Proposal**. Open questions for Raja are collected in one section at the end.

## 1. What exists today

Inspected on `main` of [RajaSrinivasan/toolkit](https://github.com/RajaSrinivasan/toolkit) (commit `7f6eafd`). There is no `plans/` directory and no command-tree library. There is no TOML reader in the tree.

### 1.1 `adalib/`

Shared Ada library crate (`adalib/alire.toml`, `adalib/adalib.gpr`). Ada 2022. Packages live as flat units under `adalib/src/`. Relevant pieces:

| Unit | Role for this work |
| --- | --- |
| `git.ads` / `git.adb` | Wraps the `git` executable via `GNAT.OS_Lib.Locate_Exec_On_Path` and `GNAT.Expect.Get_Command_Output`. Offers `Clone`, `Pull`, `Branches`, `RemoteBranches`, `DefaultBranch`, `RepoUrl`, `CommitId`, `Tags`. `Clone` writes `dir/<branch>` and returns early if that directory already exists. It does not expose a general "run this git argv and return status plus stdout" entry. |
| `dirwalk.ads` | Generic recursive walk. The processor sees ordinary files that match a pattern. Directories are traversed; `.` and `..` are skipped. |
| `dictionary.ads` | Spell-check word set loaded from a file. Not a general key/value map. |
| `tables.ads` | Columnar tables and CSV load/save. |
| `wordlistpkg.ads` | `Ada.Containers.Indefinite_Vectors` of `String`. Used by `git` for line lists. |
| `fields.ads` | Split a string on a separator. |
| `csv.ads` | CSV reader on `GNAT.AWK`. |
| `ut.ads` | Small assertion helpers (`Assert`, comparison variants). |
| `logging.ads` | Leveled messages. |

`utilities/utilities.gpr` already `with`s `../adalib/adalib.gpr`. `gitrev` and `codemd` inherit that parent project and put the executable in `utilities/bin`.

### 1.2 `utilities/`

| Path | What it is |
| --- | --- |
| `utilities/codemd` | Alire CLI. `GNAT.Command_Line` in `src/cli.adb`. Golden tests in `tests/run.sh`. |
| `utilities/gitrev` | Alire CLI. Same `GNAT.Command_Line` pattern. Depends on crate `semantic_versioning`. Writes a `revisions` package from git metadata, using `adalib`'s `git`. |
| `utilities/build.sh` | Installs `gnatformat`, builds `gitrev` and `codemd`, runs `gitrev`. |
| `utilities/buildall.py` | `alr build` in every `utilities/*/alire.toml`. A new `utilities/cloner/alire.toml` is picked up by the existing Ada workflow with no change to that script. |
| `utilities/utilities.gpr` | Parent project for utilities; executable dir `../bin`. |

Both current utilities parse one flat option set. Neither has subcommands.

### 1.3 `templates/clitool`

The only template in the repo. Alire executable crate:

- `alire.toml` — crate name `clitool`, executable `clitool`
- `clitool.gpr` — `src/` and generated `config/`, `Exec_Dir` `bin`
- `src/cli.ads`, `src/cli.adb` — `GNAT.Command_Line`: `Set_Usage`, `Define_Switch`, `Getopt`, `Get_Argument`
- `src/clitool.adb` — calls `cli.ProcessCommandLine`
- `.gitignore` — `/obj/`, `/bin/`, `/alire/`, `/config/`

Raja's example URL `https://github.com/rajasrinivasan/toolkit/templates/a` does not match a directory on `main`. The real path today is `templates/clitool`. Extra templates (`a`, `b`, `c`) are still to be added, or the catalog points at other repos.

### 1.4 GitHub Actions

`.github/workflows/devops.yaml` (the workflow this plan extends later):

- Trigger: push to `main`, and pull requests
- Image: `ghcr.io/rajasrinivasan/devops:main`
- Builds `adalib` and `utilities/codemd` with `alr --non-interactive build`
- Installs `gnatformat`, runs `utilities/codemd/tests/run.sh`
- Uploads `ci-logs/`, the `codemd` binary, and `utilities/codemd/tests/out/` with `if: always()` and `retention-days: 30`

`.github/workflows/ada.yml` builds `adalib`, then `utilities/buildall.py`, then examples, and uploads logs plus binaries the same way.

`.gitlab-ci.yml` stays unchanged. This plan does not propose edits to it.

### 1.5 AdaSkills / TechAdaBook layout (public)

Found publicly. Nothing below is invented.

**Book and names.** [RajaSrinivasan/assignments](https://github.com/RajaSrinivasan/assignments) describes small self-contained assignments called **projectlets**, and links the first book PDF plus the online book. The live revision-2 tree is [RajaSrinivasan/AdaSkills](https://github.com/RajaSrinivasan/AdaSkills), default branch `bookrev2`. Older merge messages on that repo refer to `RajaSrinivasan/TechAdaBook`. `https://rsrinivasan.quarto.pub/techadabook/` returned HTTP 404 when fetched for this plan.

**`bookrev2` layout that cloner would copy from:**

```
AdaSkills/
  Book/src/                 Quarto book
  Projectlets/
    Makefile                PROJECTS=00_hello; make all / release / book
    buildall.sh
    00_hello/
      alire.toml            crate name "hello", executable "hello"
      hello.gpr             Alire-generated config/hello_config.gpr
      Makefile              alr build; codemd listings; quarto render
      .gitignore            /obj/ /bin/ /alire/ /config/
      src/hello.adb
      src/dtypes.adb
      doc/                  Quarto chapter, codemd listings, execution logs
      log_hello.md
  Prj/dtypes/               another Alire example project
  toolkit                   git submodule -> gitlab.com/ada23/toolkit.git
  unittest/
```

`Projectlets/00_hello/doc/hello.qmd` titles the chapter from projectlet `01_hello`, while the directory on disk is `00_hello`. The Makefile at `Projectlets/` lists only `00_hello`.

**Other AdaSkills branches differ:**

- `master` has `book.v1/`, `Prj/`, submodules `toolkit` and `codemd`. It has no `Projectlets/` directory.
- `AddChapter` has a flatter `hello/` tree (`hello.gpr`, `hello.adb`, and sibling `.adb` files, no Alire manifest in that listing).

So "support AdaSkills" means, at minimum, cloning a directory such as `Projectlets/00_hello` out of a git repo, then substituting the new project name into `alire.toml`, the `.gpr` file, sources, and the Makefile. Which branch and which directory are the catalog entries is an open question.

`assignments/templates/` holds LaTeX book files (`main.tex`, `coverpage.tex`), not Ada project skeletons.

## 2. Part 1 — Ada library modeled on spf13/cobra

### 2.1 Goal and scope

Cobra ([spf13/cobra](https://github.com/spf13/cobra)) organizes a CLI as a tree of commands. A command has a name, help text, flags, positional-argument rules, and an action. Flags are local to one command or persistent on that command and its children. Help, usage, and `--version` are generated from those declarations.

The Ada library provides that core, sized for `cloner` and for later toolkit CLIs:

- command tree and subcommands
- persistent and local flags
- typed flags: boolean, string, integer, and a repeatable string flag (needed for macros)
- positional arguments with a small set of count checks
- generated help and usage
- `--version` on the root when a version string is set
- errors that name the command, print usage, and return a non-zero status

Deliberately left out of the first library, because `cloner` does not need them:

- shell completion (bash, zsh, fish, PowerShell) and Active Help
- man-page or Markdown doc generation
- Viper-style config files and environment binding
- command aliases, suggestion / Levenshtein "did you mean"
- help groups
- flag groups (required-together, mutually exclusive, one-required) beyond a single pair the `update` command can check itself
- `PreRun` / `PostRun` hook chains
- `TraverseChildren` parsing of parent local flags
- a project generator like `cobra-cli`

**Proposal.** Add aliases and a required-flag check only if a later command needs them. Do not block `cloner` on them.

### 2.2 Where it lives

**Proposal.** New Alire library crate at `cobra/`, sibling of `adalib/`:

```
cobra/
  alire.toml
  cobra.gpr
  src/
  tests/
```

Reasons grounded in the repo:

- `adalib` is a teaching library of unrelated units (`numlib`, `morsecode`, `csv`, `git`). A CLI framework has its own tests and its own version.
- `utilities/cloner` can depend on both `cobra` and `adalib` (git, dirwalk, word lists).
- `adalib` stays free of a CLI dependency.

Package names follow the existing lowercase style (`git`, `cli`, `tables`):

| Package | Contents |
| --- | --- |
| `cobra` | Root types, `Execute`, version, error status |
| `cobra.commands` | Command tree, subcommands, run callback |
| `cobra.flags` | Flag definitions and parsed values |
| `cobra.help` | Help and usage text |

Child units use Ada dotted names (`cobra.commands`), matching `logging.file` already in `adalib`.

### 2.3 Relation to `GNAT.Command_Line`

`templates/clitool`, `utilities/codemd`, `utilities/gitrev`, and the example CLIs (`frep`, `dglogs`, `vrex`) all call `GNAT.Command_Line` directly: one `Command_Line_Configuration`, `Define_Switch`, `Getopt`, then `Get_Argument` in a loop. That API scans one option set for the whole process. It does not select a subcommand, inherit persistent flags, or print per-command help.

**Proposal.**

- The new library owns subcommand selection, persistent-flag inheritance, help text, and argument-count checks.
- Flag spelling stays familiar: `-v`, `--verbose`, `--output file`, `--output=file`.
- Implementation may call `GNAT.Command_Line` only inside a single command after the subcommand path is known. The public API does not expose `GNAT.Command_Line` types, so a future parser change does not rewrite `cloner`.
- Existing tools and `templates/clitool` keep using `GNAT.Command_Line`. This project does not migrate them.
- A later template can show a `cobra`-based `cli` package. That template is separate work, after the library exists.

### 2.4 API sketch

The sketch is Ada-shaped and incomplete on purpose. Names can change in review. Library-level state is explicit: the caller builds a tree, then calls `Execute`.

```ada
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

package cobra is

   type Exit_Code is range 0 .. 255;
   Success : constant Exit_Code := 0;
   Failure : constant Exit_Code := 1;
   Usage   : constant Exit_Code := 2;

   type Command is limited private;
   type Command_Access is access all Command;

   type Run_Handler is access procedure
     (Self : in out Command; Status : out Exit_Code);

   function Create
     (Name    : String;
      Short   : String;
      Handler : Run_Handler := null) return Command_Access;

   procedure Set_Long (Self : in out Command; Text : String);
   procedure Set_Version (Self : in out Command; Text : String);
   --  Root only. When set, Execute recognizes --version.

   procedure Add_Command
     (Parent : in out Command; Child : not null Command_Access);

   procedure Add_Flag_Bool
     (Self       : in out Command;
      Long       : String;
      Short      : String := "";
      Persistent : Boolean := False;
      Default    : Boolean := False;
      Help       : String);

   procedure Add_Flag_String
     (Self       : in out Command;
      Long       : String;
      Short      : String := "";
      Persistent : Boolean := False;
      Default    : String := "";
      Help       : String);

   procedure Add_Flag_Integer
     (Self       : in out Command;
      Long       : String;
      Short      : String := "";
      Persistent : Boolean := False;
      Default    : Integer := 0;
      Help       : String);

   procedure Add_Flag_Strings
     (Self       : in out Command;
      Long       : String;
      Short      : String := "";
      Persistent : Boolean := False;
      Help       : String);
   --  Repeatable. cloner uses this for --macro name=value.

   procedure Require_Args
     (Self : in out Command; Min : Natural; Max : Natural);
   --  Max = Natural'Last means no upper bound.

   function Flag_Bool    (Self : Command; Long : String) return Boolean;
   function Flag_String  (Self : Command; Long : String) return String;
   function Flag_Integer (Self : Command; Long : String) return Integer;
   function Flag_Strings (Self : Command; Long : String)
      return Word_List;  -- concrete list type fixed in the crate

   function Arg_Count (Self : Command) return Natural;
   function Arg (Self : Command; Index : Positive) return String;

   function Execute
     (Root : not null Command_Access;
      Args : String := "") return Exit_Code;
   --  Empty Args means Ada.Command_Line. Help and --version return Success
   --  after printing. Parse errors print to Standard_Error and return Usage.
   --  A handler sets Status to Failure for a runtime error.

end cobra;
```

**Proposal for parse rules** (Cobra-like, enough for `cloner`):

- The first non-flag token that matches a child command name selects that child. Remaining tokens are parsed by the child.
- Persistent flags may appear before or after the subcommand name.
- Local flags are accepted only for the selected command.
- `--` ends flag parsing. Later tokens are positional.
- `-h` and `--help` print help for the selected command and do not run the handler.
- Unknown command or unknown flag: message, usage, exit `Usage`.
- A command with children and no handler prints help when invoked with no subcommand.

`cloner` root persistent flags, proposed: `--verbose` / `-v`, `--index` (catalog path), `--help`, `--version`.

### 2.5 Library tests

Ada test driver using `adalib`'s `ut`, or a small driver in `cobra/tests` if the crate should not depend on `adalib`. **Proposal:** depend on `adalib` only for `ut`, and keep the parser independent of `git`.

Cases:

- root help and subcommand help
- persistent flag before and after the subcommand
- local flag rejected on a sibling command
- `--flag=value`, `--flag value`, `-f value`
- repeatable `--macro`
- missing required positional, extra positional
- `--version` only when `Set_Version` was called
- unknown command exit status
- handler sees parsed flags and positionals

## 3. Part 2 — `cloner`

### 3.1 Location and build

`utilities/cloner/`, same shape as `utilities/gitrev`:

```
utilities/cloner/
  alire.toml          depends on cobra, adalib, and ada_toml
  cloner.gpr          with ../utilities.gpr; Exec_Dir ../bin
  src/
  tests/
  README.md
```

`alr build` in that directory produces `utilities/bin/cloner`. `utilities/buildall.py` already builds every `utilities/*/alire.toml`.

TOML: the repo has no TOML package. **Proposal:** depend on the Alire crate `ada_toml` (pure Ada, TOML 1.0, package `TOML`). That keeps new code Ada. A hand-written TOML subset is the fallback if Raja does not want an external crate.

Git: use the `git` executable. **Proposal:** add a small `git` helper in `cloner` (or extend `adalib.git`) that runs an argv list and returns status plus output. The current `git.Clone` always creates `dir/<branch>` and treats an existing directory as success, which does not match "clone this template into a cache directory".

Directory walk: `dirwalk` can list files. Copying also needs directories, symlinks, and permission bits. **Proposal:** `cloner` walks with `Ada.Directories` and copies with a stream copy, and uses `dirwalk` only where its file-only contract fits. Record the choice in the implementation notes if `dirwalk` is extended instead.

### 3.2 Commands

Spec usage, with the gaps marked later:

```
cloner create myproject directory template_name
cloner list
cloner update myproject template_name --new-files
cloner update myproject template_name --replace
cloner index <index_file.toml>
```

**Proposal.** Command tree:

```
cloner [--verbose] [--index PATH] [--version]
  create NAME [DIRECTORY] [TEMPLATE] [--macro NAME=VALUE]... [--dry-run]
  list
  update PROJECT [TEMPLATE] (--new-files | --replace) [--macro NAME=VALUE]...
  index INDEX_FILE
  help [COMMAND]
```

**Proposal.** `create` positionals:

1. `NAME` — project name. Required. Becomes the built-in macro `name`.
2. `DIRECTORY` — destination path. If omitted, destination is `./NAME`.
3. `TEMPLATE` — catalog name. If omitted, the catalog default is used.

The spec writes `cloner create myproject directory template_name`. This plan treats the word `directory` as the destination path, not as a keyword. Raja should confirm.

`update` takes the project directory as `PROJECT`. The template name is optional when the project stamp (below) already records which template was used.

`--new-files` and `--replace` are mutually exclusive. `update` with neither flag is a usage error.

### 3.3 Template sources

A template is one of:

| Kind | Example | How cloner gets a tree |
| --- | --- | --- |
| Directory inside a git repo, remote | `https://github.com/RajaSrinivasan/toolkit` + `templates/clitool` | Shallow clone into a cache, then read that subdirectory |
| Whole git repo, remote | a repo whose root is the project skeleton | Shallow clone; the repo root is the template. Skip the `.git` directory when copying |
| Local git repo, optional subdirectory | a checkout on disk | Read the subdirectory directly. Do not modify the source checkout |
| Local directory that is not a git repo | a work-in-progress template | Copy that directory. **Proposal:** allowed, because template authors need it. The spec names git sources; local plain directories are an extension |

**Proposal.** Cache clones under `$XDG_CACHE_HOME/cloner/` or `~/.cache/cloner/`, keyed by URL and revision. `create` and `update` refresh the cache clone (`git fetch`) before copying. Offline use works when the cache already holds the revision.

Branch or tag: catalog field `rev`. Default: the remote default branch, via `git.DefaultBranch` or `git ls-remote`.

Subdirectory missing, clone failed, or `git` not on `PATH`: error, no destination written.

### 3.4 Catalog and `list`

**Proposal.** Runtime catalog is a TOML file. Search order:

1. `--index PATH`
2. environment variable `CLONER_INDEX`
3. `./cloner.toml` in the current directory
4. `~/.config/cloner/index.toml`
5. an index installed next to the `cloner` binary, if present

`cloner list` prints each template name, one-line description, and source. It does not clone.

Proposed catalog shape:

```toml
default = "clitool"

[[templates]]
name = "clitool"
description = "Alire command-line executable"
git = "https://github.com/RajaSrinivasan/toolkit"
path = "templates/clitool"
rev = "main"

[[templates]]
name = "hello"
description = "AdaSkills projectlet skeleton"
git = "https://github.com/RajaSrinivasan/AdaSkills"
path = "Projectlets/00_hello"
rev = "bookrev2"
```

The `hello` entry is an illustration of the public AdaSkills layout. It is not a commitment that `00_hello` is already a cloner template: those files contain the literal names `hello` and `00_hello`, and they do not yet contain placeholders or `$[...]` directives.

A starter catalog can live at `templates/index.toml` in this repo once implementation starts. Adding that file is implementation work, not part of this plan PR.

### 3.5 `create`

**Proposal.**

1. Resolve the template from the catalog, or accept a template argument that is itself a git URL or a local path (**Proposal:** yes, so a one-off template does not need a catalog edit). A bare name always means a catalog entry.
2. Materialize the template tree in a temporary directory.
3. Refuse if the destination path exists. Do not merge into an existing directory. Print the path and exit non-zero.
4. Create the destination and copy the processed tree into it.
5. Write a stamp file `.cloner.toml` in the destination (see 3.11).
6. On any error after the destination was created, remove the destination if this run created it. Leave a pre-existing path untouched.

`--dry-run` prints the file actions and writes nothing.

The new project is a normal directory. `create` does not run `git init` and does not run `alr build`. **Proposal:** leave those to the user. A template Makefile may document them.

### 3.6 Macros and placeholders

Spec: optional macro definitions replace placeholders in template files.

**Proposal.**

- Built-in macros, always defined: `name` (the project name), `template` (catalog name), `year` (current year).
- User macros: `--macro author=Raja` or `--macro author:Raja`. Repeatable. A later `--macro` for the same name replaces the earlier one.
- `NAME=VALUE` on the command line is accepted only after `--macro`. Bare `key=value` positionals are rejected so they are not confused with the project name.
- Placeholder syntax: `{{name}}`. Optional spaces inside the braces: `{{ name }}`. The macro name is letters, digits, and underscore.
- Replacement is literal. The value is not re-scanned for placeholders.
- Unknown placeholder: leave `{{unknown}}` in the output and count it. **Proposal:** `create` fails if any unknown placeholder remains, unless `--allow-unknown` is set. Silent leftovers produce a project that does not compile.
- A placeholder may appear in file contents and in file and directory names.
- `$$` is not special. A literal `{{` is written `\{{` (**Proposal**).

Macros also feed directives: `s/{{name}}/ignored/` is unnecessary if placeholders already expand, but a directive may mention a macro in `old_text` or `new_text`. Expansion of `{{...}}` happens before directives on that line. See 3.8.

### 3.7 File and directory names

**Proposal.**

- After the walk order is fixed, each path component is rewritten by placeholder expansion, then by a directive if the component's template name contains one. The usual case is a file named `{{name}}.gpr` becoming `myproject.gpr`.
- A rename that would escape the destination (`..`, absolute path, empty name) is an error.
- Two template paths that expand to the same destination path are an error.
- Directory rename applies to the directory and to everything copied under it.

### 3.8 Per-line directives `$[...]`

Spec: each line may have a command `$[command]`, with examples:

- `s/old_text/new_text/` substitute
- `d/old_text/`
- `x/execute system command and capture output/`
- `f//` rename the file

**Proposal** for the gaps. Raja should confirm each bullet.

**Recognition.** A directive is the text `$[` ... `]` on a line. It may sit anywhere on the line. A line may contain more than one directive. `$$[` writes a literal `$[` and is not a command.

**The directive text itself.** After the command runs, the `$[...]` span is removed from the line. The rest of the line stays. If the line then contains only whitespace, the line is dropped, including its newline. A directive that is the only content of the line therefore leaves no blank line.

**Order on one line.** Placeholders expand first. Directives then run left to right. A substitution sees text already changed by an earlier directive on the same line.

**Order in a file.** Lines run from top to bottom. A directive does not see lines below it. `x/` output is inserted in place and is not scanned again for directives or placeholders.

**Delimiters.** The character immediately after the command letter is the delimiter. The spec examples use `/`. Any single character is accepted, so a path can be written `s#/old#/new#`. The closing delimiter is required. A missing delimiter is an error that names the file and line.

**`s/old/new/`.** Replace every occurrence of `old` on that line with `new`. Literal text, not a regular expression, in the first version. Empty `old` is an error. Empty `new` deletes the matched text. `old` not found: leave the line unchanged (**Proposal**; the alternative is an error).

**`d/old_text/`.** Delete every occurrence of `old_text` on that line. Equivalent to `s/old_text//`. **Proposal.** The other reading, "delete the whole line when it contains `old_text`", stays an open question. The spec writes `d/old_text/` with the same slash shape as `s/`, which fits deletion of the matched text.

**`x/command/`.** Run `command` with the shell (`/bin/sh -c` on Unix). Capture standard output. Standard error passes through to cloner's standard error. Replace the directive span with the captured output. If the output ends with a newline and the directive was the whole line, keep a single trailing newline. Non-zero exit status: error, `create` fails, destination rolled back.

Working directory for `x/`: the temporary template tree, not the destination. **Proposal.** The command text has already had placeholders expanded, so `x/echo {{name}}/` can work.

`x/` is powerful and runs template-controlled commands. **Proposal:** `create` and `update` refuse `x/` unless `--allow-exec` is set, and `list` shows which templates contain `x/`. If Raja wants `x/` always on, drop that flag.

**`f//` rename.** Spec shows `f//` and says "rename the file". **Proposal:** `f/new_name/` renames the file currently being written. `new_name` is a file name, not a path with directories. Placeholders in `new_name` are expanded. The `f` directive may appear on any line; the rename happens when the file is finished, and two different `f` names in one file are an error. `f//` with an empty name is an error. Directory rename stays with placeholder expansion in the directory name, unless Raja wants `f` to rename directories too.

**Errors.** Unknown command letter, malformed directive, failed `x/`, illegal rename: stop, report `file:line`, exit non-zero.

**Where directives run.** Text files only. See 3.9.

### 3.9 Binary files

**Proposal.** A file is binary if the first 8 KiB contain a NUL byte. Binary files are copied byte for byte. Placeholders and directives inside them are not interpreted. The destination file name still gets placeholder expansion, so `icons/{{name}}.png` can be renamed while the PNG bytes stay unchanged.

Symlinks: copy the link text. If the link text contains `{{name}}`, expand it. Do not follow the link out of the template.

Empty directories are created.

### 3.10 `update`

Spec: `cloner update myproject template_name --new-files` for new files only, and `--replace`.

**Proposal.**

`update` reads `.cloner.toml` in the project. If the stamp is missing, `update` stops and says the directory was not created by cloner. It does not guess.

The stamp records, for each generated file, the relative path and a SHA-256 of the bytes cloner wrote.

- `--new-files`: render the template again. Copy a file only when the destination path does not exist. Existing files stay as they are, including files the user edited. New directories are created. The stamp gains entries for the files just added.
- `--replace`: render the template again. For each generated path:
  - destination missing: write it
  - destination exists and its hash equals the stamp: overwrite with the new render, update the stamp
  - destination exists and its hash differs from the stamp: the user edited it. Leave it unchanged and print `kept edited file: PATH`
  - A final summary lists kept files. Exit status is success if the only skips were edited files. **Proposal.** `--force` with `--replace` overwrites edited files too. Without `--force`, user edits win.

`--replace` does not delete files that disappeared from the template. **Proposal:** print them as `no longer in template: PATH` and leave them on disk.

`--new-files` and `--replace` both re-read macros from the stamp, then apply any `--macro` given on the `update` command line. The project name in the stamp does not change.

### 3.11 Stamp file

**Proposal.** `.cloner.toml` in the project root:

```toml
name = "myproject"
template = "clitool"
source_git = "https://github.com/RajaSrinivasan/toolkit"
source_path = "templates/clitool"
source_rev = "main"
created_commit = "abc1234"

[macros]
name = "myproject"
author = "Raja"

[[files]]
path = "alire.toml"
sha256 = "..."
```

The stamp is written by `create` and updated by `update`. Users may commit it. `update` needs it to tell an untouched generated file from an edited one.

### 3.12 `index`

Spec: `cloner index <index_file .toml>`.

**Proposal.** `index` writes a catalog file. It does not replace `list`.

- If `INDEX_FILE` does not exist, create it with the `default` and `[[templates]]` tables from section 3.4, filled from templates discovered under the current directory's `templates/*` when that directory exists, otherwise an empty catalog with a comment header.
- If `INDEX_FILE` exists, read it, print the entries, and exit. Do not rewrite a file the user already has.
- A later flag `--refresh` can rescan and rewrite. Not in the first version.

`list` reads the catalog. `index` produces or shows the file named on the command line.

### 3.13 Safety summary

| Situation | Behavior (proposal) |
| --- | --- |
| `create` destination exists | Refuse. No writes. |
| `create` fails mid-copy | Remove the destination this run created. |
| `update` on a directory with no stamp | Refuse. |
| `update --new-files` | Add missing files only. |
| `update --replace` | Overwrite only files whose hash still matches the stamp. |
| User-edited file | Kept, and named in the output. |
| Path escape after rename | Error. |
| `x/` without `--allow-exec` | Error before any destination write. |
| Template tries to write outside the destination | Error. |

### 3.14 AdaSkills fit

A usable AdaSkills template needs placeholder or directive edits that do not exist in `Projectlets/00_hello` today. Implementation can still prove the clone path:

1. Copy `templates/clitool` through `create` with a new name, after a template revision adds `{{name}}` in `alire.toml`, `clitool.gpr`, and the source units. Until those placeholders exist, a raw copy leaves the crate named `clitool`.
2. Copy `Projectlets/00_hello` from AdaSkills `bookrev2` as a second fixture, and record which strings must change (`hello`, `Hello`, `00_hello`) before that tree is a real template.

Cloner does not need to understand Alire. It copies and rewrites text. Building the result stays `alr build` in the new project.

## 4. Phased implementation and tests

Each phase lands only after its tests pass. Tests write under a temporary directory and under `utilities/cloner/tests/out/`, which CI uploads.

### Phase 0 — crate skeletons

- `cobra/` library crate and `utilities/cloner/` executable crate, both Alire, both Ada 2022.
- `cloner --help` runs and prints usage.
- Test: `alr build` for both crates.

### Phase 1 — command tree, flags, help, version

- Implement section 2.
- Test: the library cases in section 2.5, driven by an Ada test program. Capture stdout, stderr, and exit status.

### Phase 2 — catalog, `list`, `index`

- Read the proposed TOML catalog with `ada_toml`.
- `list` and `index` as proposed.
- Test: fixture catalog; `list` output golden; `index` creates a file; second `index` on that file does not clobber it; bad TOML exits non-zero.

### Phase 3 — fetch and raw copy

- Resolve local directory, local git subdirectory, and a `file://` git repo created by the test.
- `create` copies a tree and refuses an existing destination.
- No placeholders yet.
- Test: file contents match the fixture; existing destination is refused; missing template path fails; `.git` is not copied.

Network clones are a separate test, skipped when the environment has no network. CI can run the `file://` cases without GitHub.

### Phase 4 — macros and path names

- `{{name}}` in contents and in file and directory names.
- `--macro`.
- Test: `{{name}}.gpr` becomes the project file name; unknown placeholder fails; binary file with a NUL is copied unchanged while its name still expands.

### Phase 5 — directives

- `s/`, `d/`, `x/`, `f/`, removal of `$[...]`, `$$[`, delimiter choice, error line numbers.
- Test: one fixture file per command; `x/` gated by `--allow-exec`; failed `x/` rolls back; `f/new.txt/` renames.

### Phase 6 — stamp and `update`

- Write `.cloner.toml`.
- `--new-files` adds only absent paths.
- `--replace` refreshes untouched files and keeps edited files.
- Test: edit a generated file, run both update modes, compare hashes and the summary lines.

### Phase 7 — docs and CI

- `utilities/cloner/README.md` with the confirmed command syntax.
- Workflow jobs below.

Suggested local test entry point, matching `codemd`:

```sh
bash utilities/cloner/tests/run.sh
```

The script builds nothing by itself; CI builds first and passes `CLONER=utilities/bin/cloner`.

## 5. CI proposal

Do not change `.gitlab-ci.yml`.

Extend `.github/workflows/devops.yaml`, which already uses `ghcr.io/rajasrinivasan/devops:main`. Keep the existing `build` job. Add jobs so a library failure and a cloner failure are separate artifacts:

| Job | Steps | Artifact name |
| --- | --- | --- |
| `cobra` | `alr --non-interactive build` in `cobra/`, then the library tests | `toolkit-cobra` |
| `cloner` | build `adalib`, `cobra`, and `utilities/cloner`, then `utilities/cloner/tests/run.sh` | `toolkit-cloner` |

Every new job:

- `runs-on: ubuntu-latest`
- `container.image: ghcr.io/rajasrinivasan/devops:main`
- writes logs under `ci-logs/` with `tee`
- upload step `if: always()`, `retention-days: 30`, `if-no-files-found: warn`
- artifact paths include `ci-logs/` and `utilities/cloner/tests/out/` (and the built `utilities/bin/cloner` on the cloner job)

The existing Ada workflow already runs `utilities/buildall.py`, so `utilities/cloner` will be built there once the crate exists. **Proposal:** also add the cloner test script to `ada.yml`, with the same `if: always()` upload, so both workflows keep the binary and the test output. The required new coverage is the devops workflow named in the request.

This plan PR changes only `plans/cloner.md`. Workflow edits belong to the implementation.

## 6. Open questions for Raja

1. **Placeholder syntax.** Is `{{name}}` acceptable, or should placeholders look like `@NAME@`, `${NAME}`, or something already used in AdaSkills sources?
2. **`d/old_text/`.** Delete each occurrence of `old_text` on the line, or delete the whole line when it contains `old_text`?
3. **`f//`.** Does `f/new_name/` rename the current file? Can it rename a directory? What should the empty form `f//` do?
4. **`s/` matching.** Literal text only, or regular expressions? If `old_text` is absent, leave the line or fail?
5. **Directive placement.** May `$[...]` appear in the middle of a line, or only as the whole line? Is one directive per line the rule?
6. **`x/` and the shell.** Always allowed, or only with `--allow-exec`? Should the command run in the template tree or in the destination?
7. **`create` positionals.** In `cloner create myproject directory template_name`, is `directory` the destination path? If the destination is omitted, is `./myproject` the right default?
8. **Default template.** Which catalog name is the default when `create` gets no template? Is it `clitool`?
9. **Catalog at runtime.** Where does an installed `cloner` find the catalog: a path baked in, `~/.config/cloner/index.toml`, a URL, or a file inside the toolkit checkout?
10. **`cloner index`.** Should it generate the TOML file, read and print an existing file, or both? What fields must each template entry contain?
11. **Template argument.** Catalog name only, or also a git URL and a local path?
12. **AdaSkills source.** Which repo, branch, and directories are the supported projectlet templates? `bookrev2` `Projectlets/00_hello` is the layout found publicly. `master` has no `Projectlets/` directory.
13. **Update and edits.** On `--replace`, keep user-edited files (hash differs from the stamp), or overwrite them? Is a stamp file `.cloner.toml` acceptable?
14. **`--new-files` without `--replace`.** Confirm that existing files, edited or not, stay untouched.
15. **Macros on the command line.** Is `--macro name=value` the spelling, and can macros also come from a file?
16. **Library location.** New crate `cobra/` as proposed, or packages inside `adalib/`?
17. **TOML dependency.** Is the Alire crate `ada_toml` acceptable for reading and writing the index and the stamp?
18. **Git helper.** May `cloner` call `git` itself, or should `adalib.git` grow a general clone-to-directory operation first?
19. **Post-create steps.** Should `create` run `git init` or `alr build`, or only write files?
20. **Binary rule.** Is "NUL byte in the first 8 KiB" the right binary test, or should templates mark binary paths in the catalog?

## 7. Out of scope for the first implementation

- Migrating `codemd`, `gitrev`, or `templates/clitool` onto the new library
- Editing `.gitlab-ci.yml`
- Publishing crates to the Alire index
- Changing AdaSkills projectlets into templates (that is content work in the AdaSkills repo, after the placeholder syntax is chosen)
- Windows-specific shell differences beyond documenting that `x/` uses the platform shell
