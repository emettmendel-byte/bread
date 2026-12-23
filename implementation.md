# Implementation plans

One plan for each entry in `task_list.md`, under the same ID. Write the plan before the code, and change it when the plan changes while building, so it always says what is really being done.

- **Plan status:** `draft` (open questions left) · `approved` · `in progress` · `done`
- Steps are small enough that each one ends in something you can check.
- Name real files and functions. A plan that names files that don't exist is worse than no plan.

## Plans

<!-- Newest last. Copy a template from the bottom. -->

### F-002 · Scan to add
**Plan status:** done · checked on the iPhone by Emett on 2026-12-22

**Goal:** scanning a real book's barcode adds it to Currently Reading.

**Not in scope:** books with no ISBN barcode (mostly older books) are added by search; a whole shelf from one photo is F-012.

**Steps**
- [x] 1. Build it
- [x] 2. Checks by hand on the iPhone, below

**Checks by hand**
- [x] Camera permission prompt appears on first open
- [x] Scanning a real book barcode finds the book
- [x] Adding from the scanner shows the book in Currently Reading
- [x] Scanning a book already in the library shows "Already in your library"
- [x] Non-book barcodes are ignored

**Done when:** every check above passes on the iPhone.

### F-003 · Reading session
**Plan status:** done · checked on the iPhone by Emett on 2026-12-22

**Goal:** a timed session with page logging works on the phone.

**Steps**
- [x] 1. Build it
- [x] 2. Checks by hand on the iPhone, below

**Checks by hand**
- [x] Photographing a page number
- [x] The timer is right after the phone was locked
- [x] VoiceOver on these screens

**Done when:** every check above passes on the iPhone.

### F-004 · Reflect: voice journal and AI notes
**Plan status:** done · checked on the iPhone by Emett on 2026-12-22

**Goal:** a spoken reflection becomes an accurate dated note.

**Steps**
- [x] 1. Build it
- [x] 2. Checks by hand on the iPhone, below

**Checks by hand**
- [x] Transcribing a real voice note (it failed in the Simulator, which recorded silence)
- [x] The AI note from real speech says only what was said
- [x] Typing a reflection writes the title and thoughts with the AI
- [x] Redo Note, from the words and from a new recording
- [x] VoiceOver on these screens

**Done when:** every check above passes on the iPhone.

### F-005 · Notes tab
**Plan status:** done · checked on the iPhone by Emett on 2026-12-22

**Goal:** notes are easy to find, play and manage on the phone.

**Steps**
- [x] 1. Build it
- [x] 2. Checks by hand on the iPhone, below

**Checks by hand**
- [x] Playing a real voice note: sound, with the silent switch on, unplugging headphones, during a call
- [x] Swipe to delete, edit, share and pull-down search by hand
- [x] VoiceOver on these screens

**Done when:** every check above passes on the iPhone.

### F-006 · Import from Goodreads and StoryGraph
**Plan status:** done · checked on the iPhone by Emett on 2026-12-22

**Goal:** a real export imports correctly.

**Steps**
- [x] 1. Build it
- [x] 2. Checks by hand on the iPhone, below

**Checks by hand**
- [x] Importing a real Goodreads or StoryGraph file
- [x] VoiceOver on these screens

**Done when:** every check above passes on the iPhone.

### F-007 · Library: last-read book, Want to Read, pages
**Plan status:** done · checked on the iPhone by Emett on 2026-12-22

**Goal:** the Library changes work on the phone.

**Steps**
- [x] 1. Build it
- [x] 2. Checks by hand on the iPhone, below

**Checks by hand**
- [x] Want to Read, hand-set pages and remove-with-confirmation by hand
- [x] The keyboard Done button on the session's page field and the Library's page sheet
- [x] VoiceOver on these screens

**Done when:** every check above passes on the iPhone.

### F-008 · Reflect on a skipped session later
**Plan status:** done · checked on the iPhone by Emett on 2026-12-22

**Goal:** a skipped session can be reflected on later.

**Steps**
- [x] 1. Build it
- [x] 2. Checks by hand on the iPhone, below

**Checks by hand**
- [x] Skip a reflection, then add it from Not Reflected Yet (Simulator UI test, 2026-12-22)
- [x] The same on the iPhone
- [x] VoiceOver on these screens

**Done when:** every check above passes on the iPhone.

### E-001 · AI note copies the transcript on the iPhone
**Plan status:** done · checked on the iPhone by Emett on 2026-12-22

**Cause:** the iPhone's on-device model (iOS 26.6) is older than the Mac's and returned the transcript as the title and as points. Nothing checked the model's output for copying.

**Fix:** in `bRead/Services/NoteSummarizer.swift`, `NoteWriter.write` checks the draft with `isCopied` (title over `maxTitleWords` = 10, a point covering at least 80% of the transcript's words, or repeated points). If it's copied, it asks again with `strictInstructions` and uses that answer only if it isn't copied too. Points then go through `tidied` (spoken filler removed), the grounding filter and `isSameThought` to drop repeats. A title that is too long or not grounded falls back to the default.

**Files**
- Change: `bRead/Services/NoteSummarizer.swift`, `bReadTests/ReflectTests.swift`

**Steps**
- [x] 1. Tests for a copied draft, a good draft, and filler
- [x] 2. Fix it
- [x] 3. The new tests and the full suite pass
- [x] 4. A voice note on the iPhone no longer copies the transcript

**Could break:** a short reflection whose one point is most of what was said may be asked for twice; it's still kept if the second answer is no better.

**Done when:** step 4 passes on the iPhone.

### F-013 · Reading stats and focus
**Plan status:** draft · **Size:** M (a session) for parts A–C; part D waits on F-010

**Goal:** the You tab shows how much and when the reader reads, and their streak, worked out from saved sessions, with charts that read well in light, dark, large text and VoiceOver.

**Not in scope:**
- Blocked-app attempts (part D) until F-010 app locking is built; it needs the paid account and Family Controls approval.
- Goals, reminders, sharing a stats card, the year-in-reading wrap (README "Later").
- Stats from imported books beyond their finish dates: imports bring no sessions.

**Approach:**
- All numbers come from one pure, testable type, `ReadingStats` in `bRead/Services/ReadingStats.swift`, built from `[ReadingSession]` and `[Book]` with injected `now` and `calendar`, the same pattern as `NoteFormatting.group` and `LibraryShelf.lastReadLine`. Views only display it.
- Time uses `ReadingSession.duration(at:)`, so pauses are already left out. Only ended sessions count (`endedAt != nil`); a session in progress shows up once it ends.
- Pages for a session are `endPage - startPage` when both are set and the result is positive; otherwise the session adds time but no pages.
- A session belongs to the day it started, in the reader's calendar. A streak day is a day with at least one minute of reading. The current streak still counts if today has no reading yet but yesterday did.
- Books finished per month come from `Book.finishedAt`, which includes imported books (F-006 keeps their read dates).
- UI: a **Reading** section at the top of the You tab, above Import, with plain rows (this week's time, current streak) and a NavigationLink to a `StatsView` list screen. The stats screen has a Week / Month / Year picker, a bar chart of minutes per day (per month for Year), a chart of when in the day you read, books finished per month, and totals. No made-up numbers: with no sessions, `ContentUnavailableView` explains that stats appear after the first session.
- Swift Charts `BarMark`s with the accent color, `.accessibilityLabel`/`.accessibilityValue` on each mark, and `chartXSelection` to read a bar's value.

**Assumptions:**
- Stats live in the You tab, not a fourth tab: `RootView` stays as it is.
- A minute of reading is the threshold for a streak day, matching F-008's one-minute rule for sessions worth reflecting on.
- A session that crosses midnight counts entirely on its start day.
- Week starts follow the reader's locale (`Calendar.current`).
- Time of day is grouped into four parts (morning 5–12, afternoon 12–17, evening 17–22, night 22–5) rather than 24 hourly bars, so it reads at large text sizes.

**Files**
- New: `bRead/Services/ReadingStats.swift`: totals, per-day and per-month buckets, time-of-day buckets, streaks
- New: `bRead/Views/Stats/StatsView.swift`: the stats screen and its range picker
- New: `bRead/Views/Stats/StatsCharts.swift`: the reading-time, time-of-day and finished-books charts
- New: `bReadTests/ReadingStatsTests.swift`
- Change: `bRead/Views/YouView.swift`: the Reading section and link
- Change: `bRead/Views/PreviewData.swift`: sessions spread over several weeks so previews and screenshots have shape
- Don't touch: `bRead/Models/` (no new stored fields are needed)

**Steps**
- Part A · numbers
  - [ ] 1. `ReadingStats` with totals and minutes per day and per month; tests pass
  - [ ] 2. Streaks (current and longest) and time-of-day buckets; tests pass
  - [ ] 3. Books finished per month from `finishedAt`; tests pass
- Part B · screens
  - [ ] 4. `PreviewData` gains several weeks of sessions
  - [ ] 5. `StatsView` with the range picker, totals and the empty state; preview renders
  - [ ] 6. The three charts with accessibility labels and bar selection; preview renders
  - [ ] 7. The Reading section and link in `YouView`; full test suite passes
- Part C · checks
  - [ ] 8. Simulator screenshots in light, dark and the largest text size, with sample sessions and with none
- Part D · blocked-app attempts (after F-010)
  - [ ] 9. Record shield events from the F-010 `ShieldActionDelegate` extension into App Group storage, and show a count per day in `StatsView`

**Tests:** in `bReadTests/ReadingStatsTests.swift`, with a fixed `now` and a fixed-time-zone Gregorian calendar:
- Paused time is left out, and sessions in progress are ignored
- Pages: both set, one missing, end before start
- Per-day buckets including days with no reading, a session across midnight, and a week start from the locale
- Streaks: none, today only, through yesterday, broken by a gap, sessions under a minute, a time-zone change between days
- Time-of-day boundaries (4:59, 5:00, 21:59, 22:00)
- Finished per month, including imported books with no sessions and books with no `finishedAt`

**Checks by hand:**
- [ ] The numbers match a week of real reading on the iPhone
- [ ] VoiceOver reads each chart's bars and the streak
- [ ] Charts stay readable at the largest accessibility text size

**Risks and open questions:**
- Open: should stats live in the You tab (the default above) or a tab of their own?
- Part D may not count every attempt: from what I found, `ShieldActionDelegate` runs only when the reader taps a button on the shield, not every time the shield appears, and developers report shield tokens that don't match the stored ones. Counting from `ShieldConfigurationDataSource` may count refreshes, not attempts. Both need testing on a device under F-010.
- Many years of sessions: `ReadingStats` works on everything fetched; if it gets slow, fetch only the chosen range with a `#Predicate` on `startedAt`.

**Done when:** steps 1–8 are done, the suite passes, and the checks by hand pass on the iPhone. Step 9 moves to done with F-010.

---

## Templates

### F-000 · Feature name
**Plan status:** draft · **Size:** S (under an hour) / M (a session) / L (several sessions or tabs)

**Goal:** what is true when this is done.

**Not in scope:** what not to build now.

**Approach:** how it works and why it's built this way. Mention anything reused.

**Assumptions:** defaults picked without asking.

**Files**
- Change: `path`: why
- New: `path`: what it holds
- Don't touch: `path`

**Steps**
- [ ] 1.
- [ ] 2.

**Tests:** what is checked automatically, and where the tests live.

**Checks by hand:** what needs a person, a real device or a live service.

**Risks and open questions:**

**Done when:**

### E-000 · What goes wrong
**Plan status:** draft · **Size:** S / M / L

**Cause:** confirmed or suspected. Point at `file:line` and give the evidence. If suspected, say what would confirm it.

**Reproduce:** the failing test to write, or the steps when it can't be automated.

**Fix:** what changes and why that fixes the cause, not just the symptom.

**Files**
- Change: `path`

**Steps**
- [ ] 1. Write a test that fails because of this error
- [ ] 2. Fix it
- [ ] 3. The new test and the full suite pass
- [ ] 4. The original steps no longer reproduce it

**Could break:** other code that depends on what changes.

**Done when:**
