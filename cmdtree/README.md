# cmdtree

`cmdtree` is a Cobra-style command tree library for Ada command-line tools.
It is an Alire library crate, written in Ada 2022, and lives next to `adalib/`.

A command-line tool is described as a tree of commands. Each command has a
name, help text, flags, positional-argument rules, and a handler. A flag is
local to one command, or persistent on that command and all its subcommands.
Help, usage, and `--version` are generated from these declarations.

The design is in `plans/cloner.md` (revision 2, which keeps the library design
of revision 1, section 2). The library was called `cobra` there; it is named
`cmdtree` now.

## What it does

- A tree of commands and subcommands, nested to any depth.
- Persistent and local flags of four kinds: boolean, string, integer, and a
  repeatable string flag.
- Checks on the number of positional arguments (a minimum and a maximum).
- Generated help (`-h`, `--help`) for the root and for every subcommand, and
  generated usage lines.
- `--version` on the root, when the program sets a version.
- Errors that name the command, print its usage on standard error, and return
  exit status 2.

Left out on purpose, as in the plan: shell completion, man-page or Markdown
generation, configuration files and environment binding, command aliases and
"did you mean" suggestions, help groups, flag groups, `PreRun`/`PostRun` hooks,
and a project generator.

## Packages

| Package | Contents |
| --- | --- |
| `cmdtree` | Exit codes `Success` (0), `Failure` (1), `Usage` (2); the `Command` type; `Run_Handler`; `String_List`; `Execute` |
| `cmdtree.commands` | `Create`, `Add_Command`, `Set_Long`, `Set_Version`, `Set_Use`, `Require_Args`, `Name`, `Path`, `Arg_Count`, `Arg` |
| `cmdtree.flags` | `Add_Flag_Bool`, `Add_Flag_String`, `Add_Flag_Integer`, `Add_Flag_Strings`, `Flag_Bool`, `Flag_String`, `Flag_Integer`, `Flag_Strings`, `Flag_Changed` |
| `cmdtree.help` | `Help`, `Usage`, `Print_Help`, `Print_Usage` |

## Using the library

A program that uses `cmdtree` depends on the crate by path, for example in its
`alire.toml`:

```toml
[[depends-on]]
cmdtree = "*"

[[pins]]
cmdtree = { path = '../../cmdtree' }
```

The program then:

1. Creates the root command and its subcommands with `cmdtree.commands.Create`.
   Each command gets a handler, `procedure (Self : in out Command; Status : out Exit_Code)`,
   which must be a library-level procedure (not nested), because it is used
   through an access value.
2. Adds the subcommands with `Add_Command` and declares flags with the
   `Add_Flag_*` procedures of `cmdtree.flags`. `Persistent => True` makes a flag
   persistent.
3. Optionally sets the version on the root (`Set_Version`), a longer
   description (`Set_Long`), the positional part of the usage line (`Set_Use`),
   and the allowed number of positional arguments (`Require_Args (Self, Min, Max)`,
   where `Max = Natural'Last` means no upper bound).
4. Calls `cmdtree.Execute (Root)` and uses its result as the exit status.

Inside a handler, `Flag_Bool`, `Flag_String`, `Flag_Integer`, and `Flag_Strings`
read flags by their long name, and `Arg_Count` and `Arg` read the positional
arguments. A handler can read a persistent flag declared on a parent. A flag
that was not given returns its default. `Flag_Changed` tells whether a flag
was given on the command line. The handler sets `Status` to `Failure` for a
runtime error.

`Execute (Root, Args)` with a non-empty `Args` string parses that string,
split on spaces, instead of `Ada.Command_Line`.

Declaring an invalid, reserved, or duplicate flag name raises
`cmdtree.flags.Flag_Error`. The names `help`, `-h`, and, on the root,
`--version` are reserved.

## Parsing rules

Flag parsing is done by `GNAT.Command_Line`, the GNAT library unit. `cmdtree`
uses its low-level `Getopt` function with its own `Opt_Parser`, which is fed
from the argument list. That lets the arguments come either from
`Ada.Command_Line` or from the `Args` parameter of `Execute`, and it keeps no
parser state between calls, so `Execute` can be called more than once in one
process. Each flag visible to the selected command is given to `Getopt` by its
long and short name, and `Getopt` is asked to return unrecognized switches and
plain arguments rather than raise an error, so that `cmdtree` reports errors
itself with its own messages.

`cmdtree` itself selects the subcommand, decides which flags are visible
(local flags of the selected command plus persistent flags of its ancestors),
checks the number of positional arguments, generates help, and reports errors.
No `GNAT.Command_Line` type is part of the public API.

`GNAT.Command_Line` does not treat `--` as the end of the flags, so `cmdtree`
splits the arguments at the first `--` and gives `Getopt` only the part before
it. `Getopt` also does not accept a value attached to a short flag (`-nvalue`)
or a value given to a boolean flag (`--name=false`). When `Getopt` returns such
an argument as unrecognized, `cmdtree` reads it as that spelling, so these
spellings still work.

- The command is selected first: the parser walks the arguments, skips flags
  and their values, and follows each argument that names a subcommand of the
  current command. A flag of a subcommand may therefore appear before the
  subcommand name.
- Persistent flags are accepted before or after the subcommand name. A local
  flag is accepted only for the command that declares it; on a sibling or on
  a subcommand it is an unknown flag.
- Flag spellings: `--name`, `--name=value`, `--name value`, `-n`, `-n=value`,
  `-n value`, and `-nvalue`. Boolean short flags can be grouped, as in `-vh`.
- A boolean flag is `True` when given. `--name=true` and `--name=false`
  (also `1` and `0`) are accepted.
- A flag that takes a value and is written `--name=` with an empty value is
  an error: "flag --name needs a value".
- A repeatable string flag collects one value per occurrence, in order.
- `--` ends flag parsing. Later arguments are positional, or, where a
  subcommand is expected, an unknown command.
- `-h` and `--help` print the help of the selected command and do not run
  its handler. `--version` on the root prints `<name> version <version>` when a
  version is set; when none is set, it is an unknown flag. Help and version
  return `Success`.
- A command that has subcommands and no handler prints its help when it is
  called without a subcommand. The root of the example behaves this way.
- Where a subcommand is expected, an argument that names none is an unknown
  command, unless the command sets `Require_Args`, in which case such
  arguments are positionals.
- An unknown command, an unknown flag, a missing flag value, a bad flag
  value, a missing required positional, or an extra positional prints
  `Error: ...`, a blank line, the usage of the command, and a help hint on
  standard error, and returns `Usage` (2).

## Example: greeter

`examples/greeter` is a small program that uses `cmdtree`. It has a root
command, two subcommands, a persistent flag, and local flags:

```
greeter [--verbose|-v] [--version] [COMMAND]
  hello [NAME...] [--shout|-s] [--greeting|-g TEXT]
  repeat TEXT [--times|-n N] [--number]
```

`--verbose` is persistent on the root. `--shout` and `--greeting` are local to
`hello`; `--times` and `--number` are local to `repeat`.

Build and run it:

```sh
cd examples/greeter
alr build
../bin/greeter --help
bash tests/run.sh     # checks the sample runs below against tests/golden
```

Sample runs (the exit status is shown only when it is not 0):

```
$ greeter --help
greeter is a small example of the cmdtree command tree library.

Usage:
  greeter [flags] <command> [flags] [ARG...]

Available Commands:
  hello     Say hello to each NAME
  repeat    Print TEXT several times

Flags:
  -v, --verbose    Print a note about what the command does
  -h, --help       Show help for this command
      --version    Show the version

Use "greeter <command> --help" for more information about a command.

$ greeter
(prints the same help as --help)

$ greeter --version
greeter version 0.1.0

$ greeter hello Ada Grace
Hello, Ada!
Hello, Grace!

$ greeter hello -s Ada
HELLO, ADA!

$ greeter -v hello --greeting Hi Ada
[hello, greeting Hi]
Hi, Ada!

$ greeter repeat -h
Print TEXT several times

Usage:
  greeter repeat [flags] TEXT

Flags:
  -n, --times     How many times to print TEXT (default 1)
      --number    Number the lines
  -h, --help      Show help for this command

Global Flags:
  -v, --verbose    Print a note about what the command does

$ greeter repeat hi --times 3 --number
1: hi
2: hi
3: hi

$ greeter repeat
Error: missing required argument for "greeter repeat"

Usage:
  greeter repeat [flags] TEXT
Use "greeter repeat --help" for help.
[exit 2]

$ greeter hello --times 2
Error: unknown flag --times for "greeter hello"

Usage:
  greeter hello [flags] [NAME...]
Use "greeter hello --help" for help.
[exit 2]

$ greeter bogus
Error: unknown command "bogus" for "greeter"

Usage:
  greeter [flags] <command> [flags] [ARG...]
Use "greeter --help" for help.
[exit 2]

$ greeter repeat hi -n -1
Error: --times must not be negative for "greeter repeat"
[exit 1]
```

The last run shows a handler reporting a runtime error: it writes its own
message and sets `Status` to `Failure`.

The core of `examples/greeter/src/greeter.adb`:

```ada
Root   : constant Command_Access :=
  Create ("greeter", "Greet people from the command line");
Hello  : constant Command_Access :=
  Create ("hello", "Say hello to each NAME", Run_Hello'Access);
Repeat : constant Command_Access :=
  Create ("repeat", "Print TEXT several times", Run_Repeat'Access);
begin
   Set_Version (Root, "0.1.0");

   Add_Flag_Bool (Root, "verbose", "v", Persistent => True,
                  Help => "Print a note about what the command does");

   Add_Command (Root, Hello);
   Add_Flag_Bool (Hello, "shout", "s", Help => "Print in capital letters");
   Add_Flag_String (Hello, "greeting", "g", Default => "Hello",
                    Help => "Greeting word");
   Set_Use (Hello, "[NAME...]");

   Add_Command (Root, Repeat);
   Add_Flag_Integer (Repeat, "times", "n", Default => 1,
                     Help => "How many times to print TEXT");
   Require_Args (Repeat, 1, 1);
   Set_Use (Repeat, "TEXT");

   Ada.Command_Line.Set_Exit_Status
     (Ada.Command_Line.Exit_Status (Execute (Root)));
```

## Building and testing

```sh
cd cmdtree && alr build              # the library
cd cmdtree/tests && alr build        # the test program
bash cmdtree/tests/run.sh            # library tests
cd examples/greeter && alr build     # the example
bash examples/greeter/tests/run.sh   # example sample runs
```

The library tests are an Ada test program, `cmdtree/tests`, and the script
`cmdtree/tests/run.sh`. The test program builds one command tree and runs it
on its arguments; each handler prints the flags and positionals it saw. The
script runs 42 cases and records the command line, stdout, stderr, and exit
status of each under `cmdtree/tests/out/`, then compares stdout, stderr, and
exit status with `cmdtree/tests/golden/`. `UPDATE=1 bash cmdtree/tests/run.sh`
rewrites the golden files.

The cases cover the library tests listed in the plan: root and subcommand
help, a persistent flag before and after the subcommand, a local flag
rejected on a sibling command, `--flag=value`, `--flag value`, and `-f value`,
a repeatable flag, missing and extra positionals, `--version` only when
`Set_Version` was called, the exit status of an unknown command, and a
handler that sees the parsed flags and positionals.

The tests use a small driver and golden files, like `utilities/codemd`, and
not `adalib`'s `ut`. `ut` reports assertion failures through `logging` and does
not change the exit status, and these tests compare whole outputs and exit
statuses of a program. Keeping the library free of a dependency on `adalib`
also keeps it usable on its own.

## Continuous integration

The `cmdtree` job in `.github/workflows/devops.yaml` builds the library, the
test program, and the example in the `ghcr.io/rajasrinivasan/devops:main`
image, runs both test scripts, and uploads `ci-logs/`, both `tests/out/`
directories, and the binaries as the artifact `toolkit-cmdtree`, always,
including on failure.
