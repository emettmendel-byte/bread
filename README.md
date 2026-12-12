# bRead

A reading app built around one loop: **find → read → reflect → share → discover next**.

Locking apps while you read and tracking reading already exist (FirstPage, ReadLock, Bookly). What makes bRead different is **Reflect**: after each session you record a short voice note, and the AI turns it into a dated note you can search, get quizzed on, and connect across books. The AI summarizes *your* thoughts, not the book's text.

---

## Features

Phase: **MVP** = first build · **Next** = right after launch · **Later** = once there's traction

### 1. Find
| Feature | What it does | Where it comes from | Phase |
| --- | --- | --- | --- |
| Scan to add | Scan a barcode to add a book to Currently Reading; later, add a whole shelf from one photo of the spines | Apple VisionKit; book data and covers from Open Library / Google Books | MVP |
| Import your history | Goodreads/StoryGraph CSV import, plus optional RSS sync of public shelves | Build: CSV parser + Goodreads public shelf RSS | MVP |
| Library finder | Which books on your list you can borrow now, wait times, alerts when a hold is ready | OverDrive (Libby) APIs, partner approval needed; WorldCat (OCLC key) | Next |
| Borrow or buy links | Links to Libby, used copies, ebooks, Bookshop.org | OverDrive Title Link API; Bookshop.org affiliate program | Next |

### 2. Read
| Feature | What it does | Where it comes from | Phase |
| --- | --- | --- | --- |
| Lock-screen reading timer | A session that blocks chosen apps until the timer ends | Apple Screen Time API (Family Controls; needs paid account + Apple approval) + Live Activities | MVP (timer first, locking last) |
| Page tracking | Log your page by hand or by photographing it | Build; VisionKit text recognition | MVP |
| Reading stats and focus | How much and when you read, streaks, attempts to open blocked apps | Build from session data; Swift Charts | Next |

### 3. Reflect
| Feature | What it does | Where it comes from | Phase |
| --- | --- | --- | --- |
| Voice journal | ~30-second voice note after a session, saved by book and day | Apple Speech framework (on-device) | MVP |
| AI session notes | Turns each recording into a short dated note | Apple Foundation Models (on-device, free) or Claude/OpenAI API via server | MVP |
| Highlight capture | Photograph a passage to save it to the book's notes | VisionKit text recognition | Next |
| Ask your reading | Chat with your own notes across every book | AI API + note embeddings (pgvector in Supabase) | Next |
| Recall prompts | Asks what you remember days later (spaced repetition) | FSRS (open source) + AI API; push notifications | Next |
| Connections across books | Points out when a new idea links to an older note | Note embeddings + AI API | Later |

### 4. Share
| Feature | What it does | Where it comes from | Phase |
| --- | --- | --- | --- |
| Send recommendations | Send a book with a note; lands in friend's Want to Read | Supabase + push notifications | Next |
| Reviews and ratings | Rate and review, with a draft from your journal | Build; AI API drafts | Next |
| Book groups | Chapter-by-chapter discussion without spoilers | Stream or Supabase Realtime | Later |
| Buddy reads and streaks | Read alongside a friend | Supabase | Later |
| Quote cards | Turn a highlight into a shareable image | Build; iOS share sheet | Later |
| Year-in-reading wrap | End-of-year recap from stats and journal | Build; AI API | Later |

### 5. Discover next
| Feature | What it does | Where it comes from | Phase |
| --- | --- | --- | --- |
| Topic reading paths | Pick a topic, get a beginner-to-advanced list | Open Library subjects + Google Books, ordered by AI; Open Syllabus for academic topics | Next |
| Recommendations from your journal | Suggestions based on ideas in your notes | Book map (Open Library descriptions → embeddings → UMAP) matched to note embeddings | Later |
| Friends' picks | Books friends sent or rated highly, with library availability | Supabase + library finder | Next |

---

## Tech stack

- **App:** iOS first, Swift + SwiftUI (Screen Time locking requires native iOS)
- **Local data:** SwiftData (no server needed for the MVP)
- **Backend (when needed):** Supabase free tier (auth, Postgres + pgvector, storage, Edge Functions)
- **AI:** Apple Foundation Models on-device where supported; otherwise Claude/OpenAI API, **called from a Supabase Edge Function, never with the key inside the app**
- **Book data:** Open Library API, Google Books API

## Developing for free

- Xcode (free, needs a Mac) + iPhone Simulator for most testing
- Run on your own iPhone with a free Apple ID ("Personal Team"); the install expires after 7 days, then reinstall
- The **$99/yr Apple Developer account** is only needed for Screen Time locking, push notifications, TestFlight, and the App Store, so pay for it at step 5

## Build order

1. **Library screen:** search a book (Open Library) and add it to Currently Reading; save with SwiftData
2. **Scan to add:** barcode scanner with VisionKit
3. **Reading timer:** start/stop sessions, log time and pages (no locking yet)
4. **Voice journal + AI notes:** record → transcribe → dated AI note per session
5. **App locking:** Screen Time API (paid account + Family Controls approval)
6. **TestFlight:** 10–20 testers; check whether people still journal after week one

## Open questions

- [ ] Library availability: OverDrive partnership via a pilot library, WorldCat, or library-by-library?
- [ ] Does the voice journal stick after week one? Test with 15–20 readers.
- [ ] Android approach for app locking
- [ ] AI cost per voice note, and where recordings are stored
