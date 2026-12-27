//! Property tests for item identity (spec 001, FR-006; tasks T011–T012).

use beret_core::{IdentityKey, Match, RawItem, assign_identities, match_identities};
use proptest::prelude::*;

fn raw_item() -> impl Strategy<Value = RawItem> {
    (0u8..4, prop::option::of(0u8..3)).prop_map(|(app, ax)| RawItem {
        bundle_id: format!("com.example.app{app}"),
        ax_identifier: ax.map(|n| format!("id{n}")),
    })
}

fn bar() -> impl Strategy<Value = Vec<RawItem>> {
    prop::collection::vec(raw_item(), 0..16)
}

proptest! {
    /// The same bar after every app relaunches gives the same identities, all matched.
    #[test]
    fn a_relaunch_matches_every_item(items in bar()) {
        let saved = assign_identities(&items);
        let live = assign_identities(&items);
        for m in match_identities(&saved, &live) {
            prop_assert!(matches!(m, Match::Matched { .. }), "{m:?}");
        }
    }

    /// Identities are unique within a bar.
    #[test]
    fn identities_are_unique(items in bar()) {
        let identities = assign_identities(&items);
        let mut sorted = identities.clone();
        sorted.sort();
        sorted.dedup();
        prop_assert_eq!(sorted.len(), identities.len());
    }

    /// Moving other apps' items around never changes an app's identities.
    #[test]
    fn other_apps_order_does_not_change_identity(items in bar(), seed in any::<u64>()) {
        let before = assign_identities(&items);
        let mut shuffled: Vec<(usize, RawItem)> = items.iter().cloned().enumerate().collect();
        // A stable sort by a key derived only from the app keeps each app's own order.
        shuffled.sort_by_key(|(_, item)| {
            let app = u64::from(*item.bundle_id.as_bytes().last().unwrap_or(&0));
            seed.rotate_left(app as u32) ^ app
        });
        let reordered: Vec<RawItem> = shuffled.iter().map(|(_, item)| item.clone()).collect();
        let after = assign_identities(&reordered);
        for (position, (original, _)) in shuffled.iter().enumerate() {
            prop_assert_eq!(&after[position], &before[*original]);
        }
    }

    /// Whatever changed, no live item is matched to two saved identities, and every
    /// live item is accounted for exactly once.
    #[test]
    fn matching_never_double_assigns(saved_items in bar(), live_items in bar()) {
        let saved = assign_identities(&saved_items);
        let live = assign_identities(&live_items);
        let mut accounted = vec![0u32; live.len()];
        for m in match_identities(&saved, &live) {
            match m {
                Match::Matched { live, .. } | Match::New { live } => accounted[live as usize] += 1,
                Match::Ambiguous { candidates, .. } => {
                    for c in candidates { accounted[c as usize] = accounted[c as usize].max(1); }
                }
                Match::Missing { .. } => {}
            }
        }
        prop_assert!(accounted.iter().all(|&n| n == 1), "{accounted:?}");
    }

    /// An `Ax` key never matches a different identifier.
    #[test]
    fn ax_keys_match_only_themselves(items in bar()) {
        let saved = assign_identities(&items);
        let live = assign_identities(&items);
        for m in match_identities(&saved, &live) {
            if let Match::Matched { saved, live: index } = m
                && let IdentityKey::Ax(_) = saved.key
            {
                prop_assert_eq!(&live[index as usize], &saved);
            }
        }
    }
}
