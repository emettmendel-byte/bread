# Task 4: Import reading history

**Yours:** `Views/YouView.swift`, plus new files. There is no mockup: use a native grouped `List`.

Let readers bring their shelves from Goodreads and StoryGraph.

- The You tab has an Import section. Keep it plain: no stats, profile or invented content.
- Pick a CSV with `.fileImporter` (remember security-scoped access). Detect Goodreads or StoryGraph from the header row, and explain clearly when the file is neither. Confirm the current export columns from public sources, not memory.
- Write a real CSV parser: quoted commas, escaped quotes, line breaks inside quotes, CRLF and a byte-order mark. Don't add a package. Goodreads writes ISBNs as `="978..."`.
- Map shelves: to-read → `.wantToRead`, currently-reading → `.reading`, read → `.finished` with the date read. Setting `status` stamps `finishedAt` with now, so set `finishedAt` afterwards.
- `Book` is keyed by Open Library work key. Look up by ISBN with `OpenLibrary.lookup(isbn:)`, then by title and author. If nothing matches, still import the book with a stable key such as `goodreads:<id>`.
- Go easy on Open Library: look up a few at a time, back off on errors, show progress and allow cancel. A library can hold over a thousand books.
- Show a preview with counts before importing. Never overwrite or duplicate books already in the library, and make running the import twice safe. Finish with what was added, skipped and unmatched.
- Once that works, add an optional one-time import from a public Goodreads shelf RSS link. Check that the feed still works first. If it doesn't, skip it and say so.

Don't import ratings or reviews: there is no field for them yet.

**Tests:** CSV edge cases, both formats, shelf mapping, deduplication and a second import. Use small made-up fixtures, never anyone's real export.
