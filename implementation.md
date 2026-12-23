# bRead implementation log

This file tracks progress through the build order in `README.md`: what is done, how it was checked, what's left, and why things were built the way they were. Update it at the end of each step.

## Status

| # | Step | Status | Branch / commit |
|---|---|---|---|
| 0 | Dev environment and project setup | ✅ Done | `main` · `fbb5ebe` |
| 1 | Library screen: search Open Library, add to Currently Reading, save with SwiftData | ✅ Done, tested on iPhone | `main` · `fbb5ebe` |
| 2 | Scan to add: VisionKit barcode scanner | 🟡 Built, needs a real scan on iPhone | `scan-to-add` |
| 3 | Reading timer: start/stop sessions, log time and pages | 🟡 Built, needs iPhone testing | `mvp-foundation` |
| 4 | Voice journal + AI notes | 🟡 Built, needs iPhone testing | `mvp-foundation` |
| 5 | App locking: Screen Time API (needs paid account) | ⬜ Not started | |
| 6 | TestFlight (needs paid account) | ⬜ Not started | |

Legend: ✅ done · 🟡 in progress or awaiting testing · ⬜ not started

---

## Step 0: Dev environment and project setup

**Done 2026-12-11.**

- **Mac:** M4 Pro (Apple silicon). **Xcode 27.2** from the App Store, with the iOS 27.2 Simulator runtime.
- **Signing:** free Apple ID "Personal Team" (`DEVELOPMENT_TEAM = CPJZ6A223J`). No $99 account.
- **Test device:** iPhone 16 Pro ("MettPhone"), iOS 26.6.2, Developer Mode on, developer certificate trusted in Settings.
- **Project:** `bRead.xcodeproj`, written by hand rather than from Xcode's New Project dialog.
  - Uses file-system synchronized groups, so new files under `bRead/` or `bReadTests/` are picked up automatically.
  - iOS 26.0 deployment target, iPhone only, Swift 6 with `MainActor` default isolation.
  - Bundle ID `com.emettmendel.bread`. Unit tests use Swift Testing.

**Problems hit and fixes**
- `sudo xcode-select` can't be run through Claude Code's `!` prefix because it needs a password. Run it in Terminal.app instead.
- "Your team has no devices from which to generate a provisioning profile": a free team only creates a signing profile for a connected iPhone. Fixed by building for the phone with `-allowProvisioningUpdates`, which registered the device.
- "Untrusted Developer" on first launch: trust the certificate in Settings → General → VPN & Device Management.

**Limits of the free account**
- Device installs stop opening after 7 days. Rebuild from Xcode to reinstall.
- No Screen Time / Family Controls, push notifications or TestFlight until the paid account (step 5).

---

## Step 1: Library screen

**Done 2026-12-11. Commit `fbb5ebe` on `main`.**

**What it does**
- The Library has Currently Reading and Finished sections, and an empty state when there are no books.
- The **+** button opens a search sheet that queries Open Library by title, author or ISBN as you type, waiting 0.4 s after the last keystroke.
- **⊕** adds a result to Currently Reading. It turns into a checkmark if the book is already in the library, so the same book can't be added twice.
- Swipe right to mark a book Finished or move it back to Currently Reading. Swipe left to remove it.
- Books persist across launches via SwiftData.

**Files**
- `bRead/Models/Book.swift`: the SwiftData model, unique on Open Library work key. Status is stored as a raw string so `#Predicate` can filter on it.
- `bRead/Services/OpenLibrary.swift`: the search client. No API key; User-Agent `bRead/0.1 (iOS)`, with no personal details.
- `bRead/Views/LibraryView.swift`, `BookSearchView.swift`, `BookCover.swift`

**How it was checked**
- 5 unit tests: decoding, URL building, status changes.
- A live Open Library request matched the decoded shape.
- Launched in the Simulator.
- On the iPhone, search, add, finish and persistence across relaunch all work (confirmed by Emett).

---

## Step 2: Scan to add

**Built 2026-12-11 on branch `scan-to-add`. Needs a real-camera test.**

**What it does**
- The barcode button in the Library toolbar (or "Scan a barcode" in the empty state) opens a live camera scanner.
- It recognizes EAN-13 barcodes and keeps only ISBNs: 978/979 prefix with a valid check digit. Sheet-music codes (979-0) and product barcodes are ignored.
- It looks the ISBN up on Open Library (`search.json?isbn=`) and shows the book in a card at the bottom. From there you can **Add to Currently Reading**, then **Scan another** or **Done**.
- The exact scanned ISBN is saved on the book, which is useful later for page tracking and borrow/buy links.
- **Handled cases:**
  - book already in library
  - ISBN not on Open Library
  - network failure (with Try again)
  - camera permission denied (with Open Settings)
  - no camera, such as the Simulator (with an explanation)
- Success and warning haptics fire when a book is found or not found.

**Files**
- `bRead/Services/ISBN.swift`: ISBN-13 extraction and EAN-13 checksum
- `bRead/Views/BarcodeScannerView.swift`: SwiftUI wrapper around VisionKit `DataScannerViewController`
- `bRead/Views/ScanBookView.swift`: the scanning flow and its states
- `OpenLibrary.lookup(isbn:)` was added; `Book(result:isbn:)` keeps the scanned ISBN.
- `NSCameraUsageDescription` was added to the generated Info.plist.

**How it was checked**
- 16 unit tests pass, including ISBN accept/reject cases and the ISBN lookup URL.
- A live Open Library ISBN lookup returned the expected book.
- Installed and launched on the iPhone.

**Still to verify on the iPhone**
- [ ] Camera permission prompt appears on first open
- [ ] Scanning a real book barcode finds the book
- [ ] Adding from the scanner shows the book in Currently Reading
- [ ] Scanning a book already in the library shows "Already in your library"
- [ ] Non-book barcodes are ignored

**Known gaps**
- Books with no ISBN barcode (mostly older books) must be added by search.
- "Add a whole shelf from one photo of the spines" (README) is not built. It's a later addition, not part of the MVP step.

---

## Shared base for steps 3 and 4

**Built 2026-12-15 on branch `mvp-foundation`.** Lets five tasks run in parallel; the briefs are in `docs/tasks/`.

- Models: `ReadingSession`, `SessionNote`, and `Book` gained `currentPage`, `sessions` and a Want to Read status.
- Library / Notes / You tab bar, with placeholder screens for the unbuilt parts.
- `VoiceNoteStore`, the app accent color, microphone and speech permission strings, and preview data.
- Mockups are in `docs/mockups/`.

**How it was checked**
- All unit tests pass, including new ones for pauses, page logging and cascade deletes.
- In the Simulator, a library saved by the previous version opens in this one with its book intact.

---

## Steps 3 and 4, import and Library

**Built and merged 2026-12-17 on branch `mvp-foundation`. Needs testing on the iPhone.**

**What it does**
- **Reading session:** timer with pause and resume, optional goal, page logging by typing or by photographing the page number. Closing the screen keeps it running. Starting another book pauses the first.
- **Reflect:** records a voice note (30 s guide, 2 min limit), transcribes it on the device, and drafts a title and points with Apple's on-device model. The reader checks it before saving, and can type instead.
- **Notes tab:** grouped by week and month, with search, playback, editing, sharing and deleting.
- **Import:** Goodreads and StoryGraph CSV files, from the You tab.
- **Library:** leads with the book being read, adds Want to Read and hand-set pages, and confirms before removing a book.

**Fixed after merging**
- The Release build failed because previews used debug-only sample data.
- The Library blocked starting a second book, while the timer was built to pause the first.
- Skip said nothing would be saved, although the reading time already was.
- Typed notes were labelled as coming from a voice note.
- Button wording and section names now match across screens.

**Added after first iPhone testing (2026-12-22)**
- The AI note is checked for copying: on iOS 26.6 the older on-device model returned the transcript as the title and twice as a point. The app now asks again with stricter instructions, drops repeated points, rejects titles over 10 words, and removes spoken filler.
- Typing a reflection now writes the title and thoughts with the AI too, the same as a voice note. Writing them by hand is still an option.
- **Not Reflected Yet** in the Notes tab lists sessions from the last 14 days that have no note, so a skipped reflection can be added later.
- **Redo Note** in a note's menu writes the note again from its transcript or typed text, or from a new recording. It keeps the note's date and its recording unless the reader records again.
- The Library's page sheet has a keyboard Done button, like the session screen.

**How it was checked**
- All unit tests pass, and Debug and Release both build.
- An automated tap-through in the Simulator ran the whole loop: add two books, time both, log a page, reflect, find the note by searching, record and play a voice note. Also viewed in dark mode and at the largest text size.

**Still to verify on the iPhone**
- [ ] Transcribing a real voice note (it failed in the Simulator, which recorded silence)
- [ ] The AI note from real speech says only what was said
- [ ] Photographing a page number
- [ ] The timer is right after the phone was locked
- [ ] Importing a real Goodreads or StoryGraph file
- [ ] VoiceOver

**Known gaps**
- No Lock Screen timer yet: it needs a widget extension target.

---

## Decisions

| Date | Decision | Why |
|---|---|---|
| 2026-12-11 | iOS 26.0 minimum | Apple Foundation Models (step 4, on-device AI notes) requires iOS 26 |
| 2026-12-11 | Hand-written Xcode project with synchronized folders | Can be created and built from the command line; no project-file edits when adding files |
| 2026-12-11 | Books keyed by Open Library work key, not ISBN | One work has many editions and ISBNs; this prevents duplicates of the same book |
| 2026-12-11 | Each build step on its own branch | Keeps `main` working; merge once a step is tested on the iPhone |
| 2026-12-15 | Steps 3 and 4, import and Library polish are built in parallel, one git worktree each | Shared models and screen signatures are fixed first, so the branches rarely touch the same files |
| 2026-12-15 | Sessions store start dates and accumulated time, not a running counter | Time stays right when the app is in the background or killed |
| 2026-12-15 | Deleting a book deletes its sessions and notes | A note without its book has no context; the Library must confirm first |
| 2026-12-22 | Not Reflected Yet shows only the last 14 days and sessions of at least a minute | Older or accidental sessions would otherwise pile up with no way to dismiss them |
| 2026-12-17 | The serif large title is set on UIKit's navigation bar in `AppDelegate` | A custom SwiftUI title breaks the search field, and setting it in `App.init` loses the accent color |
