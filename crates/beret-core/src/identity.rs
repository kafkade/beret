//! Item identity across relaunches (data-model.md `ItemIdentity`, `IdentityMatch`).

use std::collections::{BTreeMap, HashMap, HashSet};

use crate::model::{IdentityKey, ItemIdentity, Match};

/// One item as read from the bar, before it has an identity. Items are passed right
/// to left. There is deliberately no title: titles change and can be personal.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RawItem {
    pub bundle_id: String,
    pub ax_identifier: Option<String>,
}

/// Gives each item an identity. An `AXIdentifier` is used when it is non-empty and
/// unique within the app; otherwise the item's 0-based position among that app's
/// items, counted right to left. Deterministic: the same bar gives the same
/// identities.
pub fn assign_identities(items: &[RawItem]) -> Vec<ItemIdentity> {
    let mut ax_counts: HashMap<(&str, &str), usize> = HashMap::new();
    for item in items {
        if let Some(ax) = usable_ax(item) {
            *ax_counts.entry((&item.bundle_id, ax)).or_default() += 1;
        }
    }
    let mut ordinals: HashMap<&str, u32> = HashMap::new();
    items
        .iter()
        .map(|item| {
            let ordinal = ordinals.entry(&item.bundle_id).or_default();
            let position = *ordinal;
            *ordinal += 1;
            let key = match usable_ax(item) {
                Some(ax) if ax_counts[&(item.bundle_id.as_str(), ax)] == 1 => {
                    IdentityKey::Ax(ax.to_owned())
                }
                _ => IdentityKey::Ordinal(position),
            };
            ItemIdentity {
                bundle_id: item.bundle_id.clone(),
                key,
            }
        })
        .collect()
}

fn usable_ax(item: &RawItem) -> Option<&str> {
    item.ax_identifier.as_deref().filter(|ax| !ax.is_empty())
}

/// Matches saved identities to the live bar. `Ax` keys match exactly. `Ordinal`
/// keys match exactly only while the app has as many ordinal-keyed items as were
/// saved; when the count changed, beret can't tell which item is which, so those
/// saved items are `Ambiguous` with every candidate rather than guessed. Live items
/// that are neither matched nor candidates are `New`. A live item is never matched
/// to two saved identities.
pub fn match_identities(saved: &[ItemIdentity], live: &[ItemIdentity]) -> Vec<Match> {
    let live_index: HashMap<&ItemIdentity, u32> = live
        .iter()
        .enumerate()
        .map(|(index, identity)| (identity, index as u32))
        .collect();

    let mut live_ordinals: BTreeMap<&str, Vec<u32>> = BTreeMap::new();
    for (index, identity) in live.iter().enumerate() {
        if matches!(identity.key, IdentityKey::Ordinal(_)) {
            live_ordinals
                .entry(&identity.bundle_id)
                .or_default()
                .push(index as u32);
        }
    }
    let mut saved_ordinals: HashMap<&str, usize> = HashMap::new();
    let mut unique_saved = HashSet::new();
    for identity in saved {
        if unique_saved.insert(identity) && matches!(identity.key, IdentityKey::Ordinal(_)) {
            *saved_ordinals.entry(&identity.bundle_id).or_default() += 1;
        }
    }

    let mut used = HashSet::new();
    let mut results = Vec::with_capacity(saved.len());
    let mut seen_saved = HashSet::new();
    for identity in saved {
        if !seen_saved.insert(identity) {
            continue;
        }
        let candidates = match identity.key {
            IdentityKey::Ordinal(_) => live_ordinals.get(identity.bundle_id.as_str()),
            IdentityKey::Ax(_) => None,
        };
        let ambiguous = candidates.is_some_and(|candidates| {
            candidates.len() != saved_ordinals[identity.bundle_id.as_str()]
        });
        if ambiguous {
            let candidates = candidates.cloned().unwrap_or_default();
            used.extend(candidates.iter().copied());
            results.push(Match::Ambiguous {
                saved: identity.clone(),
                candidates,
            });
            continue;
        }
        match live_index.get(identity) {
            Some(&index) if used.insert(index) => results.push(Match::Matched {
                saved: identity.clone(),
                live: index,
            }),
            _ => results.push(Match::Missing {
                saved: identity.clone(),
            }),
        }
    }
    for index in 0..live.len() as u32 {
        if !used.contains(&index) {
            results.push(Match::New { live: index });
        }
    }
    results
}

#[cfg(test)]
mod tests {
    use super::*;

    fn raw(bundle: &str, ax: Option<&str>) -> RawItem {
        RawItem {
            bundle_id: bundle.to_owned(),
            ax_identifier: ax.map(str::to_owned),
        }
    }

    #[test]
    fn ordinals_count_right_to_left_within_each_app() {
        let identities = assign_identities(&[
            raw("com.example.multi", None),
            raw("com.example.other", None),
            raw("com.example.multi", None),
        ]);
        assert_eq!(identities[0].key, IdentityKey::Ordinal(0));
        assert_eq!(identities[1].key, IdentityKey::Ordinal(0));
        assert_eq!(identities[2].key, IdentityKey::Ordinal(1));
    }

    #[test]
    fn unique_ax_identifiers_are_used_and_duplicates_fall_back_to_ordinals() {
        let identities = assign_identities(&[
            raw("com.example.a", Some("clock")),
            raw("com.example.a", Some("dup")),
            raw("com.example.a", Some("dup")),
            raw("com.example.a", Some("")),
        ]);
        assert_eq!(identities[0].key, IdentityKey::Ax("clock".to_owned()));
        assert_eq!(identities[1].key, IdentityKey::Ordinal(1));
        assert_eq!(identities[2].key, IdentityKey::Ordinal(2));
        assert_eq!(identities[3].key, IdentityKey::Ordinal(3));
    }

    #[test]
    fn a_new_sibling_makes_ordinal_items_ambiguous_not_mismatched() {
        let before = assign_identities(&[
            raw("com.example.multi", None),
            raw("com.example.multi", None),
        ]);
        let after = assign_identities(&[
            raw("com.example.multi", None),
            raw("com.example.multi", None),
            raw("com.example.multi", None),
        ]);
        let matches = match_identities(&before, &after);
        assert!(
            matches
                .iter()
                .all(|m| matches!(m, Match::Ambiguous { candidates, .. } if candidates.len() == 3))
        );
    }

    #[test]
    fn an_app_that_quit_leaves_its_items_missing() {
        let saved = assign_identities(&[
            raw("com.example.gone", None),
            raw("com.example.kept", Some("k")),
        ]);
        let live = assign_identities(&[raw("com.example.kept", Some("k"))]);
        let matches = match_identities(&saved, &live);
        assert_eq!(
            matches,
            vec![
                Match::Missing {
                    saved: saved[0].clone()
                },
                Match::Matched {
                    saved: saved[1].clone(),
                    live: 0
                },
            ]
        );
    }
}
