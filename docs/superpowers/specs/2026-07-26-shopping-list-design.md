# Shopping list redesign — design

Date: 2026-07-26
Branch: `feature/shopping-list`, cut from `feature/tab-bar`
Base: `b160f2b`

Cut from `feature/tab-bar` rather than `main` because the shopping list is now
one of the four bottom-bar tabs; building it on `main` would mean writing against
a navigation structure that no longer exists.

## Problem

`ShoppingListView` was recovered from session transcripts earlier today and is
functional but thin: one flat list, no grouping, no way to create a second list,
and manual entry hidden behind a sheet.

The integration with the rest of the app already exists but is heavy-handed.
Swiping a pantry item left ("ate it") or right ("had to toss") calls
`promptDelete`, which raises a blocking three-button alert asking whether to add
the item to the shopping list — on *every* swipe. Quantity is hardcoded to 1.

## Goals

- Multiple named lists.
- Manual entry that supports adding several items quickly.
- The swipe-to-log moment offers the shopping list without interrupting it.
- A look consistent with the rest of the app.

## Non-goals

- No sharing or collaboration on lists beyond whatever CloudKit sync already
  gives the store.
- No store/aisle ordering, price tracking, or quantity units beyond the existing
  integer count.
- No changes to what swiping *logs* — `ConsumptionLog` behaviour is untouched.

## Data model

New model:

```
ShoppingList
  id: UUID
  name: String
  sortIndex: Int
  isDefault: Bool
  createdDate: Date
  items: [ShoppingListItem]?   cascade delete, inverse of ShoppingListItem.list
```

`ShoppingListItem` gains two fields on top of its current
`id, name, quantity, isChecked, addedDate`:

```
  list: ShoppingList?          optional, inverse of ShoppingList.items
  category: String = ""        for grouping; inherited when added from a pantry item
```

Both shapes are constrained by CloudKit: relationships must be optional and
every attribute must carry a default. `list` is therefore optional on the item
side and `items` optional on the list side.

This is schema **V4**. The existing `PantryMigrationPlan` already chains V1→V2→V3
with `MigrationStage.lightweight`, and V4 follows the same form — the new model
is additive and the two new item fields have defaults.

`ShoppingList` must also be added to `PantryShared.schema` in `Pantry/Theme.swift`,
which is the single schema both the app (`makeModelContainer`) and the widget
(`makeWidgetModelContainer`) consume. `PantryShare` does not touch SwiftData — it
only writes a PDF into the app group — so the share extension needs no change.

### Adopting existing items

Every `ShoppingListItem` currently in the store has `list == nil`. A lightweight
migration cannot assign relationships, so adoption happens in app code: on first
launch after the upgrade, if no `ShoppingList` exists, create one named from
`S.shoppingListDefaultName`, mark it `isDefault`, and assign every item with
`list == nil` to it. This runs once and is idempotent — it is safe to call on
every launch because it no-ops when a default list already exists.

Orphan adoption is deliberately not conditional on a stored "did migrate" flag.
Checking for the absence of lists is self-describing and cannot drift out of sync
with the actual store.

## Files

| File | Change |
| --- | --- |
| `Pantry/Models/ShoppingList.swift` | Create — the model plus `ensureDefaultList(in:)` |
| `Pantry/Models/ShoppingListItem.swift` | Modify — add `list` and `category` |
| `Pantry/Models/PantryMigrationPlan.swift` | Modify — add `PantrySchemaV4` and its stage |
| `Pantry/Theme.swift` | Modify — register `ShoppingList` in `PantryShared.schema` |
| `Pantry/Views/ShoppingListView.swift` | Rewrite |
| `Pantry/Views/PantryToast.swift` | Create — reusable toast overlay modifier |
| `Pantry/Views/HomeView.swift` | Modify — replace the alert with the toast |
| `Pantry/Localization/Strings.swift` | Modify — new keys |
| `Pantry.xcodeproj/project.pbxproj` | Modify — register the two new files |

## The list screen

**Header.** A pill matching `HomeView.floatingHeaderPill` — same
`.ultraThinMaterial`, 22pt corners, hairline white border. Shows the active
list's name, a "4 of 7" count, and a thin amber progress bar. The bar reflects
checked over total and is hidden when the list is empty.

**Chip row.** A horizontally scrolling row of capsules directly under the header,
one per list ordered by `sortIndex`. The active chip is filled
`Color.pantryAccent` with `pantryOnAccent` text; inactive chips are
`.ultraThinMaterial` with a hairline border — the same treatment the day chips
and filter chips already use. A trailing `+` chip creates a list via an alert
with a text field. Long-pressing a chip opens a context menu: rename, set as
default, delete. Deleting a list cascades its items.

Two rules govern deletion, stated explicitly because "can't delete the default"
is ambiguous: the last remaining list can never be deleted, so there is always
somewhere for a toast to add to; and deleting a list that happens to be the
default promotes the lowest remaining `sortIndex` to default in the same
transaction.

**Items.** Grouped by `category` with small uppercase section headers, but only
when the list contains more than one distinct category — a single-category list
renders flat rather than growing one pointless header. Within a group, unchecked
items sort by `addedDate`.

Each row is a rounded surface with a tappable circle on the left
(`circle` / `circle.badge.checkmark` filled amber), the name, and a quantity
badge shown only when quantity is greater than 1. Tapping the circle toggles
`isChecked`. Swiping a row deletes it.

**Checked items** collapse into a "Checked · N" section at the bottom, struck
through and dimmed. A header button clears them.

**Manual add.** A dashed "Add item" row at the end of the list. Tapping expands
it into a text field with a quantity stepper; submitting commits the item and
keeps focus so several can be entered in sequence. Empty submissions do nothing.

## The swipe moment

`promptDelete`'s blocking alert is removed. The new sequence:

1. The swipe commits immediately — `ConsumptionLog` written, `PantryItem`
   deleted, row animates out. Nothing blocks.
2. A toast slides up above the bottom bar: the logged item's name, an
   **Add to list** button, and **Undo**. It auto-dismisses after 4 seconds.
3. **Add to list** inserts a `ShoppingListItem` into the default list with
   quantity 1, inheriting the pantry item's `category`. The toast's label then
   names the destination — "Added to Weekly shop" — so the destination is never
   ambiguous.

**Undo semantics.** SwiftData deletes cannot be rolled back, so Undo re-creates
the `PantryItem` from values captured before the delete and removes the
`ConsumptionLog` that was written. This is functionally an undo; the restored
item carries a new `id`. The alternative — deferring the delete until the toast
expires — was rejected because a pending-delete row fights the `@Query` that
drives the list.

`PantryToast` is a `ViewModifier` taking a message, an optional primary action,
an optional undo action, and a binding for presentation. It owns its own
dismissal timer so callers do not manage timing.

## Verification

There is no test target in this project, so verification is a build plus a
launch, and the user exercises functionality. Specifically:

1. Build succeeds; app launches with no crash and no CoreData errors.
2. **Migration is the risk to watch.** Launch against a store that already holds
   shopping items and confirm they appear, adopted into the default list, rather
   than vanishing.
3. Creating, renaming, switching and deleting lists.
4. Manual add, including several in a row.
5. Swipe a pantry item; confirm no alert appears, the toast shows, Add to list
   places the item in the default list, and Undo restores the pantry item.

## Risks

- **CloudKit schema change.** Adding a model and a relationship changes the
  schema the app and widget share. Development containers auto-create records,
  but the archived TestFlight build runs the old schema. This needs a deliberate
  CloudKit schema deployment before any build carrying V4 reaches existing users.
- **Orphan adoption.** If it fails or is skipped, existing shopping items become
  unreachable — they would exist with `list == nil` and no view queries them.
  Verification step 2 exists specifically for this.
- **Widget build.** `ShoppingList` entering the shared schema means the widget
  target must still compile and its container still open. The widget does not
  read shopping items, but a schema mismatch would fail at container creation.
