//! UniFFI exports of `beret-core` for the `BeretKit` Swift package
//! (specs/001-v1-in-reach/contracts/core-api.md).
//!
//! `beret-core` doesn't depend on UniFFI, so this crate mirrors its records and
//! converts at the boundary. Every export returns `Result<_, BeretError>`: UniFFI's
//! Swift bindings report a panic as a thrown error only for fallible exports.

uniffi::setup_scaffolding!();

/// Errors that cross into Swift. Messages never carry item titles.
#[derive(Debug, Clone, PartialEq, Eq, thiserror::Error, uniffi::Error)]
pub enum BeretError {
    #[error("invalid layout: {reason}")]
    InvalidLayout { reason: String },
}

impl From<beret_core::CoreError> for BeretError {
    fn from(error: beret_core::CoreError) -> Self {
        BeretError::InvalidLayout {
            reason: error.to_string(),
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, uniffi::Enum)]
pub enum IdentityKey {
    Ax { identifier: String },
    Ordinal { position: u32 },
}

#[derive(Debug, Clone, PartialEq, Eq, uniffi::Record)]
pub struct ItemIdentity {
    pub bundle_id: String,
    pub key: IdentityKey,
}

#[derive(Debug, Clone, PartialEq, Eq, uniffi::Record)]
pub struct RawItem {
    pub bundle_id: String,
    pub ax_identifier: Option<String>,
}

#[derive(Debug, Clone, PartialEq, Eq, uniffi::Record)]
pub struct Layout {
    pub schema_version: u32,
    pub shown: Vec<ItemIdentity>,
    pub hidden: Vec<ItemIdentity>,
}

#[derive(Debug, Clone, PartialEq, Eq, uniffi::Enum)]
pub enum Match {
    Matched {
        saved: ItemIdentity,
        live: u32,
    },
    Missing {
        saved: ItemIdentity,
    },
    New {
        live: u32,
    },
    Ambiguous {
        saved: ItemIdentity,
        candidates: Vec<u32>,
    },
}

impl From<beret_core::ItemIdentity> for ItemIdentity {
    fn from(identity: beret_core::ItemIdentity) -> Self {
        let key = match identity.key {
            beret_core::IdentityKey::Ax(identifier) => IdentityKey::Ax { identifier },
            beret_core::IdentityKey::Ordinal(position) => IdentityKey::Ordinal { position },
        };
        ItemIdentity {
            bundle_id: identity.bundle_id,
            key,
        }
    }
}

impl From<ItemIdentity> for beret_core::ItemIdentity {
    fn from(identity: ItemIdentity) -> Self {
        let key = match identity.key {
            IdentityKey::Ax { identifier } => beret_core::IdentityKey::Ax(identifier),
            IdentityKey::Ordinal { position } => beret_core::IdentityKey::Ordinal(position),
        };
        beret_core::ItemIdentity {
            bundle_id: identity.bundle_id,
            key,
        }
    }
}

impl From<Layout> for beret_core::Layout {
    fn from(layout: Layout) -> Self {
        beret_core::Layout {
            schema_version: layout.schema_version,
            shown: layout.shown.into_iter().map(Into::into).collect(),
            hidden: layout.hidden.into_iter().map(Into::into).collect(),
        }
    }
}

impl From<beret_core::Match> for Match {
    fn from(m: beret_core::Match) -> Self {
        match m {
            beret_core::Match::Matched { saved, live } => Match::Matched {
                saved: saved.into(),
                live,
            },
            beret_core::Match::Missing { saved } => Match::Missing {
                saved: saved.into(),
            },
            beret_core::Match::New { live } => Match::New { live },
            beret_core::Match::Ambiguous { saved, candidates } => Match::Ambiguous {
                saved: saved.into(),
                candidates,
            },
        }
    }
}

/// The `beret-core` version.
#[uniffi::export]
pub fn core_version() -> Result<String, BeretError> {
    Ok(beret_core::version().to_owned())
}

/// The layout schema version this build reads and writes.
#[uniffi::export]
pub fn current_schema_version() -> Result<u32, BeretError> {
    Ok(beret_core::CURRENT_SCHEMA_VERSION)
}

/// Rejects unknown schema versions and duplicate items.
#[uniffi::export]
pub fn validate_layout(layout: Layout) -> Result<(), BeretError> {
    Ok(beret_core::validate_layout(&layout.into())?)
}

/// Gives each item, passed right to left, an identity.
#[uniffi::export]
pub fn assign_identities(items: Vec<RawItem>) -> Result<Vec<ItemIdentity>, BeretError> {
    let items: Vec<beret_core::RawItem> = items
        .into_iter()
        .map(|item| beret_core::RawItem {
            bundle_id: item.bundle_id,
            ax_identifier: item.ax_identifier,
        })
        .collect();
    Ok(beret_core::assign_identities(&items)
        .into_iter()
        .map(Into::into)
        .collect())
}

/// Matches saved identities to the live bar's identities.
#[uniffi::export]
pub fn match_identities(
    saved: Vec<ItemIdentity>,
    live: Vec<ItemIdentity>,
) -> Result<Vec<Match>, BeretError> {
    let saved: Vec<_> = saved.into_iter().map(Into::into).collect();
    let live: Vec<_> = live.into_iter().map(Into::into).collect();
    Ok(beret_core::match_identities(&saved, &live)
        .into_iter()
        .map(Into::into)
        .collect())
}

/// Test-only: always returns `BeretError::InvalidLayout { reason: "probe" }`.
#[cfg(feature = "probes")]
#[uniffi::export]
pub fn probe_error() -> Result<(), BeretError> {
    Err(BeretError::InvalidLayout {
        reason: "probe".to_owned(),
    })
}

/// Test-only: always panics, to prove a panic reaches Swift as an error.
#[cfg(feature = "probes")]
#[uniffi::export]
pub fn probe_panic() -> Result<(), BeretError> {
    panic!("probe panic")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn identities_round_trip_through_the_mirror() {
        let identity = ItemIdentity {
            bundle_id: "com.example.a".to_owned(),
            key: IdentityKey::Ax {
                identifier: "x".to_owned(),
            },
        };
        let core: beret_core::ItemIdentity = identity.clone().into();
        assert_eq!(ItemIdentity::from(core), identity);
    }

    #[test]
    fn core_errors_become_invalid_layout() {
        let layout = Layout {
            schema_version: 9,
            shown: vec![],
            hidden: vec![],
        };
        assert!(matches!(
            validate_layout(layout),
            Err(BeretError::InvalidLayout { .. })
        ));
    }
}
