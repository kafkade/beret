//! beret's pure logic: item identity, layout validation, and (later) layout
//! planning and fit. No I/O, no clocks, no randomness: the same input always gives
//! the same output (ADR 0002).
//!
//! Item order is always right to left, the way macOS lays out the status area.

mod identity;
mod layout;
mod model;

pub use identity::{RawItem, assign_identities, match_identities};
pub use layout::{CURRENT_SCHEMA_VERSION, validate_layout};
pub use model::{
    BarSnapshot, CoreError, IdentityKey, ItemIdentity, Layout, LiveItem, Match, Move, MoveTarget,
    Section,
};

/// The `beret-core` version.
pub fn version() -> &'static str {
    env!("CARGO_PKG_VERSION")
}
