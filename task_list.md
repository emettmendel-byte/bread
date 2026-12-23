# Task list

Features to build and errors to fix. Add an entry with `/create-feature` or `/fix-error`, or by hand by copying a template from the bottom of this file.

- The plan for each entry is in `implementation.md` under the same ID. What was done is in `progress.md`.
- **IDs:** `F-001`, `F-002`… for features, `E-001`, `E-002`… for errors. Never reuse an ID, even for a dropped entry.
- **Status:** `open` (no plan yet) · `planned` · `in progress` · `blocked` · `needs check` (built, waiting for a check by hand or on a device) · `done` · `dropped`
- **Priority:** `high` · `medium` · `low`. For errors, `high` means a crash, lost data or a broken core flow.

## Open

<!-- Newest last. -->

### F-009 · Lock Screen reading timer
- **Type:** feature
- **Status:** open
- **Priority:** medium
- **Added:** 2026-12-22
- **What:** Show the running session timer on the Lock Screen.
- **Why:** README MVP "Lock-screen reading timer" (timer first, locking last). Needs a widget extension target.
- **Plan:** not written yet: run `/create-feature F-009` to plan it

### F-010 · App locking with Screen Time
- **Type:** feature
- **Status:** blocked
- **Priority:** medium
- **Added:** 2026-12-22
- **What:** Block chosen apps until the session timer ends.
- **Why:** README build step 5. Blocked: needs the paid developer account and Apple's approval for Family Controls.
- **Plan:** not written yet: run `/create-feature F-010` to plan it

### F-011 · TestFlight
- **Type:** feature
- **Status:** blocked
- **Priority:** low
- **Added:** 2026-12-22
- **What:** Ship builds to testers through TestFlight.
- **Why:** README build step 6. Blocked: needs the paid developer account.
- **Plan:** not written yet: run `/create-feature F-011` to plan it

### F-012 · Add a whole shelf from one photo of the spines
- **Type:** feature
- **Status:** open
- **Priority:** low
- **Added:** 2026-12-22
- **What:** Photograph a shelf and add every book whose spine is recognised.
- **Why:** Part of the README's Scan to add row, as a later addition.
- **Plan:** not written yet: run `/create-feature F-012` to plan it

### F-013 · Reading stats and focus
- **Type:** feature
- **Status:** planned
- **Priority:** medium
- **Added:** 2026-12-22
- **What:** See how much and when you read: time and pages per day, time of day, books finished, and your current and longest streak. Attempts to open blocked apps come once app locking exists.
- **Why:** README feature "Reading stats and focus" (tagged Next), built from session data with Swift Charts.
- **Plan:** `implementation.md` → F-013

## Done

<!-- Finished and dropped entries, newest first. -->

### E-001 · AI note copies the transcript on the iPhone
- **Type:** error
- **Status:** done
- **Priority:** high
- **Added:** 2026-12-22
- **What happens:** the note's title was the whole transcript, and the thoughts held the transcript twice.
- **Expected:** a short title and a few thoughts in the reader's own words.
- **Steps to reproduce:**
  1. On the iPhone, end a session and record a voice note.
  2. Look at the drafted title and thoughts.
- **Where:** iPhone 16 Pro, iOS 26.6.2, before `e8085cc`
- **Evidence:** screenshot sent by Emett on 2026-12-22
- **Plan:** `implementation.md` → E-001

### F-008 · Reflect on a skipped session later
- **Type:** feature
- **Status:** done
- **Priority:** medium
- **Added:** 2026-12-22
- **What:** Not Reflected Yet in the Notes tab lists sessions from the last 14 days with no note, with Reflect.
- **Why:** A skipped reflection couldn't be added later (a known gap from 2026-12-17).
- **Plan:** `implementation.md` → F-008

### F-007 · Library: last-read book, Want to Read, pages
- **Type:** feature
- **Status:** done
- **Priority:** medium
- **Added:** 2026-12-22
- **What:** The Library leads with the book being read, adds a Want to Read shelf and hand-set pages, and confirms before removing a book.
- **Why:** Library polish for the parallel build.
- **Plan:** `implementation.md` → F-007

### F-006 · Import from Goodreads and StoryGraph
- **Type:** feature
- **Status:** done
- **Priority:** medium
- **Added:** 2026-12-22
- **What:** Import shelves from a Goodreads or StoryGraph CSV export, from the You tab.
- **Why:** README MVP feature "Import your history".
- **Plan:** `implementation.md` → F-006

### F-005 · Notes tab
- **Type:** feature
- **Status:** done
- **Priority:** medium
- **Added:** 2026-12-22
- **What:** Browse notes by week and month, search them, play the recording, edit, share and delete.
- **Why:** Notes need a home once Reflect makes them.
- **Plan:** `implementation.md` → F-005

### F-004 · Reflect: voice journal and AI notes
- **Type:** feature
- **Status:** done
- **Priority:** high
- **Added:** 2026-12-22
- **What:** After a session, record or type a reflection; it's transcribed on the device and turned into a dated note with a title and points. Notes can be redone.
- **Why:** README build step 4, the feature that sets the app apart.
- **Plan:** `implementation.md` → F-004

### F-003 · Reading session
- **Type:** feature
- **Status:** done
- **Priority:** high
- **Added:** 2026-12-22
- **What:** Time a reading session with pause and resume and an optional goal, and log pages by typing or photographing the page number.
- **Why:** README build step 3; the core loop starts here.
- **Plan:** `implementation.md` → F-003

### F-002 · Scan to add
- **Type:** feature
- **Status:** done
- **Priority:** high
- **Added:** 2026-12-22
- **What:** Scan a book's barcode to add it to Currently Reading.
- **Why:** README build step 2.
- **Plan:** `implementation.md` → F-002

### F-001 · Library screen
- **Type:** feature
- **Status:** done
- **Priority:** high
- **Added:** 2026-12-22
- **What:** Search Open Library by title, author or ISBN, add books to Currently Reading, mark them Finished, saved with SwiftData.
- **Why:** README build step 1.
- **Plan:** none (built before tracking started; see `progress.md`)

---

## Templates

### F-000 · Feature name
- **Type:** feature
- **Status:** open
- **Priority:** medium
- **Added:** YYYY-MM-DD
- **What:** what someone can do once it's built, in a sentence or two.
- **Why:** the problem it solves or who asked for it.
- **Plan:** `implementation.md` → F-000

### E-000 · What goes wrong, in a few words
- **Type:** error
- **Status:** open
- **Priority:** medium
- **Added:** YYYY-MM-DD
- **What happens:**
- **Expected:**
- **Steps to reproduce:**
  1.
  2.
- **Where:** device, OS or browser, build or commit
- **Evidence:** error text, log line, screenshot path
- **Plan:** `implementation.md` → E-000
