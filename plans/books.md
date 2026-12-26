# Plan: `books` example, search and download books (revision 3)

Status: design only. Nothing is implemented.

Raja asked on Dec 26, 2026:

- Plan a project in `toolkit/examples/books` that searches for and downloads books by author and title.
- The project is an illustration of using APIs and standard formats such as JSON.
- Leverage GNAT libraries and Alire crates as much as possible.

Raja added on Dec 26, 2026: "do not repeat the search if possible." So `download` does not run the search again. It reads the results that `search` saved. See section 4.

Raja reviewed revision 1 on Dec 26, 2026: "Keep original response to avoid additional complexity. Sourcing - idea is great. How is the default name used?" He then agreed to have those two decisions recorded here. So the sources in section 3 and the raw Open Library response in section 4.1 are decided. The default saved-search name `books-search.json` was still open then.

Raja reviewed revision 2 on Dec 26, 2026. Told that the only open question left was whether `books-search.json` in the current directory is a good default name for the saved search, he replied "Sounds good". So that default name is decided (section 4.1). This accepts the default name only; it is not approval to implement or to merge.

Items marked **Proposal** are suggestions that Raja has not confirmed.

## 1. Goal

**Proposal.** `books` is an Ada 2022 command-line example. It searches for books by author and title, prints the matches, and downloads a cover and the text when a free copy exists. It shows how an Ada program calls a web API over HTTPS and reads the JSON it returns.

## 2. Location and build

Raja named the location `toolkit/examples/books` (Dec 26, 2026).

**Proposal.** Lay it out like `examples/greeter`:

```
examples/books/
  alire.toml
  books.gpr
  src/
  tests/
  README.md
```

- `alire.toml` sets `Ada_Version = "Ada2022"`, as `greeter` does.
- `books.gpr` writes the binary to `../bin`, so it lands in `examples/bin`.
- `alr build` builds it.
- `examples/build.sh` gets a line for `books`, so CI builds it. The CI job already uploads `examples/bin/*` as an artifact.

## 3. Sources

Decided by Raja on Dec 26, 2026 ("Sourcing - idea is great."): Open Library for search and covers, with Project Gutenberg and then Internet Archive for text.

- **Search** uses the Open Library Search API, which returns JSON and accepts `author` and `title` parameters. Example: `https://openlibrary.org/search.json?author=austen&title=pride+and+prejudice`. The request asks for `fields` that include `id_project_gutenberg`, because that field is left out unless it is requested. For Pride and Prejudice the response listed Gutenberg ids 1342, 42671, and 45186. The same `fields` list asks for `cover_i`, `ia`, and `has_fulltext`, which the download step needs.
- **Covers** come from the Open Library Covers API: `https://covers.openlibrary.org/b/id/{cover_i}-L.jpg`.
- **Text** comes from Project Gutenberg when the saved result has a Gutenberg id: `https://www.gutenberg.org/ebooks/{id}.txt.utf-8`. This text is clean plain text.
- **Fallback text.** When there is no Gutenberg id, use an Internet Archive scan listed in `ia`: `https://archive.org/download/{id}/{id}_djvu.txt`. That text is OCR from a scan, so it is noisier, and lending-only items do not give the full text. If the download is refused, report it and skip the text.
- **Not used.** Gutendex is not the primary search, because it timed out from the assistant's computer on Dec 26, 2026. Google Books is not used, because a request with no API key returned HTTP 429 (quota exceeded).

## 4. Commands

**Proposal** for the command names and flags, except the saved-search rule, which is Raja's decision (Dec 26, 2026).

The command line uses `cmdtree`, as `greeter` does, pinned by path to `../../cmdtree`. `cmdtree` parses flags with `GNAT.Command_Line` (PR #13, merged).

```
books search --author NAME --title TITLE [--limit N] [--save-json FILE]
books download [--pick N] [--from FILE] [--cover] [--text] [--out DIR] [--force]
```

### 4.1 `search`

- At least one of `--author` or `--title` is required.
- Prints a numbered list of matches: title, authors, first publish year, Open Library key, and whether a cover and a text are available.
- Always saves its results as JSON, so that `download` can use them later. `--save-json FILE` chooses the file name. Without it, the results go to a default file, `books-search.json` in the current directory. Decided by Raja on Dec 26, 2026 ("Sounds good").
- Decided by Raja on Dec 26, 2026 ("Keep original response to avoid additional complexity."): the saved file keeps the raw Open Library response, so the JSON itself can be inspected, plus a small header recording the query and the limit. The numbering in the saved file is the numbering printed on screen.

### 4.2 `download` and the saved search

Raja decided on Dec 26, 2026 that the search is not repeated if possible. The rule:

- `download` does not call the search API. It reads the JSON that `search` saved and takes result `--pick N` from it. Without `--pick`, it takes result 1.
- By default it reads `books-search.json` in the current directory. `--from FILE` names a different saved search.
- If the saved search file is missing, `download` does not search again. It exits with a non-zero status and a message telling the user to run `books search` first.
- **Proposal.** The same applies when the saved file cannot be read or is not a saved search, and when `--pick N` is outside the saved list: report the problem and exit without searching.
- `download` has no `--author` or `--title` flags, so there is no way to ask it to search.

Then:

- Saves files under `--out`, default `./downloads`.
- If neither `--cover` nor `--text` is given, downloads both when they are available.
- Does not overwrite an existing file unless `--force` is given.

Example session:

```
books search --author austen --title "pride and prejudice"
books download --pick 2 --cover --text
```

## 5. Libraries

**Proposal.**

- `cmdtree`, pinned by path to `../../cmdtree`, for the command line.
- `utilada_curl` (Alire crate, on top of libcurl) for HTTPS GET, including redirects.
- `gnatcoll` (Alire crate), for `GNATCOLL.JSON`, to parse the search response and the saved search file. This is the GNAT JSON library.
- `Ada.Directories`, `Ada.Text_IO`, and `Ada.Streams.Stream_IO` from the GNAT runtime for files.
- `Ada.Strings.UTF_Encoding` or equivalent GNAT support if URL encoding of the author and title needs it.
- No XML parser in the first version, because the chosen APIs return JSON or plain files.

## 6. Source files

**Proposal.**

- `src/books.adb`: builds the command tree and runs it.
- `src/books_http.ads` and `.adb`: GET a URL to a string or to a file.
- `src/books_search.ads` and `.adb`: build the Open Library URL, parse JSON into a list of books, print the list, and write the saved search file.
- `src/books_download.ads` and `.adb`: read the saved search file, select `--pick N`, and download the cover and text, Gutenberg first, then Internet Archive.
- `tests/`: saved JSON fixtures, so parser tests do not need the network.

## 7. Tests

**Proposal.**

- Unit tests parse fixture JSON: a hit with a Gutenberg id, a hit with only an Internet Archive id, and a hit with no full text.
- Command tests, in the style of `examples/greeter/tests`: `search` with neither `--author` nor `--title` is an error; `download` with no saved search file exits non-zero and prints the message to run `search` first; `download --from FILE` reads the named fixture; `--pick N` out of range is an error. These tests check that `download` makes no search request.
- A live search and download is a manual check, not a CI requirement, so CI does not depend on those sites.
- Test logs and outputs are saved as CI artifacts, always, including on failure.

## 8. Out of scope for the first version

A GUI, bulk download, Standard Ebooks, Google Books, and searching inside book text.

## 9. Open questions

None remain.

Decided on Dec 26, 2026:

- Sources: Open Library for search and covers, with Project Gutenberg and then Internet Archive for text (section 3).
- The saved search keeps the raw Open Library response, to avoid additional complexity (section 4.1).
- The default saved-search name is `books-search.json` in the current directory ("Sounds good", section 4.1).
