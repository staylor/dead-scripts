# AGENTS.md

Guidance for coding agents working in `apple/`. Read [`README.md`](README.md) for building and the data pipeline, and [`ARCHITECTURE.md`](ARCHITECTURE.md) for how the code fits together.

## Apple skills

Use the matching Xcode skill in `../.agents/skills/<name>/SKILL.md`. If missing, run `pnpm skills:refresh apple` from the repository root with Xcode 27 selected. When Xcode's export is unavailable, use [Apple Developer Documentation](https://developer.apple.com/documentation/) directly.

- `swiftui-specialist` for writing, reviewing and tuning SwiftUI views.
- `swiftui-whats-new-27` for SDK 27 APIs and migration issues. Check availability and keep the OS 26 fallback working.
- `app-resizability` for window resizing, multitasking and adaptive layouts.
- `modernize-tests` for Swift Testing patterns and XCTest migrations.
- `xctrace` for profiling with Instruments and interpreting traces.

## Commands

```bash
# Package tests: catalog, grouping, search, seed integrity
swift test --package-path DeadSheetsKit

# Builds (the iOS build includes the watch app)
xcodebuild build -project leadsheets.xcodeproj -scheme leadsheets -destination 'generic/platform=macOS' CODE_SIGNING_ALLOWED=NO
xcodebuild build -project leadsheets.xcodeproj -scheme leadsheets -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO
xcodebuild build -project leadsheets.xcodeproj -scheme leadsheets -destination 'generic/platform=tvOS Simulator' CODE_SIGNING_ALLOWED=NO

# iPhone UI tests
xcodebuild test -project leadsheets.xcodeproj -scheme leadsheets -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM=

# Formatting
swift format lint --recursive --strict .
```

## Rules

- Keep every platform building: macOS, iOS + watchOS and tvOS. Shared views compile for tvOS, where `textSelection`, PDFKit and SwiftData-backed features don't exist.
- Keep the build free of warnings: CI fails on any.
- Every target deploys to 26.0 and builds with the 27 SDKs. An API that's new in 27 goes behind `if #available`, with a fallback for 26. Inspectors, split views and safe areas have behaved differently on 26 and 27, so check layout changes on both; CI runs the UI tests on both.
- Put logic that doesn't need UIKit, AppKit or SwiftData in DeadSheetsKit, and test it with Swift Testing.
- Swift 6 with main-actor default isolation: mark delegate callbacks that arrive on background queues `nonisolated`. Use `@Observable`, `os.Logger` and async APIs, not `ObservableObject`, `print` or completion handlers.
- Don't edit `seeds.json` or the files in `Sheets/pdfs` by hand. `pnpm apple` generates them from the Prisma database and iCloud Drive, using `Sheets/schema.json` to find each score, and the seed-integrity tests guard them.
- Don't bundle album covers or artist photos. `ArtworkStore` fetches them from Apple Music by the Apple Music IDs on albums, artists and singers, which `pnpm apple-music` looks up.
- New user data goes in `Models/UserData.swift`, keyed by song slug, with no unique constraints and a default for every property.
- Keep a split view's column and an inspector's presentation in the view's own `@State`. On iOS 27.2 neither follows a binding into an `@Observable` object.
- Give new list rows an accessibility identifier, and add a UI test for new navigation.
- Keep the UI tests in XCTest. Under Swift Testing in Xcode 27.3, `waitForExistence` often gives up long before its timeout, so the converted tests fail at random.
- UI tests also run on iPhone Duo, where the system stacks the bars' buttons in a column down the side. Find a bar button anywhere in the app, not inside `navigationBars` or `toolbars`.
