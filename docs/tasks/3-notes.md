# Task 3: Notes tab

**Yours:** `Views/NotesView.swift`, plus new files such as `NoteDetailView.swift`. **Mockups:** `Notes.dc.html`, `Note.dc.html`.

- List every `SessionNote`, newest first, grouped by This Week and then by month. Each row has the title, book, page range when known, and day.
- Search with `.searchable` across title, points, transcript, book title and author, ignoring case and accents.
- The detail screen shows the date, title, book, the reader's points, "Written from your voice note, not from the book", session time and pages, voice note playback and the full transcript.
- Playback: play / pause, progress, and a clear state when the audio file is missing. Stop when leaving the screen.
- Edit the title and points. Share as text with `ShareLink`. Delete with confirmation, which also removes the recording through `VoiceNoteStore.delete`.
- Handle missing pieces: no points, no audio, no session, no page numbers.
- Empty state: say that notes appear after a reading session. Use `ContentUnavailableView.search` for no matches.

Real notes come from task 2, which isn't in your worktree. Use `PreviewData` and data created in tests. If you need notes while running the app, add them temporarily and remove that before committing.

Don't build chat with notes, recall prompts, highlights or connections.

**Tests:** date grouping (including across a year change), search matching, and share text.
