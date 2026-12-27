# Contributing to beret

beret is at the concept stage. Bug reports, ideas, and discussion of the concept and
the first spec are welcome in issues. Please discuss changes to scope, privacy,
architecture, or how beret touches the menu bar before opening a pull request.

Outside code isn't accepted yet: beret is AGPL-3.0-only, and kafkade doesn't have a
rule for taking in outside code yet
([why](https://github.com/kafkade/kafkade-core/blob/main/docs/licensing.md#what-it-costs)).

## Principles

Never break the menu bar, never ask for Screen Recording, cost nothing while idle, and
keep everything on the Mac. See [AGENTS.md](AGENTS.md#product-constraints) for the
constraints every change keeps. Don't bring in code from other menu bar or notch apps,
even where their licence would allow it.

## Pull requests

- Start from an issue. Changes that touch saved layouts, encryption or recovery, the
  Rust–Swift boundary, the `ItemController` mechanism, or several PRs get a Spec Kit
  spec in `specs/` first; see [AGENTS.md](AGENTS.md#spec-driven-workflow). Cite the
  requirement IDs (V1-n, P0-n) it describes.
- Title in conventional-commit form: `feat(panel): …`, `fix(menubar): …`, `docs: …`.
- Fill in the pull request template, including how you verified the change and on
  which macOS build.
- Add user-facing changes under `## [Unreleased]` in [CHANGELOG.md](CHANGELOG.md).
- Never include a listing or screenshot of your own menu bar, secrets, or signing
  material.

## Checks

```sh
npm ci --ignore-scripts --no-fund --no-audit
npm run lint:markdown
bash scripts/check-rust.sh
bash scripts/build-beretkit.sh
bash scripts/test-beretkit.sh
xcodegen --spec apple/project.yml
xcodebuild test -project apple/beret.xcodeproj -scheme beret -destination 'platform=macOS'
```

The Rust checks run on any host with rustup, which installs the toolchain pinned in
`rust-toolchain.toml`. Everything else needs Apple silicon macOS 27 with Xcode 27 and
XcodeGen. Put your team id in the ignored `apple/Config/Local.xcconfig`.

## Security

Report vulnerabilities privately; see [SECURITY.md](SECURITY.md).
