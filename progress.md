# Progress

What was done, newest first, with how it was checked. `/update-docs` writes these entries from the commits and the session. Record only checks that actually ran, with their result; anything unchecked goes under "Not checked yet".

**Up to date with:** `14f8f8e` on `mvp-foundation`

## Log

### 2026-12-22 · E-001, F-002 to F-008 · Checked on the iPhone
- **Branch / commits:** `mvp-foundation` · `14f8f8e` (no new code)
- **Done:** every check by hand in `implementation.md` for E-001 and F-002 to F-008 was run on the iPhone.
- **Checked:** Emett reported all of them passed on the iPhone (iOS 26.6.2):
  - real voice notes are transcribed, and the AI note no longer copies the transcript (E-001)
  - typed notes and Redo Note
  - Not Reflected Yet
  - the keyboard Done buttons
  - photographing a page number, and the timer after locking the phone
  - playback (silent switch, headphones, during a call), swipe, edit, share and search in Notes
  - barcode scanning
  - a real Goodreads or StoryGraph import
  - Want to Read, hand-set pages, removing a book
  - VoiceOver on these screens
- **Left to do:** merge `mvp-foundation` into `main`. The iPhone install expires 2026-12-29 at about 8 PM.

### 2026-12-22 · E-001 · AI note copied the transcript
- **Branch / commits:** `mvp-foundation` · `e8085cc`
- **Done:** on iOS 26.6 the older on-device model returned the transcript as the title and twice as a point. The app now spots a copied note (title over 10 words, a point covering 80% of the transcript, repeated points), asks again with stricter instructions, drops repeated points, and removes spoken filler such as "um" and ", uh,".
- **Checked:**
  - New unit tests for asking again, cleaning up when asking again doesn't help, not asking again for a good note, and five filler cases; all pass.
  - The reader's transcript run through `NoteSummarizer.swift` with the Mac's on-device model gave the title "Brain decomposition and entropy" and 4 points.
  - Installed on the iPhone over Wi-Fi.
- **Not checked yet:** a voice note on the iPhone. Its model is older than the Mac's and can't be tested from the Mac.

### 2026-12-22 · F-004, F-007, F-008 · Changes after first iPhone testing
- **Branch / commits:** `mvp-foundation` · `14f8f8e`
- **Done:**
  - F-004: typing a reflection opens a writing screen; **Write Note** makes the title and thoughts with the AI, the same as a voice note. Writing them by hand is still an option.
  - F-004: **Redo Note** in a note's ••• menu writes the note again from its transcript or typed text, or from a new recording. It keeps the note's date, and its recording unless the reader records again. Cancel leaves the note as it was.
  - F-008: **Not Reflected Yet** in the Notes tab lists sessions from the last 14 days, at least a minute long, that have no note, each with Reflect.
  - F-007: the Library's page sheet has a keyboard Done button, like the session screen (which already had one).
- **Checked:**
  - Unit tests: 168 pass, including new ones for typed notes, redo keeping the date and recording, cancelling a redo, and which sessions can be reflected on later.
  - Release build for the Simulator and Debug build for the iPhone both succeed.
  - A UI test tap-through in the Simulator: add a book, time a 62 s session, log page 42, Skip; Reflect from Not Reflected Yet; type, Write Note (the AI wrote "Friendship and Music" with 3 thoughts); save; Redo Note → Rewrite Note from This; the date was kept. Screenshots were reviewed and two problems fixed and rerun: the whole Not Reflected Yet row was tinted orange, and typed notes said "from what you said".
  - Installed on the iPhone over Wi-Fi. It wasn't launched because the phone was locked.
- **Not checked yet:** the checks by hand for F-004, F-007 and F-008 in `implementation.md`.
- **Left to do:** the iPhone install expires Tuesday 2026-12-29 at about 8 PM (free signing, 7 days).

### 2026-12-17 · F-003, F-004, F-005, F-006, F-007 · Steps 3 and 4, import and Library
- **Branch / commits:** built in parallel on `reading-session`, `reflect`, `notes-tab`, `import-history`, `library-polish`; merged on `mvp-foundation` · `86649f8`
- **Done:**
  - **F-003 Reading session:** timer with pause and resume, optional goal, page logging by typing or by photographing the page number. Closing the screen keeps it running. Starting another book pauses the first.
  - **F-004 Reflect:** records a voice note (30 s guide, 2 min limit), transcribes it on the device, and drafts a title and points with Apple's on-device model. The reader checks it before saving, and can type instead.
  - **F-005 Notes tab:** grouped by week and month, with search, playback, editing, sharing and deleting.
  - **F-006 Import:** Goodreads and StoryGraph CSV files, from the You tab.
  - **F-007 Library:** leads with the book being read, adds Want to Read and hand-set pages, and confirms before removing a book.
- **Checked:**
  - All unit tests pass, and Debug and Release both build.
  - An automated tap-through in the Simulator ran the whole loop: add two books, time both, log a page, reflect, find the note by searching, record and play a voice note. Also viewed in dark mode and at the largest text size.
- **Not checked yet:** the checks by hand for F-003 to F-007 in `implementation.md`.
- **Left to do:** no Lock Screen timer yet: it needs a widget extension target (F-009).
- **Problems and fixes (after merging):**
  - The Release build failed because previews used debug-only sample data.
  - The Library blocked starting a second book, while the timer was built to pause the first.
  - Skip said nothing would be saved, although the reading time already was.
  - Typed notes were labelled as coming from a voice note.
  - Button wording and section names now match across screens.

### 2026-12-15 · Shared base for steps 3 and 4
- **Branch / commits:** `mvp-foundation` · `6d35fb3`
- **Done:**
  - Lets five tasks run in parallel; the briefs are in `docs/tasks/`.
  - Models: `ReadingSession`, `SessionNote`, and `Book` gained `currentPage`, `sessions` and a Want to Read status.
  - Library / Notes / You tab bar, with placeholder screens for the unbuilt parts.
  - `VoiceNoteStore`, the app accent color, microphone and speech permission strings, and preview data.
  - Mockups are in `docs/mockups/`.
- **Checked:**
  - All unit tests pass, including new ones for pauses, page logging and cascade deletes.
  - In the Simulator, a library saved by the previous version opens in this one with its book intact.

### 2026-12-11 · F-002 · Scan to add
- **Branch / commits:** `scan-to-add` · `dfcc456` (also in `mvp-foundation`)
- **Done:**
  - The barcode button in the Library toolbar (or "Scan a barcode" in the empty state) opens a live camera scanner.
  - It recognizes EAN-13 barcodes and keeps only ISBNs: 978/979 prefix with a valid check digit. Sheet-music codes (979-0) and product barcodes are ignored.
  - It looks the ISBN up on Open Library (`search.json?isbn=`) and shows the book in a card at the bottom. From there you can **Add to Currently Reading**, then **Scan another** or **Done**.
  - The exact scanned ISBN is saved on the book, which is useful later for page tracking and borrow/buy links.
  - Handled cases: book already in library; ISBN not on Open Library; network failure (with Try again); camera permission denied (with Open Settings); no camera, such as the Simulator (with an explanation).
  - Success and warning haptics fire when a book is found or not found.
  - Files: `bRead/Services/ISBN.swift` (ISBN-13 extraction and EAN-13 checksum), `bRead/Views/BarcodeScannerView.swift` (SwiftUI wrapper around VisionKit `DataScannerViewController`), `bRead/Views/ScanBookView.swift` (the scanning flow and its states). `OpenLibrary.lookup(isbn:)` was added; `Book(result:isbn:)` keeps the scanned ISBN. `NSCameraUsageDescription` was added to the generated Info.plist.
- **Checked:**
  - 16 unit tests pass, including ISBN accept/reject cases and the ISBN lookup URL.
  - A live Open Library ISBN lookup returned the expected book.
  - Installed and launched on the iPhone.
- **Not checked yet:** a real-camera scan; see F-002 in `implementation.md`.
- **Known limits:** books with no ISBN barcode (mostly older books) must be added by search. Adding a whole shelf from one photo of the spines is not built (F-012).

### 2026-12-11 · F-001 · Library screen
- **Branch / commits:** `main` · `fbb5ebe`
- **Done:**
  - The Library has Currently Reading and Finished sections, and an empty state when there are no books.
  - The **+** button opens a search sheet that queries Open Library by title, author or ISBN as you type, waiting 0.4 s after the last keystroke.
  - **⊕** adds a result to Currently Reading. It turns into a checkmark if the book is already in the library, so the same book can't be added twice.
  - Swipe right to mark a book Finished or move it back to Currently Reading. Swipe left to remove it.
  - Books persist across launches via SwiftData.
  - Files: `bRead/Models/Book.swift` (the SwiftData model, unique on Open Library work key; status is stored as a raw string so `#Predicate` can filter on it), `bRead/Services/OpenLibrary.swift` (the search client; no API key; User-Agent `bRead/0.1 (iOS)`, with no personal details), `bRead/Views/LibraryView.swift`, `BookSearchView.swift`, `BookCover.swift`.
- **Checked:**
  - 5 unit tests: decoding, URL building, status changes.
  - A live Open Library request matched the decoded shape.
  - Launched in the Simulator.
  - On the iPhone, search, add, finish and persistence across relaunch all work (confirmed by Emett).

### 2026-12-11 · Dev environment and project setup
- **Branch / commits:** `main` · `fbb5ebe`
- **Done:**
  - **Mac:** M4 Pro (Apple silicon). **Xcode 27.2** from the App Store, with the iOS 27.2 Simulator runtime.
  - **Signing:** free Apple ID "Personal Team" (`DEVELOPMENT_TEAM = CPJZ6A223J`). No $99 account.
  - **Test device:** iPhone 16 Pro ("MettPhone"), iOS 26.6.2, Developer Mode on, developer certificate trusted in Settings.
  - **Project:** `bRead.xcodeproj`, written by hand rather than from Xcode's New Project dialog. Uses file-system synchronized groups, so new files under `bRead/` or `bReadTests/` are picked up automatically. iOS 26.0 deployment target, iPhone only, Swift 6 with `MainActor` default isolation. Bundle ID `com.emettmendel.bread`. Unit tests use Swift Testing.
- **Problems and fixes:**
  - `sudo xcode-select` can't be run through Claude Code's `!` prefix because it needs a password. Run it in Terminal.app instead.
  - "Your team has no devices from which to generate a provisioning profile": a free team only creates a signing profile for a connected iPhone. Fixed by building for the phone with `-allowProvisioningUpdates`, which registered the device.
  - "Untrusted Developer" on first launch: trust the certificate in Settings → General → VPN & Device Management.
- **Limits of the free account:**
  - Device installs stop opening after 7 days. Rebuild from Xcode to reinstall.
  - No Screen Time / Family Controls, push notifications or TestFlight until the paid account (F-010, F-011).

## Decisions

| Date | Decision | Why | ID |
|---|---|---|---|
| 2026-12-11 | iOS 26.0 minimum | Apple Foundation Models (on-device AI notes) requires iOS 26 | F-004 |
| 2026-12-11 | Hand-written Xcode project with synchronized folders | Can be created and built from the command line; no project-file edits when adding files | |
| 2026-12-11 | Books keyed by Open Library work key, not ISBN | One work has many editions and ISBNs; this prevents duplicates of the same book | F-001 |
| 2026-12-11 | Each build step on its own branch | Keeps `main` working; merge once a step is tested on the iPhone | |
| 2026-12-15 | Steps 3 and 4, import and Library polish are built in parallel, one git worktree each | Shared models and screen signatures are fixed first, so the branches rarely touch the same files | |
| 2026-12-15 | Sessions store start dates and accumulated time, not a running counter | Time stays right when the app is in the background or killed | F-003 |
| 2026-12-15 | Deleting a book deletes its sessions and notes | A note without its book has no context; the Library must confirm first | F-007 |
| 2026-12-17 | The serif large title is set on UIKit's navigation bar in `AppDelegate` | A custom SwiftUI title breaks the search field, and setting it in `App.init` loses the accent color | |
| 2026-12-22 | A copied AI note is asked for again once with stricter instructions, then cleaned up | The iPhone's older model copies the transcript; a 20-word cap on points was tried and dropped because it cut content | E-001 |
| 2026-12-22 | A redone note keeps its original date | The note belongs to the session it reflects on | F-004 |
| 2026-12-22 | Not Reflected Yet shows only the last 14 days and sessions of at least a minute | Older or accidental sessions would otherwise pile up with no way to dismiss them | F-008 |
| 2026-12-22 | Work is tracked in `task_list.md`, `implementation.md` and `progress.md`; the old build log was split into them | Features and errors get IDs, a plan before code, and a log of what was checked | |

---

## Template

### YYYY-MM-DD · F-000 · Feature name
- **Branch / commits:** `branch` · `abc1234`
- **Done:**
- **Checked:** commands run and their results, and what was looked at by hand
- **Not checked yet:**
- **Left to do:**
- **Problems and fixes:**
