# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project state

bRead is an early-stage iOS app. Build step 1 (Library screen) is done. `README.md` is the product spec.

## Project layout

- `bRead.xcodeproj` uses file-system synchronized groups: any file added under `bRead/` or `bReadTests/` is picked up automatically, with no project-file edits needed.
- `bRead/Models` holds SwiftData models, `bRead/Services` API clients, `bRead/Views` SwiftUI screens.
- iOS 26.0 deployment target, iPhone only, Swift 6 with `MainActor` default isolation. Mark networking and decoding types `nonisolated`.
- Tests use Swift Testing (`import Testing`, `@Test`, `#expect`).
- Bundle ID `com.emettmendel.bread`. `DEVELOPMENT_TEAM` is empty; set the Personal Team in Xcode before running on a device.

## Commands

```sh
# Build and run all tests on the Simulator
xcodebuild test -project bRead.xcodeproj -scheme bRead \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath build/DerivedData

# Install and launch the built app on the booted Simulator
xcrun simctl boot "iPhone 18 Pro"
xcrun simctl install booted build/DerivedData/Build/Products/Debug-iphonesimulator/bRead.app
xcrun simctl launch booted com.emettmendel.bread
```

## What the app is

The core loop is **find → read → reflect → share → discover next**. The feature that sets it apart is **Reflect**: after a reading session the user records a ~30s voice note, and the AI turns it into a dated, searchable note. The AI summarizes the user's own thoughts, never the book's text. Keep that constraint in any AI feature.

`README.md` holds the full feature table, with each feature tagged MVP / Next / Later. Build MVP features only unless asked otherwise.

## Planned architecture

- **iOS first, Swift + SwiftUI.** Native is required because app locking uses Apple's Screen Time API (Family Controls).
- **Local data: SwiftData.** The MVP has no server.
- **Backend (only when a feature needs it): Supabase**, for auth, Postgres + pgvector (note embeddings), storage and Edge Functions.
- **AI:** Apple Foundation Models on-device where supported. Otherwise call Claude/OpenAI **through a Supabase Edge Function. Never put an API key in the app binary.**
- **Book data:** Open Library API, plus Google Books.
- **Apple frameworks in use:** VisionKit (barcode scanning, text recognition for page numbers and highlights), Speech (on-device transcription), Live Activities (reading timer), Swift Charts (stats).

## Build order (from README)

1. Library screen: search Open Library, add to Currently Reading, persist with SwiftData
2. Scan to add: VisionKit barcode scanner
3. Reading timer: start/stop sessions, log time and pages (no locking yet)
4. Voice journal + AI notes: record → transcribe → dated AI note per session
5. App locking: Screen Time API
6. TestFlight

## Constraints

- Development targets the free Apple ID ("Personal Team") and the Simulator. Do not add capabilities that need the $99/yr developer account (Family Controls / Screen Time, push notifications, TestFlight) before step 5.
