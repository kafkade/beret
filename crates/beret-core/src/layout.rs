//! Layout validation (data-model.md `Layout`).

use std::collections::HashSet;

use crate::model::{CoreError, Layout};

/// The layout schema this build reads and writes. Independent of the app version.
pub const CURRENT_SCHEMA_VERSION: u32 = 1;

/// Rejects unknown schema versions and any identity listed more than once across
/// Shown and Hidden.
pub fn validate_layout(layout: &Layout) -> Result<(), CoreError> {
    if layout.schema_version != CURRENT_SCHEMA_VERSION {
        return Err(CoreError::UnsupportedSchemaVersion {
            version: layout.schema_version,
        });
    }
    let mut seen = HashSet::new();
    for item in layout.shown.iter().chain(&layout.hidden) {
        if !seen.insert(item) {
            return Err(CoreError::DuplicateItem { item: item.clone() });
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::model::{IdentityKey, ItemIdentity};

    fn item(bundle: &str, n: u32) -> ItemIdentity {
        ItemIdentity {
            bundle_id: bundle.to_owned(),
            key: IdentityKey::Ordinal(n),
        }
    }

    #[test]
    fn accepts_a_valid_layout() {
        let layout = Layout {
            schema_version: 1,
            shown: vec![item("com.example.a", 0)],
            hidden: vec![item("com.example.a", 1)],
        };
        assert_eq!(validate_layout(&layout), Ok(()));
    }

    #[test]
    fn rejects_an_item_in_both_sections() {
        let layout = Layout {
            schema_version: 1,
            shown: vec![item("com.example.a", 0)],
            hidden: vec![item("com.example.a", 0)],
        };
        assert_eq!(
            validate_layout(&layout),
            Err(CoreError::DuplicateItem {
                item: item("com.example.a", 0)
            })
        );
    }

    #[test]
    fn rejects_an_unknown_schema_version() {
        let layout = Layout {
            schema_version: 2,
            shown: vec![],
            hidden: vec![],
        };
        assert_eq!(
            validate_layout(&layout),
            Err(CoreError::UnsupportedSchemaVersion { version: 2 })
        );
    }
}
