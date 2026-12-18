# Dead Sheets

Lead sheets and lyrics for iPhone, iPad, Mac, Apple TV, Apple Watch and CarPlay. The bundled catalog focuses on the Grateful Dead, but the app supports multiple artists without a primary artist. Browse by song, album, artist, singer or writer, put songs in setlists, and step through them on stage with the toolbar or a page-turner pedal. Songs play from Apple Music, and the open song can follow you to your other devices.

| Platform | What it shows |
| --- | --- |
| iPhone | The library, then the lead sheet, with lyrics in a sheet, or beside the lead sheet in landscape |
| iPad, Mac | The library beside the lead sheet, with lyrics in an inspector |
| Apple TV | Album covers, round photos and song lists, a tab each; the lead sheet beside its lyrics, zoomed with the remote |
| Apple Watch | Lyrics, following the song open on the iPhone |
| CarPlay | Songs and albums, played through Apple Music |

## Building

Requirements: Xcode 27.1 or later.

Every target builds with the 27 SDKs and deploys to 26.0, so the app runs on the 26 releases too. The 27 releases dropped Intel Macs and some older iPads and Apple Watches, which stay on 26.

1. Open `leadsheets.xcodeproj`. The `leadsheets` scheme builds the iPhone, iPad, Mac and Apple TV app, and embeds the watch app in iOS builds.
2. Choose a run destination and run. Signing uses team `LQR2VDPY65`.

Everything the app bundles is in the repository: the catalog (`DeadSheetsKit/Sources/DeadSheetsKit/Resources/seeds.json`) and the lead sheets (`Sheets/`). A fresh clone builds the complete app, and so does CI. Album covers and artist photos aren't bundled: the app fetches them from Apple Music by ID, once Apple Music access is allowed.

## Generating the data

The scripts in the repository root generate the data from the Prisma database and the scores in iCloud Drive. Their output is committed, so they only need to run on a machine with both, after something changes:

```sh
pnpm apple-music   # look up Apple Music IDs for albums, artists and singers without one
pnpm apple         # write seeds.json, and update the lead sheets from iCloud Drive
```

`pnpm apple` writes:

- `DeadSheetsKit/Sources/DeadSheetsKit/Resources/seeds.json`: the catalog.
- `Sheets/pdfs/`: each song's score, named after its `fileName` in the catalog.

Artists, releases and recordings are identified by globally unique, stable slugs; their display names do not have to be unique. Do not rename existing song slugs when adding artists: favorites, setlists and device sync refer to them. Give a new recording an artist- or release-qualified slug when its title is already used.

`Sheets/schema.json` says where each song's score lives in the scores folder, keyed by song slug. Set `APPLE_SCORES_DIR` when running `pnpm apple` to choose a different root; paths in the schema can include artist folders. The default remains the original Grateful Dead scores folder. A new song needs an entry there, or `pnpm apple` stops before writing anything. The script only rewrites PDFs whose content changed, and removes sheets for songs that left the catalog. Commit whatever changes under `Sheets/`.

## Testing

```sh
swift test --package-path DeadSheetsKit                     # catalog, grouping, search and seed integrity
xcodebuild test -project leadsheets.xcodeproj -scheme leadsheets \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro'   # UI tests
swift format lint --recursive --strict .                     # formatting
```

The seed-integrity tests check that catalog references resolve, supplied Apple Music IDs are valid, and every song has a sheet. Lyrics, singer, writer credits and Apple Music IDs are optional, so instrumental and independently released music can be included. They also check that `Sheets/schema.json` covers exactly the catalog's songs, and that `Sheets/pdfs` has a PDF for every song, and nothing else.

UI tests launch the app with `-inMemoryUserData`, so favorites and setlists start empty each time, and `-noArtwork`, so it doesn't ask for Apple Music access.

Some layouts behave differently on 26 and 27, so run the UI tests on both:

```sh
xcodebuild -downloadPlatform iOS -buildVersion 23F77        # the iOS 26.5 simulator, once
xcodebuild test -project leadsheets.xcodeproj -scheme leadsheets \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.5'
```

iPhone Duo puts the navigation bars and toolbars in a column down the side, with search as a button there. Its simulator boots closed and can't be opened from a test. It also keeps its interface upright when a test turns it, and key presses from XCTest don't reach the app, so the rotation, landscape and arrow-key tests skip there:

```sh
xcodebuild test -project leadsheets.xcodeproj -scheme leadsheets \
  -destination 'platform=iOS Simulator,name=iPhone Duo'
```

For pull requests that change files under `apple/` other than Markdown, CI checks formatting and creates unsigned archives for macOS, iOS + watchOS and tvOS with Xcode 27.1. Warnings fail the build. CI also runs the package tests and UI tests on iPhone and Apple TV simulators with 27 and 26.5, plus iPhone Duo. For now, the iPhone tests on iOS 26.5 can fail without failing CI, because [GitHub's runner image loses that simulator](https://github.com/actions/runner-images/issues/15374).

On pushes to `main` with those changes, CI checks formatting and runs the package tests, while skipping the unsigned archives and UI tests. TestFlight then creates signed archives for all three platforms and checks each for warnings before uploading. Workflow changes run `actionlint`. To run the full Apple workflow manually, select the branch in the Actions tab.

## Releasing

Every merge to `main` that changes `apple/`, other than its Markdown, uploads TestFlight builds for iOS (with the watch app), macOS and tvOS once CI passes. To upload without a change, for example when the 90-day builds expire, run the Apple workflow from the Actions tab.

- The `testflight` environment, which only deploys from `main`, holds an App Store Connect team key with the Admin role: `ASC_KEY` (the contents of the `.p8`), `ASC_KEY_ID` and `ASC_ISSUER_ID`.
- Archives are signed for development, which needs a registered device for each platform. CI has its own development certificate, `DEVELOPMENT_CERTIFICATE` (a base64 `.p12`) and `DEVELOPMENT_CERTIFICATE_PASSWORD`, which expires on 2027-10-26, after which the TestFlight jobs fail. To replace it, export a new Apple Development certificate as a `.p12` (Xcode → Settings → Accounts → Manage Certificates) and update both secrets.
- Uploads are signed with cloud-managed distribution certificates, and Xcode gives each one the next build number for its platform (`ExportOptions.plist`), so only the version needs bumping: `xcrun agvtool new-marketing-version 1.1`.
- Before the first TestFlight build, deploy the `SongSelection` record type to Production in the CloudKit Console. Production builds can't create it.
- In App Store Connect, set App Privacy to "Data Not Collected", and use [`PRIVACY.md`](PRIVACY.md) as the privacy policy URL.

See [`ARCHITECTURE.md`](ARCHITECTURE.md) for how the code fits together.
