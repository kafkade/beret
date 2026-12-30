# Agent instructions

## Start here

Read [PRODUCT.md](PRODUCT.md), then [docs/concept.md](docs/concept.md) (its "Fixed
decisions" and "Decisions log" record what the maintainer has decided) and
[docs/spike-report.md](docs/spike-report.md) (what macOS 27 allows, measured). Then
open the roadmap issue ([#69](https://github.com/kafkade/beret/issues/69)): the order of
work, whose first item is the latest session handoff issue. Before a session ends, open
a new handoff issue (loose ends as a checklist, and a prompt for the next session), put
it first in the roadmap issue, and close the previous one. This
file defines how agents work; keep it consistent with those documents when the
maintainer approves a change. This is the only agent-instruction file; do not add
tool-specific copies such as `.github/copilot-instructions.md`. `CLAUDE.md` exists only
to import this file for Claude Code (`@AGENTS.md`); never add instructions to it.

Do not turn a recommendation into a decision. Ask before resolving choices that
materially affect scope, architecture, privacy, or how beret touches the menu bar.

## Current state

- Foundations in progress. The Phase 0 feasibility spike passed on macOS 27.3 stable
  with the limits the maintainer ruled on ([docs/spike-report.md](docs/spike-report.md));
  no beta has been tested. Spec [001](specs/001-v1-in-reach/spec.md) is accepted and
  being implemented phase by phase ([tasks](specs/001-v1-in-reach/tasks.md)): the Rust
  workspace (`crates/`), `apple/BeretKit`, and an XcodeGen project (`apple/project.yml`)
  exist; the app reads the bar but hides and moves nothing yet.
- `spike/` is a **throwaway prototype kept as reference** until v1 replaces it. Don't
  build product code on it or import it; write the product fresh. Its `logs/` and
  `snapshots/` list the maintainer's own menu bar and stay local (`.gitignore`).
- **beret** is lowercase everywhere: wordmark, display name, docs, and prose, even at
  the start of a sentence. The endorsement line is **by kafkade**. Bundle identifier:
  `com.kafkade.beret`. The concept's working name was "tray"; don't reintroduce it.
- macOS 27 and later, Apple silicon only. No iPhone app.

## Product constraints

1. **Never break the menu bar.** When in doubt, give every icon back. Any failure
   (an unexpected Accessibility tree, lost permission, a crash, a failed update) must
   fail safe: every icon visible again and the user's Settings › Menu Bar choices
   untouched, without a relaunch.
2. **No Screen Recording, ever.** beret uses the Accessibility permission only. It
   never captures the screen or reads window contents; item glyphs appear only if
   they can be read without capture.
3. **Calm and nearly invisible.** Zero idle cost: event-driven through AX and
   NSWorkspace notifications, no polling. The cursor moves only during deliberate
   layout edits (the simulated Cmd-drag) and is always put back. Every simulated drag
   hit-tests that it is pressing the intended item, stays inside the bar, and releases
   mouse buttons and modifiers on any failure, including a crash mid-drag. Simulated
   right-clicks on other apps' items are opt-in; left-click is the default.
4. **Private by construction.** No account, server, analytics, crash reporting, or
   third-party SDKs. The network is used only to check for and download updates.
   **All data is encrypted at rest through kafkade-core**, layouts included. Don't
   build beret's own encryption; until kafkade-core's encrypted storage lands, use
   only test data.
5. **One place for the top of the screen, without doing other apps' jobs.** A notch
   module ships only if it's about the top of the screen, doesn't do another kafkade
   app's job, keeps the privacy promise, and costs nothing when off. Each module is
   opt-in and asks for its own permissions only when it's turned on. No notes feature.
6. **No copied code.** Thaw, Ice, Mantel, Hidden Bar, Bartender, Droppy and every
   other project are references for behaviour only, never sources of code, copy,
   branding, or assets, even where the licence would allow it. Write new code.
7. **Apple-native.** SwiftUI and AppKit, platform APIs first. Distribution is
   Developer ID, notarised, with Sparkle updates; not the Mac App Store.
8. **Incremental delivery.** Build the requested slice end to end. No speculative
   servers, sync, plugin systems or shelf modules ahead of the roadmap.
9. **Open source.** AGPL-3.0-only with the [names policy](TRADEMARKS.md). Outside
   code isn't accepted yet. Keep code and docs public-ready; never commit personal
   data (including a real menu bar listing), secrets, or signing material.

## Brand files

Everything in `brand/` except `brand-guidelines.md` is generated upstream, in kafkade's
private brand repository, and copied in. Never edit, redraw, or add those files here;
CI checks them with `shasum -a 256 -c brand/SHA256SUMS`. Ask the maintainer for any
change to the mark, icons, or social preview. Don't link to the brand repository: it
isn't public.

## Working on the maintainer's Mac

The menu bar is shared and live. Anything that moves, hides or presses an item acts
on the maintainer's real menu bar.

- Snapshot the bar (order and hidden set) before an experiment, restore it after,
  and compare.
- Never Cmd-drag, hide, or press another app's item without the maintainer's
  go-ahead for that run; use beret's own test items where possible.
- Using the keyboard or mouse during a simulated drag or a Mac UI test interferes
  with it; such failures aren't evidence of a bug.

## Architecture boundaries

See [docs/concept.md](docs/concept.md#architecture). Planned, not built yet.

- **Swift app:** `MenuBarModel` (enumeration and change events), `ItemController`
  (the only code that knows MenuBarAgent's Accessibility shape and the Cmd-drag
  mechanism; swappable per macOS release), `NotchGeometry`, `PanelUI`, settings,
  Sparkle, the login item. Accessibility, CGEvent and `NSStatusItem` stay in Swift.
- **Rust core (`beret-core`):** pure logic, no I/O: layout planning (current bar plus
  desired layout gives the fewest moves and the plan to undo them), item identity
  across relaunches, later profiles and rules. Swift re-reads the live bar before
  applying or undoing a plan.
- **Storage (`beret-store`):** a separate crate on kafkade-core's encrypted storage,
  kept out of `beret-core` so the core stays pure.
- **Boundary rules:** Swift calls Rust off the main thread through one serial actor;
  panics never cross the boundary; hot paths (AX events, pointer, panel animation)
  never call Rust per event, only when the layout or state changes.

## Spec-Driven Workflow

beret uses [Spec Kit](https://github.com/github/spec-kit) v1.5.0 with the kafkade
preset (`presets/kafkade` in `kafkade/agentkit`, v1.4.0, with Spec Kit's Git extension),
adopted 2026-12-26.
`.specify/memory/constitution.md` points back to this file; this file stays
authoritative. The Claude integration's skills in `.claude/skills/` serve both Claude
Code and Copilot CLI.

Choose the lightest layer that is safe:

1. **Release contract:** there is no `docs/release-alpha.md` yet. Until there is,
   requirements are cited by these IDs: **V1-1 to V1-5**, the numbered items of
   "v1: in reach" in [docs/concept.md](docs/concept.md#v1-in-reach), and **P0-1 to
   P0-8**, the Phase 0 must-pass tests in the same document, with their 27.3 results
   in [docs/spike-report.md](docs/spike-report.md). The GitHub milestone is
   "Alpha — v1: in reach". Scope changes need maintainer approval and matching
   updates to the concept and the milestone.
2. **Issue:** the default for one PR-sized change, with scope, requirement IDs, and
   acceptance criteria. The feature form's "Needs a spec?" checklist lists the
   triggers for layer 3; confirm it during triage.
3. **Spec Kit feature** in `specs/NNN-short-name/`, created with `/speckit-specify`,
   `/speckit-plan`, `/speckit-tasks`, and `/speckit-implement`. Required when a change
   touches persisted data or formats (saved layouts and their migrations); encryption
   or recovery; the UniFFI surface; the `ItemController` mechanism; adds a user
   journey; spans several PRs; or has open decisions with real trade-offs.
4. **ADR** in `docs/adr/` for lasting trade-offs found while planning; `Proposed`
   until the maintainer accepts it.

Run one Spec Kit command per maintainer request, then stop. The maintainer accepts the
spec before planning and the plan before tasks, and separately authorizes
implementation. Record an approval in an artifact's Approval table only when the
maintainer states it. Optional `/speckit-clarify`, `/speckit-analyze`, and
`/speckit-checklist` runs do not replace approval.

Each Spec Kit feature lives on its own branch. `/speckit-specify` creates
it through Spec Kit's Git extension, from the default branch, with the same
`NNN-short-name` as its spec directory. Use `/speckit-kafkade-switch` to move
between features: it stashes unfinished work under the branch's name,
switches, fast-forwards, restores that branch's stash, and points
`.specify/feature.json`, which Git ignores, at the branch's spec. The preset
replaces the extension's auto-commit with `/speckit-git-commit`, which stages
the work and proposes a commit without making it. Do not edit
generated files under `.specify/` or `.claude/skills/` by hand; change the
preset in agentkit and update it with `specify preset update`. Spec Kit's
scripts need a Python with PyYAML: if a command reports that PyYAML is
required, set `SPECKIT_PYTHON_EXECUTABLE` as the preset README describes
rather than installing packages into the system Python.

## Specs and releases

A spec is not a release. Specs and issues add user-facing entries under `Unreleased`
in `CHANGELOG.md` as they merge. The maintainer cuts a release when a coherent set is
ready (a roadmap stage in [docs/concept.md](docs/concept.md#product), or a build worth
installing); beret has no release procedure beyond that yet. Choose the bump from what
accumulated:

- Before 1.0: features or incompatible changes bump the minor version; fixes-only
  releases bump the patch.
- From 1.0: Semantic Versioning, with incompatible changes as major.

Release notes name the specs they include and call out persisted format changes that
older builds can't read. The saved-layout schema version, once it exists, stays
independent of the app version.

## Git Policy

**Agents never create a commit; the maintainer makes every one.** Within
that rule, agents may:

- read Git state, and `git fetch`;
- stage with `git add`;
- create and switch branches with `git switch`, `/speckit-specify`, and
  `/speckit-kafkade-switch`;
- `git stash push` with a message, and `git stash pop` or `git stash apply`;
- update with `git pull --ff-only`;
- push a feature branch the maintainer has committed to, with
  `git push -u origin <branch>` the first time.

Agents never commit or amend, merge, rebase, cherry-pick, revert, reset,
restore or check out files over changes, clean, tag, drop or clear stashes,
delete branches, force-push, or push the default branch. They don't create or
change pull requests, issues, or milestones unless the maintainer asks.

After each change, stage it and propose a commit as `/speckit-git-commit`
describes: show the staged files and a ready `git commit -m '…'` command with
a message in this repository's commit style, then stop. The maintainer
reviews, edits, and runs it.

Don't use Git worktrees: work in this folder, one feature branch at a time.

## Pull requests and changelog

- PR titles use conventional commits, with a scope when useful: `feat(panel): …`,
  `fix(menubar): …`, `docs: …`, `test: …`, `refactor: …`, `chore: …`.
- Fill every section of `.github/pull_request_template.md`.
- Add user-facing changes under `## [Unreleased]` in `CHANGELOG.md`.

## CI and branch protection

Repository settings, labels, the milestone, and branch protection are managed with
OpenTofu in `kafkade/github-infra` (`repos/beret/`). `.github/workflows/ci.yml` has the
child jobs `Markdown`, `Rust` (Linux) and `Apple` (macOS with Xcode 27), and the
aggregate **`CI Pass`**. It is not required yet: require it in github-infra only after
it is proven (see that root's README). Renaming `CI Pass` later needs the matching
github-infra change, or PRs are blocked. Always flag it. The `Apple` job needs a runner
with Xcode 27: the repository variable `MACOS_RUNNER` sends it to the maintainer's Mac
(runner `beret-mac`, switched with `mac-runners on|off beret`) for pushes, manual runs
and pull requests from this repository's branches, never for forks
([docs/ci-self-hosted-mac.md](docs/ci-self-hosted-mac.md)). Without it the job uses
GitHub's `macos-latest` and fails clearly if that has no Xcode 27. The jobs are
`Markdown`, `Rust`, `Choose the macOS runner` and `Apple`, all in `CI Pass`'s `needs`.
`Markdown` also checks the brand files against `brand/SHA256SUMS`.

Node is pinned in `.node-version`, `package.json` and the workflow (with its checksum);
change all three together. Rust is pinned by `rust-toolchain.toml` and `Cargo.lock`;
XcodeGen by version and checksum in the workflow. `package.json` overrides `katex` to `^0.18.2` (a low-severity advisory below
0.18.2) because `markdownlint-cli2` reaches an older KaTeX through
`micromark-extension-math`; remove the override once that package accepts a patched
KaTeX. Workflows SHA-pin actions and use only the allowlist (`actions/checkout`); run
tools as shell steps with locked versions.

## ADRs

Architecture decisions live in `docs/adr/NNNN-short-title.md` with a status
(Proposed, Accepted, Superseded). Only the maintainer accepts an ADR.

## Validate

```sh
npm ci --ignore-scripts --no-fund --no-audit
npm run lint:markdown
bash scripts/check-rust.sh            # fmt, clippy -D warnings, tests (any host)
bash scripts/build-beretkit.sh        # Apple silicon macOS: bindings + BeretFFI.xcframework
bash scripts/test-beretkit.sh         # BeretKit tests
xcodegen --spec apple/project.yml     # generates apple/beret.xcodeproj (ignored)
xcodebuild test -project apple/beret.xcodeproj -scheme beret -destination 'platform=macOS'
bash scripts/test-ui.sh               # Mac UI tests on the live bar: local only, never in CI
bash scripts/test-ui.sh --with-menubaragent-restart   # also restarts MenuBarAgent once
```

`scripts/test-ui.sh` runs the `beret-ui` scheme (`apple/beretUITests`): the panel from
the hotkey, every overflowed test item opened from the keyboard with no pointer
movement, Esc, and Settings. It uses only beret's own test items, needs beret allowed
in System & App Protection Override and a bar full enough that the test items overflow
(otherwise it skips), takes the keyboard for about a minute, and refuses to start while
another Mac UI test run is active.

Put your team id in the ignored `apple/Config/Local.xcconfig`
(`DEVELOPMENT_TEAM = …`) so the app is signed with a stable identity and keeps its
Accessibility grant across rebuilds. Run the app with `bash scripts/run-beret.sh`
(`--reset` clears its Accessibility record first): it installs the one registered copy
in `~/Applications`, because macOS attaches the permission prompt and the Settings entry
to whichever copy of `com.kafkade.beret` it finds first. The unit tests use the app as their host but never
touch the menu bar. Generated bindings, `BeretFFI.xcframework`, the `.xcodeproj` and
`target/` are ignored; never commit them. `apple/Tools/` holds development-only tools
(`BeretTestItems`, `beret-diagnostics`); `beret-diagnostics snapshot` lists the real
menu bar, so its output stays on the Mac.

The spike builds with `cd spike && swift build -c release` (Xcode with the macOS 27
SDK; Rust via rustup for `spike/rustcore`). It's reference code: build it to rerun a
measurement, not as a product check.
