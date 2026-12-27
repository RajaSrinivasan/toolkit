# books

Search for books by author and title, then download a cover and the text of
one of the results. An example of calling web APIs over HTTPS and reading
JSON, following `plans/books.md`.

```
books search --author NAME --title TITLE [--limit N] [--save-json FILE]
books download [--pick N] [--from FILE] [--cover] [--text] [--out DIR] [--force]
```

## search

- Needs at least one of `--author` or `--title`.
- Queries the Open Library Search API
  (`https://openlibrary.org/search.json?author=...&title=...`) and asks for
  the fields `key`, `title`, `author_name`, `first_publish_year`, `cover_i`,
  `ia`, `has_fulltext`, and `id_project_gutenberg`.
- Prints a numbered list: title, authors, first publish year, Open Library
  key, and whether a cover and a text are available.
- Always saves the results as JSON so `download` can use them. The default
  file is `books-search.json` in the current directory; `--save-json FILE`
  chooses another name. The saved file has a small header with the query and
  the limit, followed by the raw Open Library response unchanged. The order
  of `docs` in the response is the numbering printed on screen.
- `--limit` defaults to 10.

## download

- Does not call the search API. It reads the saved search (`books-search.json`
  by default, or `--from FILE`) and takes result `--pick N`, or result 1.
- If the saved search is missing, unreadable, or not a saved search, it exits
  non-zero and says to run `books search` first. If `--pick N` is outside the
  saved list, it reports that and exits. It never searches.
- It has no `--author` or `--title` flags.
- Cover: `https://covers.openlibrary.org/b/id/{cover_i}-L.jpg`.
- Text: `https://www.gutenberg.org/ebooks/{id}.txt.utf-8` when the result has
  a Gutenberg id; otherwise the first Internet Archive id in `ia`,
  `https://archive.org/download/{id}/{id}_djvu.txt`. If the download is
  refused, it reports that and skips the text.
- Saves under `--out`, default `./downloads`, as `N-title-cover.jpg` and
  `N-title.txt`. With neither `--cover` nor `--text`, it downloads both when
  available. An existing file is kept unless `--force` is given.

Example:

```
books search --author austen --title "pride and prejudice"
books download --pick 2 --cover --text
```

## Libraries

- `cmdtree` (toolkit, pinned by path to `../../cmdtree`) for the command
  line. It parses flags with `GNAT.Command_Line`.
- `GNATCOLL.JSON` from the `gnatcoll` Alire crate to read the search response
  and the saved search.
- `utilada_curl` (Alire crate, on top of libcurl) for HTTPS GET, and
  `Util.Encoders.URI` from `utilada` to percent-encode the author and title.
- `Ada.Directories`, `Ada.Text_IO`, and `Ada.Streams.Stream_IO` for files.

## Build and test

```
cd examples/books
alr build            # writes ../bin/books
bash tests/run.sh    # offline tests, no network
```

The tests start a local Python server (`tests/server.py`) that stands in for
the four sites and serves the fixtures in `tests/fixtures/`. They point the
program at it with the environment variables `BOOKS_OPENLIBRARY_URL`,
`BOOKS_COVERS_URL`, `BOOKS_GUTENBERG_URL`, and `BOOKS_ARCHIVE_URL`, which
replace the default site addresses when set. Output goes to `tests/out/`.
`examples/build.sh` builds `books` and runs these tests.
