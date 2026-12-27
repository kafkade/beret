# 0002: The Rust core boundary

**Status**: Accepted (2026-12-27; proposed 2026-12-26). Issue [#8](https://github.com/kafkade/beret/issues/8).

## Context

beret is mostly macOS integration, which stays in Swift. Following cork's rule
([cork ADR 0003](https://github.com/kafkade/cork/blob/main/docs/adr/0003-rust-core-boundary.md)),
a Rust core earns its place only with logic that is easy to get wrong and worth testing
alone. Two parts qualify: matching items across relaunches, and planning the fewest moves
with an exact undo. Storage must go through kafkade-core, which is Rust. The spike
measured no launch-time or memory cost from linking a Rust library.

## Decision

- **`beret-core`**: pure, no I/O, no clocks: identity matching, layout planning and its
  inverse, and the fit calculation. Property-tested.
- **`beret-store`**: the saved data on kafkade-core's `kafkade-store` (pinned by release
  tag), SQLCipher-encrypted with a key from kafkade-core; never opens without a key.
  Kept out of `beret-core`.
- **`beret-ffi`**: UniFFI 0.33 exports of both; **`BeretKit`**: a Swift package that wraps
  the bindings behind one serial actor
  ([contract](../../specs/001-v1-in-reach/contracts/core-api.md)).
- **Boundary rules**: called off the main thread; never on hot paths (AX events,
  pointer, panel animation), only when the item set, widths, or layout change; panics
  unwind into errors (`panic = "unwind"`), never across the boundary.
- Accessibility, CGEvent, `NSStatusItem`, the panel, and the mover stay in Swift.

## Consequences

- A UniFFI build step and an xcframework, as in cork and rook.
- The planner and identity logic are tested on Linux in CI without a Mac.
- Profiles and rules (v1.1, v2) extend the core, not the Swift layer.

## Alternatives considered

Swift only (loses isolated property tests for the riskiest logic, and still needs Rust
for kafkade-core storage); the store inside the core (breaks purity); a GPUI app in Rust
(no status items, no Liquid Glass; see [concept](../concept.md#gpui-not-for-this-app-studied-2026-12-26)).
