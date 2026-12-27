# Data model: v1: in reach

Entities from [spec 001](spec.md#key-entities-include-if-feature-involves-data), with
fields, rules and state. Live entities exist only in memory; persisted ones are stored
only by the encrypted store ([research R14](research.md#r14-encrypted-storage-before-kafkade-cores-encrypted-storage-d4)).
Types named here are logical; the Rust and Swift shapes are in [contracts/](contracts/).

## ItemIdentity (persisted)

What lets beret recognise an item again.

| Field | Type | Rule |
| --- | --- | --- |
| `bundle_id` | string | Owning app's bundle identifier; for Apple items, the owning process's (`com.apple.MenuBarAgent`, `com.apple.systemuiserver`) |
| `key` | enum | `ax(identifier)` when the item carries an `AXIdentifier`; `ordinal(n)` otherwise, its 0-based position among that app's items, counted right to left |

- Equality is `(bundle_id, key)`. Titles and descriptions are never part of identity
  (they change, and can be personal).
- `ordinal` keys are re-matched when an app gains or loses an item: the core prefers an
  `ax` match, then keeps ordinals stable by position; ambiguous cases are reported, not
  guessed (see `IdentityMatch`).

## MenuBarItem (live)

One icon in the bar now.

| Field | Type | Rule |
| --- | --- | --- |
| `identity` | ItemIdentity | |
| `pid` | int | Owning process |
| `frame` | rect | Screen coordinates, from AX |
| `state` | ItemState | See below |
| `label` | string | App name plus title or description when present; shown in UI only, never logged |
| `actions` | set | `press`, `show_menu`; what activation can use |
| `is_beret` | bool | beret's own divider or item; never moved by plans |

### ItemState

`visible` · `hidden` (left of the divider, by beret) · `overflowed` (Shown but didn't fit,
in the native overflow) · `fixed` (macOS won't move it: Clock, Control Center,
live-activity pills, the camera and microphone indicators).

Transitions happen only through a rescan; beret never sets state directly:

```text
visible ──(divider grows / Cmd-drag left of divider)──▶ hidden
hidden  ──(Cmd-drag right of divider)──────────────────▶ visible | overflowed
visible ──(free width shrinks)─────────────────────────▶ overflowed
overflowed ──(free width grows)────────────────────────▶ visible
any ──(owning app quits)───────────────────────────────▶ (gone; identity kept in Layout)
```

`fixed` never changes; fixed items can't be planned.

## Section

`shown` · `hidden`. (Always Hidden is v1.1.)

## Layout (persisted)

The person's choice.

| Field | Type | Rule |
| --- | --- | --- |
| `schema_version` | int | Starts at 1; independent of the app version |
| `shown` | [ItemIdentity] | Right-to-left order, as macOS lays out the status area |
| `hidden` | [ItemIdentity] | Right-to-left order |
| `updated_at` | timestamp | |

- An identity appears at most once across both lists.
- Fixed items and beret's own items never appear.
- Identities not currently in the bar are kept (the app may relaunch) and skipped by
  plans.
- New items not in the layout are left where macOS put them and shown as new in the
  editor.

## Plan (live; the last applied one is persisted as `LastChange`)

The moves that turn the current bar into a layout, and their inverse.

| Field | Type | Rule |
| --- | --- | --- |
| `moves` | [Move] | Ordered; empty when the bar already matches |
| `undo` | [Move] | Applied in order, restores the bar the plan started from |
| `based_on` | [ItemIdentity with section] | The bar the plan was made against; Swift re-reads the bar and re-plans if it differs |

### Move

| Field | Type | Rule |
| --- | --- | --- |
| `item` | ItemIdentity | Never fixed, never beret's |
| `target` | enum | `right_of(ItemIdentity)` · `left_of_divider` · `right_of_divider` |

- Every target is inside the bar (FR-019).
- The planner returns the fewest moves for the tested cases; property: applying `moves`
  to `based_on` gives the layout, and `undo` after `moves` gives `based_on`.

## LastChange (persisted)

The last applied plan's `undo` moves and the layout before it (FR-023: one level of
undo). Replaced on every apply; cleared by Reset.

## OriginalOrder (persisted)

The bar as it was before beret's first change: every non-fixed item's identity in
order, with its section (all `shown` unless macOS had already overflowed it). Recorded
once, before the first plan is applied; Reset restores it and shows every item (FR-024).

## DisplayGeometry (live)

| Field | Type | Rule |
| --- | --- | --- |
| `display_id` | int | `CGDirectDisplayID` |
| `menu_bar_rect` | rect | |
| `notch_rect` | rect or none | From the auxiliary areas; none on notchless displays |
| `status_area_width` | float | Free width right of the notch (or of the app menus) |

Recomputed on screen-parameter changes only.

## IdentityMatch (live, core output)

Saved identities against live items: `matched(saved, live)`, `missing(saved)`,
`new(live)`, `ambiguous(saved, [live])`. Ambiguous items are left in place and shown in
the editor for the person to place.

## Settings (persisted)

| Field | Type | Default |
| --- | --- | --- |
| `hotkey` | key code + modifiers | Suggested at setup and confirmed (D3) |
| `launch_at_login` | bool | false until chosen at setup |
| `secondary_click_opt_in` | bool | false (FR-012) |

## AppState (live)

beret's own state; hiding and moving happen only in `ready` and `applying`.

```text
untrusted ──(permission granted)──▶ self_check
self_check ──(tree as expected)──▶ ready
self_check ──(unexpected tree)──▶ safe_mode      (nothing hidden or moved; notice once)
ready ──(Apply / Undo / Reset / Restore layout)──▶ applying ──(done | aborted)──▶ ready
ready | applying ──(permission lost)──▶ untrusted (divider collapsed first)
any ──(quit / crash)──▶ (macOS removes beret's items: everything visible)
```

## Storage schema, version 1 (beret-store)

One SQLCipher database in `~/Library/Application Support/com.kafkade.beret/`, migrated
by kafkade-store's runner. Logical tables: `layout_item` (section, position, bundle_id,
key kind, key value), `original_order_item` (position, bundle_id, key, section),
`last_change` (serialised undo moves and previous layout), `settings` (key, value).
Nothing else: no titles, no frames, no images (FR-032).
