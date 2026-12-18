# AGENTS.md

Guidance for coding agents working in this repository. Read [`README.md`](README.md) for the catalog database and the scripts that export it.

## Apple apps

Work in `apple/` follows [`apple/AGENTS.md`](apple/AGENTS.md), which has its own build, test and formatting commands.

## Shared skills

- Keep one copy of each shared skill in [`.agents/skills/`](.agents/skills/). Claude Code uses relative symlinks to these files.
- For each skill that matches the task, read its `SKILL.md` and the relevant references, even if your agent doesn't discover skills automatically. Keep project rules and supported versions in force.
- Before adopting a new API or upgrading a dependency, check the current official documentation and release notes for availability and deprecations. The [refresh instructions](README.md#shared-agent-skills) cover updates to the skills themselves.

The [Apple guide](apple/AGENTS.md#apple-skills) lists when to use Xcode's skills.

### Android skills

There is no Android app here yet. Use Google's skills for Android work, and check current APIs and library versions with `android docs search` or [Android Developers](https://developer.android.com/).

- [`android-cli`](.agents/skills/android-cli/SKILL.md) for documentation, SDKs, emulators and inspecting the running app.
- [`adaptive`](.agents/skills/adaptive/SKILL.md) for responsive layouts, navigation and state across window changes.
- [`edge-to-edge`](.agents/skills/edge-to-edge/SKILL.md) for system bars, keyboard insets and cutouts.
- [`wear-compose-m3`](.agents/skills/wear-compose-m3/SKILL.md) for Wear OS screens and Material 3 components.
- [`jetpack-compose-performance`](.agents/skills/jetpack-compose-performance/SKILL.md) for recompositions and dropped frames.
- [`anr-audit-and-fix`](.agents/skills/anr-audit-and-fix/SKILL.md) for main-thread blocking and ANR reports.
- [`r8-analyzer`](.agents/skills/r8-analyzer/SKILL.md) for release shrinking and keep rules.
- [`testing-setup`](.agents/skills/testing-setup/SKILL.md) for test infrastructure and coverage planning.
