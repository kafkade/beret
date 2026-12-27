//! Records shared by the core's functions (specs/001-v1-in-reach/data-model.md).

/// How an item is recognised within its app (data-model.md `ItemIdentity.key`).
#[derive(Debug, Clone, PartialEq, Eq, Hash, PartialOrd, Ord)]
pub enum IdentityKey {
    /// The item's own, unique `AXIdentifier`.
    Ax(String),
    /// 0-based position among the app's items, counted right to left.
    Ordinal(u32),
}

/// What lets beret recognise an item again (data-model.md `ItemIdentity`). Titles
/// and descriptions are never part of it.
#[derive(Debug, Clone, PartialEq, Eq, Hash, PartialOrd, Ord)]
pub struct ItemIdentity {
    pub bundle_id: String,
    pub key: IdentityKey,
}

/// Shown or Hidden (data-model.md `Section`).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum Section {
    Shown,
    Hidden,
}

/// One item in the bar now, as the planner sees it.
#[derive(Debug, Clone, PartialEq)]
pub struct LiveItem {
    pub identity: ItemIdentity,
    pub width: f64,
    pub x: f64,
    pub fixed: bool,
    pub is_beret: bool,
}

/// The bar, right to left, and where beret's divider is.
#[derive(Debug, Clone, PartialEq)]
pub struct BarSnapshot {
    pub items: Vec<LiveItem>,
    pub divider_x: f64,
}

/// The person's choice (data-model.md `Layout`).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Layout {
    pub schema_version: u32,
    pub shown: Vec<ItemIdentity>,
    pub hidden: Vec<ItemIdentity>,
}

/// Where a move drops an item (data-model.md `Move.target`).
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum MoveTarget {
    RightOf(ItemIdentity),
    LeftOfDivider,
    RightOfDivider,
}

/// One Cmd-drag (data-model.md `Move`).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Move {
    pub item: ItemIdentity,
    pub target: MoveTarget,
}

/// A saved identity against the live bar (data-model.md `IdentityMatch`). Indexes
/// refer to the live identities passed to `match_identities`.
#[derive(Debug, Clone, PartialEq, Eq)]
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

/// What the core can reject. Messages name no item titles.
#[derive(Debug, Clone, PartialEq, Eq, thiserror::Error)]
pub enum CoreError {
    #[error("layout schema version {version} isn't supported")]
    UnsupportedSchemaVersion { version: u32 },
    #[error("an item appears more than once in the layout")]
    DuplicateItem { item: ItemIdentity },
}
