# codemd

`codemd` pulls marked regions out of a source file and writes them as Markdown
listings. Ada sources (`.adb`, `.ads`) are emitted as Quarto Ada fences. Other
files keep the numbered plain fence. `-X` runs a command and lists its output.

The flag below is off unless you pass it. Existing invocations are unchanged.

## Options

| Flag | Meaning |
| --- | --- |
| `-v`, `--verbose` | Extra diagnostics on standard error while formatting, and a switch dump on standard output |
| `-g`, `--gnatformat` | Format each Ada source with `gnatformat` before extracting it. Default off |
| `-l`, `--listing` | Listing switch (accepted; extraction does not require it) |
| `-x`, `--extract` NAME | Extract one segment. Omit it to walk every segment |
| `-c`, `--caption` TEXT | Caption used when the segment does not set one |
| `-L`, `--line-numbers` FROM-COUNT | List a line range instead of a segment. `FROM` alone lists 8 lines |
| `-X`, `--execution-log` COMMAND | Run COMMAND and list its output. No source file is read |
| `-O`, `--output-file` FILE | Accepted for command output |
| `-D`, `--output-dir` DIR | With a full extract, write each segment to `DIR/<segment>.md` |

Segments are marked in the source:

```ada
-- codemd: begin segment=demo caption="Demo procedure"
procedure Demo is
begin
   null;
end Demo;
-- codemd: end
```

`-- codemd: skipbegin` … `-- codemd: skipend` drops the enclosed lines from the
listing.

## `--gnatformat`

Pass `-g` or `--gnatformat` to format Ada sources before they are read.

* Only `.adb` and `.ads` files are formatted. Shell, GPR, and every other
  input is processed exactly as it is without the flag.
* `-X` / `--execution-log` ignores the flag. Command output does not change.
* The source you named is never opened for writing. `codemd` copies it to a
  temporary directory (`$TMPDIR`, or `/tmp`), runs
  `gnatformat --no-project` on that copy, reads the copy, then deletes the
  directory.
* `--no-project` means gnatformat's default style (width 79, indent 3), not
  switches from a `.gpr` in the working directory. The copy is not part of
  that project. Format the tree yourself and omit `-g` when a project file
  carries the style you want.
* The source has to be valid Ada. `gnatformat` rejects snippets that are not a
  compilation unit.
* Listings still name the path you passed. The temporary path is not printed.
* If `-g` is set for an Ada file and `gnatformat` is not on `PATH`, or it
  exits non-zero, `codemd` writes the reason to standard error and exits 1.
  It does not emit a listing for that file. A warning plus the unformatted
  text would look like success.

```sh
codemd --gnatformat -x demo src/demo.adb
codemd -g -D listings src/pkg.ads src/pkg.adb
```

## Install gnatformat

`utilities/install-gnatformat.sh` installs the prebuilt Alire crate
`gnatformat_bin` (pinned) when `gnatformat` is not already on `PATH`. It does
not build libadalang. The executable is placed in `$HOME/.alire/bin`:

```sh
utilities/install-gnatformat.sh
export PATH="$HOME/.alire/bin:$PATH"
```

`utilities/build.sh` runs that script before it builds. If `gnatformat` is
already on `PATH`, the script prints the path it found and does not install
another copy.

GitHub Actions installs it in both the DevOps and Ada workflows, then adds
`$HOME/.alire/bin` to `PATH` for the listing tests. The DevOps image
(`ghcr.io/rajasrinivasan/devops`, from the root `Dockerfile` in
[RajaSrinivasan/devops](https://github.com/RajaSrinivasan/devops)) does not
install `gnatformat`. That image would need
`alr --non-interactive install gnatformat_bin` and `$HOME/.alire/bin` on
`PATH` for the tool to be present without the workflow step. This repository
does not change that image.

## Tests

From a built tree, with `utilities/bin/codemd` and, for the new checks,
`gnatformat` on `PATH`:

```sh
bash utilities/codemd/tests/run.sh
```

The golden files are the flag-off output. The `--gnatformat` checks compare
against a separate `gnatformat --no-project` run and against the non-Ada and
Execute goldens.
