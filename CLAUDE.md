# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project state

bRead is an early-stage iOS app. Build steps 1 (Library screen) and 2 (barcode scanning) are done. `README.md` is the product spec. `implementation.md` tracks progress through the build order: keep its status table, per-step notes and decisions log up to date at the end of each step.

## Project layout

- `bRead.xcodeproj` uses file-system synchronized groups: any file added under `bRead/` or `bReadTests/` is picked up automatically, with no project-file edits needed.
- `bRead/Models` holds SwiftData models, `bRead/Services` API clients, `bRead/Views` SwiftUI screens.
- iOS 26.0 deployment target, iPhone only, Swift 6 with `MainActor` default isolation. Mark networking and decoding types `nonisolated`.
- Tests use Swift Testing (`import Testing`, `@Test`, `#expect`).
- Bundle ID `com.emettmendel.bread`. The app target is signed with the free Personal Team (`DEVELOPMENT_TEAM = CPJZ6A223J`). Device installs expire after 7 days.

## Commands

```sh
# Build and run all tests on the Simulator
xcodebuild test -project bRead.xcodeproj -scheme bRead \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath build/DerivedData

# Install and launch the built app on the booted Simulator
xcrun simctl boot "iPhone 18 Pro"
xcrun simctl install booted build/DerivedData/Build/Products/Debug-iphonesimulator/bRead.app
xcrun simctl launch booted com.emettmendel.bread

# Build, install and launch on a connected iPhone (barcode scanning needs a real camera)
xcrun devicectl list devices   # find the device identifier
xcodebuild build -project bRead.xcodeproj -scheme bRead -destination 'id=<UDID>' \
  -derivedDataPath build/DerivedData -allowProvisioningUpdates
xcrun devicectl device install app --device <UDID> build/DerivedData/Build/Products/Debug-iphoneos/bRead.app
xcrun devicectl device process launch --device <UDID> com.emettmendel.bread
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

## iOS & SwiftUI Design Standards (Anti-Vibe-Coding Rules)

Build every view as a native iOS application following Apple Human Interface Guidelines—never as a web layout translated into SwiftUI.

### 1. Layout & Container Rules
- **No web-style card clutter:** Do NOT wrap every section in custom white `RoundedRectangle` containers with `.shadow()`. Use native `List`, `Form`, `.listStyle(.insetGrouped)`, and system materials (`.ultraThinMaterial`, `.regularMaterial`) for grouping and depth.
- **Native navigation:** Use `NavigationStack`, `.navigationTitle()`, `.searchable()`, `.toolbar()`, and `.swipeActions()` instead of custom header bars, floating action buttons, or hamburger menus.
- **Native sheets:** Present secondary flows using `.sheet()` with `.presentationDetents([.medium, .large])` and `.presentationDragIndicator(.visible)` instead of custom overlay modals.

### 2. Color, Typography & Icons
- **Semantic system colors only:** Never hardcode hex codes or static `Color.white` / `Color.black` for surfaces or text. Always use adaptive system tokens (`Color(.systemBackground)`, `Color(.secondarySystemGroupedBackground)`, `.primary`, `.secondary`, and the app's single `AccentColor`).
- **Dynamic Type typography:** Never use hardcoded pixel font sizes like `.font(.system(size: 14))`. Always use semantic text styles (`.largeTitle`, `.title2`, `.headline`, `.body`, `.subheadline`, `.caption`) with `.fontDesign(.rounded)` or `.default` only where appropriate.
- **SF Symbols only:** Never use emojis as UI icons or custom SVGs when a system symbol exists. Use `Image(systemName:)` paired with `.symbolRenderingMode(.hierarchical)` and `.symbolEffect()` for state changes.

### 3. Motion, Haptics & Secondary States
- **Spring physics:** Use interactive spring animations (`.spring(response: 0.35, dampingFraction: 0.8)`) instead of linear `.easeInOut` transitions. Stagger list/card appearances by 30–50ms rather than animating everything simultaneously.
- **Tactile feedback:** Attach `.sensoryFeedback(.impact(weight: .light), trigger:)` or `.selection` feedback to primary toggles, confirmations, and destructive actions.
- **No lazy secondary screens:** Apply the exact same polish to empty states (using native `ContentUnavailableView`), loading states, error alerts, and Settings sheets as the main screen. Never generate fake placeholder stats, dummy testimonials, or generic "AI marketing" copy.
