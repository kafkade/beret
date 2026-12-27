# beret Constitution

This constitution adopts the repository's agent instructions instead of
restating them, so the project has one source of principles. Agents load
`AGENTS.md` in every session; Spec Kit phases read this file and follow it
there.

## Core Principles

### I. AGENTS.md governs

`AGENTS.md` is authoritative. The sections listed under "Principle sections"
below are this project's non-negotiable principles. Read `AGENTS.md` in full
before any Spec Kit phase. Where a Spec Kit template or command conflicts with
it, `AGENTS.md` wins; note the conflict in the artifact.

### II. Product truth and scope

`PRODUCT.md` records current product truth: users, purpose, positioning, and the
four product principles, which every spec and plan must keep: never break the
menu bar (when in doubt, give every icon back); calm and nearly invisible (zero
idle cost, no cursor movement outside deliberate layout edits, no nagging); one
place for the top of the screen without doing other apps' jobs; private by
construction (no Screen Recording, no account, everything on the Mac and
encrypted at rest through kafkade-core). `AGENTS.md` turns them into the
product constraints.

`docs/concept.md` records the maintainer's fixed decisions, the decisions log,
and the roadmap; its "v1: in reach" items (V1-1 to V1-5) and Phase 0 must-pass
tests (P0-1 to P0-8) are the scope contract until a `docs/release-alpha.md`
exists. Every spec cites those IDs or explains why none apply.
`docs/spike-report.md` is the evidence for what macOS 27 allows, per build.
ADRs in `docs/adr/` (`NNNN-short-title.md`) record why. The GitHub milestone
"Alpha — v1: in reach" and its issues record status and order.

### III. Maintainer approval gates

Each phase (specify, plan, tasks, implement) needs the maintainer's explicit
approval before the next begins. Agents never record an approval the
maintainer didn't give, and a recommendation is not a decision. Accepting a
plan doesn't authorize implementation unless the maintainer says so.

### IV. Evidence over claims

A requirement is met only when a named check demonstrates it. Record the
exact command or procedure and its result; mark anything that needs hardware,
credentials, or maintainer access as blocked rather than passed.

### V. Git and tracker boundaries

Follow the Git policy in `AGENTS.md`. Unless it says otherwise, agents leave
every change uncommitted for maintainer review and don't create or change
branches, commits, pull requests, issues, or milestones without explicit
authorization.

### VI. Specs are not releases

Implementing a spec adds `Unreleased` changelog entries; it doesn't bump a
version, tag, or publish. The maintainer cuts releases, following the release
policy in `AGENTS.md`.

## Principle sections

- Product constraints
- Working on the maintainer's Mac
- Architecture boundaries
- Spec-Driven Workflow
- Specs and releases
- Git Policy
- Pull requests and changelog
- CI and branch protection
- ADRs

## Governance

Amend principles in `AGENTS.md` through the normal review process, not here.
Change this file only when the list of principle sections or the product
truth documents change, and bump its version: MINOR when a section is added
or removed, PATCH for wording.

**Version**: 1.0.0 | **Ratified**: 2026-12-26 | **Last Amended**: 2026-12-26
