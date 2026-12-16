# Task 5: Library

**Yours:** `Views/LibraryView.swift`, `BookSearchView.swift`, `ScanBookView.swift`, `BarcodeScannerView.swift`, `BookCover.swift`, plus new files. **Mockup:** `Main.dc.html`.

Bring the Library to the mockup and connect it to reading sessions.

- Lead with the book read most recently: cover, author, page, progress, last session, and a **Continue Reading** button that presents `ReadingSessionView(book:)` with `.fullScreenCover`. Say "Start Reading" when there are no sessions, and show it clearly when a session is already running.
- List other current books with real progress. Leave progress out when it is unknown.
- Add a **Want to Read** section, with a swipe to start reading. When adding a book by search, let the reader choose Currently Reading or Want to Read.
- Let the reader set the current page and page count by hand.
- Remove now also deletes the book's sessions and notes (cascade). Confirm first and say so. Delete the recordings through `VoiceNoteStore.delete` too.
- Fix the known standards violations:
  - `LibraryView`: sheets lack detents and a drag indicator; no haptics on Finished, Reading again and Remove; default `withAnimation` in place of `.bread`.
  - `BookSearchView`: no haptic on add; hardcoded `.green`.
  - `ScanBookView`: hardcoded `Color.black` and `.green`; `.snappy` in place of `.bread`.
- Keep everything that works now: search, scanning and its error states, swipe actions, duplicate detection.

Don't build shelf photos, library availability, borrow/buy links or stats.

**Tests:** choosing the lead book, and deleting a book's recordings with it.
