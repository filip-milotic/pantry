# Bottom tab bar system — design

Date: 2026-07-26
Branch: `feature/tab-bar`
Base: `c068d90`

## Problem

Navigation is split across two unrelated places. The bottom bar carries only two
tabs (Pantry, Recipes) in a glass pill next to the `+` FAB, while shopping list,
statistics, cleanup and settings are crammed into the HomeView header pill as
five small icons. The header is overloaded, the icons are unlabelled, and none of
them are in comfortable thumb reach.

Two smaller defects sit in the same code:

- `CustomTabBar.swift:61` hardcodes the active tab colour to iOS blue
  (`Color(red: 0, green: 0.478, blue: 1)`), which clashes with the amber accent
  used everywhere else.
- `RootView` has no `@Query` for pantry items, so anything presented at root
  level cannot see the item list. The original `RootView` had one — the archive's
  dSYM records a `RootView.allItems` query.

## Goals

- One thumb-reachable entry point for all navigation, in the bottom-left corner,
  mirroring the `+` button's weight on the right.
- Labelled destinations, so nothing depends on recognising a bare glyph.
- Clear the HomeView header down to the sort control alone.
- Preserve per-section state when switching between destinations.

## Non-goals

- The `+` FAB does not change — same position, size, and
  `accentGlassCircleBackground` treatment.
- No new visual language. The menu reuses the existing glass helpers.
- No changes to what any destination screen does internally.

## Design

### Destinations

Six menu entries in two groups, separated by a hairline divider.

| Entry | Kind | Presented as |
| --- | --- | --- |
| Pantry | Tab | `NavigationStack` root |
| Recipes | Tab | `NavigationStack` root |
| Shopping list | Tab | `NavigationStack` root |
| Statistics | Tab | `NavigationStack` root |
| Cleanup | Action | `fullScreenCover` from `RootView` |
| Settings | Action | `sheet` from `RootView` |

Tabs are places you dwell and keep their own scroll position and state. Cleanup
and settings are actions that complete and exit, so they are modal and keep no
state between presentations. The divider exists because a single undifferentiated
list of six mixed-kind entries reads as arbitrary.

### Components

Replace `Pantry/Views/CustomTabBar.swift` with `Pantry/Views/BottomBar.swift`
containing three types, each independently readable:

**`BottomBar`** — layout only. Places `NavMenuButton` bottom-left and the
existing `+` FAB bottom-right, with the same outer padding and safe-area
handling the current bar uses. Owns no navigation state; takes a
`Binding<PantryTab>` and two action closures.

**`NavMenuButton`** — the left button and its expansion. Owns one piece of
state: whether the menu is open. Renders the closed button (current tab's icon)
or the expanded stack plus scrim. Calls back with the chosen entry; it does not
itself know how any destination is presented.

**`NavMenuPill`** — one row. Icon, label, selected flag. No behaviour beyond
reporting taps.

`PantryTab` grows from `case pantry, recipes` to
`case pantry, recipes, shoppingList, statistics`. The two actions are not tab
cases — they are a separate `NavMenuAction` enum, so the type system prevents
"switch to the settings tab" from being expressible.

### Interaction

Closed, the button shows the active tab's icon, which doubles as the only
"you are here" indicator on screen.

Tapping it:

- Pills animate upward in a column with a ~40ms stagger between them, spring
  response 0.34, damping 0.8.
- The button's icon crossfades to `xmark`.
- A scrim (`Color.black.opacity(0.2)`) covers the content behind. Tapping the
  scrim or the button collapses the menu.

Selecting a pill collapses the menu, then switches tab or presents the action.
The active tab's pill renders in the accent fill so the open menu also shows
where you are.

Haptics: a selection tick on open and on pick, matching the existing
`UISelectionFeedbackGenerator` use in `HomeView`'s sort menu.

Six pills at a 44pt pitch put the top pill roughly 310pt above the bottom edge —
inside the upper third of an 874pt screen, still a comfortable reach.

### Visual

Reuse `glassCapsuleBackground()` and `accentGlassCircleBackground()`, currently
private to `CustomTabBar.swift`, so the new pieces match the `+` button rather
than introducing a second treatment. They move to `BottomBar.swift` unchanged.

Fix the hardcoded iOS blue: the active colour becomes `Color.pantryAccent`.

### Accessibility

- The closed button exposes `.isButton` and an `isExpanded` trait, with a label
  naming the current section.
- Each pill is individually labelled; the active one carries `.isSelected`.
- Under Reduce Motion the stagger becomes a plain crossfade with no vertical
  travel.
- All strings come from `S` — new keys needed for the menu's accessibility
  labels; the six entry labels already exist (`S.pantry`, `S.recipesTab`,
  `S.shoppingList`, `S.statistics`, `S.cleanup`, `S.settingsTitle`).

## Changes to existing files

**`Pantry/PantryApp.swift`** — `PantryTab` gains two cases. `RootView` switches
across four tabs, gains a `@Query` for pantry items to feed `CleanupView`, and
hosts the settings sheet and cleanup cover. `CustomTabBar` becomes `BottomBar`.

**`Pantry/Views/HomeView.swift`** — remove the cart, sparkles, chart and gear
buttons from the header pill, leaving the sort menu. Delete the
`showShoppingList`, `showCleanup`, `showSettings` and `isShowingStatistik` state
and their four presentations, plus the now-unused `cleanupItems` computed
property (it moves to `RootView`).

**`Pantry/Views/ShoppingListView.swift`, `Pantry/Views/StatisticsView.swift`** —
verify neither wraps itself in a `NavigationStack`. Both are currently presented
inside one, so as tab roots they would double-wrap. Add an
`embedInNavigationStack` flag only if a view actually needs it, following the
pattern already used by `AddItemView`.

**`Pantry.xcodeproj/project.pbxproj`** — register `BottomBar.swift`, unregister
`CustomTabBar.swift`. The main target uses explicit file references, not
synchronized folders, so this is a manual edit following the `CleanupView.swift`
entries as a template.

## Verification

On the iPhone 17 simulator:

1. All four tabs reachable from the menu; the correct screen appears for each.
2. State survives switching — scroll Pantry, switch to Recipes and back, the
   scroll position is retained.
3. The closed button's icon tracks the active tab.
4. Cleanup opens as a full-screen cover and receives a non-empty item list.
5. Settings opens as a sheet and dismisses.
6. Tapping the scrim collapses the menu without changing tab.
7. The HomeView header shows only the sort control.
8. With Reduce Motion enabled the menu still opens and is usable.

Build must succeed and the app must launch with no crash and no CoreData errors.

## Risks

- **Double navigation bars.** The most likely failure is a tab root that already
  owns a `NavigationStack`. Checked explicitly in the verification list.
- **Statistics as a tab.** It was written as sheet content and may assume a
  dismiss affordance that no longer exists as a tab root.
- **Menu height.** Six pills is the practical ceiling for this pattern. A
  seventh entry would need grouping or scrolling, and should be a prompt to
  reconsider rather than to extend the stack.
