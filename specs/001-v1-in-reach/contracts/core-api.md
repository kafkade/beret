# Contract: the Rust core and store, through UniFFI

`beret-ffi` exports this surface to `BeretKit`. Shapes are UniFFI records and enums;
names are indicative and may change in implementation only with a matching update here.
Types come from the [data model](../data-model.md).

## Rules

- `beret-core` is pure: no I/O, no clocks, no randomness; same input, same output.
- Every exported function returns `Result<_, BeretError>`; panics unwind and UniFFI turns
  them into `BeretError::Internal`, never a crash.
- Swift calls these only from `BeretKit`'s single serial actor, off the main thread, and
  only when the item set, widths, or layout change; never per AX event, pointer event,
  or animation frame.

## Records

```text
record ItemIdentity  { bundle_id: string, key: IdentityKey }
enum   IdentityKey   { Ax(string), Ordinal(u32) }
enum   Section       { Shown, Hidden }
record LiveItem      { identity: ItemIdentity, width: f64, x: f64, fixed: bool, is_beret: bool }
record BarSnapshot   { items: [LiveItem], divider_x: f64 }        // right-to-left
record Layout        { schema_version: u32, shown: [ItemIdentity], hidden: [ItemIdentity] }
enum   MoveTarget    { RightOf(ItemIdentity), LeftOfDivider, RightOfDivider }
record Move          { item: ItemIdentity, target: MoveTarget }
record Plan          { moves: [Move], undo: [Move] }
record Fit           { fits: bool, overflowing: [ItemIdentity] }
enum   Match         { Matched(ItemIdentity, u32), Missing(ItemIdentity), New(u32), Ambiguous(ItemIdentity, [u32]) }
enum   BeretError    { InvalidLayout(string), UnplannableItem(ItemIdentity), Store(string), Internal(string) }
```

`u32` in `Match` indexes `BarSnapshot.items`.

## beret-core

| Function | Input | Output | Guarantees |
| --- | --- | --- | --- |
| `match_identities` | saved `[ItemIdentity]`, `BarSnapshot` | `[Match]` | `ax` keys before ordinals; never two saved identities matched to one item |
| `assign_identities` | per-app raw items (bundle id, optional AX identifier, order) | `[ItemIdentity]` | Deterministic; ordinals counted right to left within each app |
| `plan_layout` | `BarSnapshot`, `Layout` | `Plan` | Fixed and beret items never moved; every target inside the bar; `undo` restores the snapshot; missing items skipped |
| `fit` | `BarSnapshot`, `Layout`, `status_area_width: f64` | `Fit` | Overflowing items listed leftmost first |
| `validate_layout` | `Layout` | `()` | Rejects duplicates and unknown schema versions |

## beret-store

Available only when kafkade-core provides the key ([research R14](../research.md#r14-encrypted-storage-before-kafkade-cores-encrypted-storage-d4)).

| Function | Input | Output | Guarantees |
| --- | --- | --- | --- |
| `Store.open` | path, key bytes | `Store` | Refuses to open or create without a key; migrates to schema 1 with kafkade-store's runner; never writes plaintext |
| `load_layout` / `save_layout` | — / `Layout` | `Layout?` / `()` | Atomic replace |
| `load_original_order` / `record_original_order` | — / `[ItemIdentity, Section]` | | Recorded once; a second record is ignored until `reset` |
| `load_last_change` / `save_last_change` | — / `Plan`, previous `Layout` | | One level |
| `load_settings` / `save_settings` | — / Settings | | |
| `reset` | — | `()` | Clears layout, last change and original order; keeps settings |

A database that can't be opened or migrated returns `BeretError::Store`; the app then
shows everything and tells the person once (FR-027's safe mode for data).
