# Parallel tasks: shared rules

Five tasks run at the same time, each in its own Claude Code tab, git worktree and Simulator. Read this file, your task file and `CLAUDE.md` before writing code.

| Task | Branch | Folder | Simulator |
|---|---|---|---|
| 1 Reading session | `reading-session` | `../bread-session` | iPhone 18 Pro |
| 2 Reflect | `reflect` | `../bread-reflect` | iPhone 18 Pro Max |
| 3 Notes tab | `notes-tab` | `../bread-notes` | iPhone 17 |
| 4 Import | `import-history` | `../bread-import` | iPhone Air |
| 5 Library | `library-polish` | `../bread-library` | iPhone 17e |

## Stay in your lane
- Edit only the files your task lists as yours. New files are fine: Xcode picks them up automatically.
- **Nobody edits** `bRead/Models/`, `RootView.swift`, `PreviewData.swift`, `VoiceNoteStore.swift`, `bReadApp.swift`, `project.pbxproj`, `Assets.xcassets`, `CLAUDE.md`, `README.md` or `implementation.md`. If you need a change there, stop and ask the user.
- The other tasks' screens are placeholders in your worktree. Call them through the signatures below and don't fill them in.
- Work only in your own folder. Never switch branches, merge, or touch the other worktrees.

## Already built for you
- `Book`: `status` (`wantToRead`, `reading`, `finished`), `currentPage`, `pageCount`, `progress`, `sessions`.
- `ReadingSession(book:startPage:)`: starts timing at init. `pause()`, `resume()`, `end(endPage:)`, `duration(at:)`, `isActive`, `isPaused`, `note`. Insert it into the context and save when it starts. `end` also updates the book's `currentPage`.
- `SessionNote(session:title:points:transcript:audioFileName:audioSeconds:)`, plus `book` and `audioURL`. Insert it into the context.
- `VoiceNoteStore`: `newRecordingURL()`, `url(for:)`, `delete(_:)`. Only the file name is stored in SwiftData.
- `ReadingSessionView(book:)`: present with `.fullScreenCover`. `ReflectView(session:)`: present with `.sheet`.
- `Animation.bread` is the app's spring. `AccentColor` is set. `PreviewData.container()` supplies preview data.
- Camera, microphone and speech permission strings are in the project.

## Design
`docs/mockups/*.dc.html` are the target screens, and the `swiftui` note in `docs/mockups/canvas.json` maps them to SwiftUI. They show sample content: never ship invented numbers or copy. Follow the iOS & SwiftUI Design Standards in `CLAUDE.md`. Cover empty, loading, error and permission-denied states, dark mode, the largest text size and VoiceOver labels.

## Finishing
1. Add Swift Testing tests for your logic in a new file under `bReadTests/`.
2. Run all tests on **your** Simulator from your own folder:
   `xcodebuild test -project bRead.xcodeproj -scheme bRead -destination 'platform=iOS Simulator,name=<yours>' -derivedDataPath build/DerivedData`
3. Run the app on your Simulator and look at screenshots in light and dark mode.
4. Commit to your branch, staging only files you own by name. No Claude attribution. Don't push, and don't merge.
5. Reply with: what works, what you tested and how, what still needs a real iPhone, and anything you want added to `implementation.md`.
