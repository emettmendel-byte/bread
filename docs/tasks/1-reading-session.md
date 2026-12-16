# Task 1: Reading session

**Yours:** `Views/ReadingSessionView.swift`, plus new files. **Mockup:** `Session.dc.html`.

Build the timer screen that opens from Continue Reading.

- On open, resume the book's active `ReadingSession` if there is one. Otherwise start one at `book.currentPage` and save it at once, so it survives the app being killed.
- Derive elapsed time from `duration(at:)` with `TimelineView`. Don't count ticks: time must stay right after the app has been in the background.
- Show the book, the starting page, the timer, Pause / Resume and End Session. The mockup's goal is an optional setting (`@AppStorage`, off by default).
- Log the current page by typing it, or by photographing the page number with VisionKit text recognition. Always let the reader confirm or correct the number. Ending with no page logged must be allowed. Warn on a page below the start or above `pageCount`, but don't block it.
- The collapse button closes the screen and leaves the session running.
- End Session saves, then presents `ReflectView(session:)` as a sheet. When that closes, close the whole screen.
- Offer a way to discard a session started by mistake, with confirmation.

Don't build app blocking (needs the paid account), stats or streaks. Don't build the Lock Screen timer either: it needs a new app target, so it comes after the merge. Leave out the mockup's Lock Screen line.

**Tests:** resuming an active session, page validation, and picking a page number out of recognized text.
