# dead-scripts

Install dependencies with [pnpm](https://pnpm.io) (`pnpm install`). The `packageManager` field in `package.json` pins the version.

## Database

The catalog lives in `dev.db`, a SQLite database at the repository root that Git ignores. Edit it with `pnpm exec prisma studio`. `pnpm apple` exports it to the app's `seeds.json`, which is committed and is also the database's seed: `pnpm exec prisma migrate reset` rebuilds `dev.db` from the last export, so run `pnpm apple` first to keep newer edits. `pnpm exec prisma db seed` only fills an empty database.

The database uses globally unique slugs, not unique display names. Different artists can have songs called “Home” or albums called “Greatest Hits”; give each recording and release a distinct slug and preserve existing slugs. Back up `dev.db` before applying schema changes with `pnpm exec prisma migrate deploy`, then regenerate the client with `pnpm exec prisma generate`. The multi-artist migration changes only name indexes, not existing rows or IDs.

## `pnpm apple`

Exports all artists, albums and songs in the database to the Dead Sheets app in [`apple/`](apple/README.md): `seeds.json` and the score PDFs listed in `apple/Sheets/schema.json`. The output is committed, so only run it when songs or scores change. `pnpm apple-music` looks up the Apple Music IDs of albums, artists and singers that don't have one, and lists candidates for those it can't match. The app shows their artwork from Apple Music, so none of it is bundled. Apple Music IDs are optional; ambiguous artist or singer names need an ID set manually.

Set `APPLE_SCORES_DIR=/path/to/scores` to export scores from another root. `apple/Sheets/schema.json` maps song slugs to paths under that root, so each artist can have its own folder. The existing Grateful Dead scores folder remains the default. Output PDF filenames must be distinct, including case, unless recordings explicitly share the same source score. Conflicting filenames are rejected before any score is written.

## Tests

`pnpm test` (Node.js 24) checks database migrations, Apple Music token signing, recording matching and score export using temporary data, and that the committed `seeds.json` restores into a database that exports it unchanged. `pnpm lint` checks code with `oxlint` and `oxfmt`. Neither uses your database, iCloud files or Apple Music credentials.

## Shared agent skills

Coding agents share [`.agents/skills/`](.agents/skills/) at the repository root, and Claude Code uses links in `.claude/skills/`. The [Apple](apple/AGENTS.md#apple-skills) and [Android](AGENTS.md#android-skills) guides list when to use each skill.

- **Apple**: Run `pnpm skills:refresh apple` in each new checkout and after upgrading Xcode. This uses [Xcode 27's skill export](https://developer.apple.com/documentation/xcode/extending-and-customizing-agents) on your Mac. The exported skills and their Claude links stay out of Git.
- **Android**: The checkout includes eight skills from [Google's Android skills repository](https://github.com/android/skills), with the [source revision](.agents/android-skills/revision) and [Apache 2.0 license](.agents/android-skills/LICENSE.txt). Run `pnpm skills:refresh android` to update them from upstream and review the diff before committing.

Run `pnpm skills:refresh` to update both. The command replaces the selected skill directories, including bundled scripts and references. Keep project-specific instructions in `AGENTS.md`. If a running agent doesn't see new skills, reload its skills or start a new session.
