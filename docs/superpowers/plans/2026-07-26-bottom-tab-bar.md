# Bottom tab bar system implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the two-tab bottom pill with a bottom-left button that expands into a six-entry menu — four tabs and two modal actions — leaving the `+` FAB untouched.

**Architecture:** `BottomBar` lays out the left menu button and the existing `+` FAB, and owns the open/closed state so it can place a full-bleed scrim. `NavMenuButton` renders the closed button (showing the active tab's icon) or the expanded pill stack. `NavMenuPill` is one row. `RootView` switches across four tabs and hosts the two modal actions.

**Tech Stack:** SwiftUI, SwiftData, iOS 26 deployment target, Xcode 26.6.

---

## Notes before starting

**There is no test target in this project.** Verified: `grep -E "productType" Pantry.xcodeproj/project.pbxproj` returns no test bundles, and `Pantry.xcodeproj/xcshareddata/xcschemes/` contains only Pantry, PantryShare and PantryWidgetsExtension. The `Pantry/Pantry/` directory contains Xcode template test stubs but is untracked and not part of the build. Every task therefore verifies with a build plus a simulator run, not with unit tests. Do not add a test target — that is outside this plan's scope.

**Reusable commands.** Set these once per shell:

```bash
export SIM=871185BA-82E7-4F74-BF5B-5997909A2B63
export DD=/tmp/pantry-tabbar-dd
```

Build:

```bash
xcodebuild -project Pantry.xcodeproj -scheme Pantry -sdk iphonesimulator -destination "platform=iOS Simulator,id=$SIM" -configuration Debug -derivedDataPath "$DD" build 2>&1 | grep -E "error:|BUILD"
```

Install, launch, screenshot:

```bash
xcrun simctl terminate $SIM com.filipmilotic.Pantry 2>/dev/null; xcrun simctl install $SIM "$DD/Build/Products/Debug-iphonesimulator/Pantry.app" && xcrun simctl launch $SIM com.filipmilotic.Pantry && sleep 5 && xcrun simctl io $SIM screenshot /tmp/pantry-shot.png
```

If the simulator is not booted: `xcrun simctl boot $SIM && open -a Simulator`.

**If the app shows a blank white screen,** the App Group container is missing its Application Support directory. Fix:

```bash
for d in ~/Library/Developer/CoreSimulator/Devices/$SIM/data/Containers/Shared/AppGroup/*; do mkdir -p "$d/Library/Application Support"; done
```

**Tapping in the simulator.** `xcrun simctl` cannot inject touches. Use AppleScript against the Simulator window. The window sits at (540, 36) at size 390×839; a device point `(dx, dy)` maps to screen `(548.5 + dx * 0.928, 64 + dy * 0.928)`. The `+` FAB is at device (349, 830) → screen (872, 834). The bottom-left menu button will be at device (52, 830) → screen (597, 834).

```bash
osascript -e 'tell application "Simulator" to activate' -e 'delay 1' -e 'tell application "System Events" to click at {597, 834}'
```

This is flaky. If it returns error `-609` (connection invalid), run `killall "System Events"`, then quit and reopen the Simulator, then retry. If it stays broken, fall back to reporting what was verified by build and by screenshot of the launch state, and say plainly that interactive taps could not be verified.

## File structure

| File | Responsibility |
| --- | --- |
| `Pantry/Views/BottomBar.swift` (create) | `BottomBar`, `NavMenuButton`, `NavMenuPill`, `NavMenuAction`, and the two glass background helpers |
| `Pantry/PantryApp.swift` (modify) | `PantryTab` gains two cases plus `icon`/`label`; `RootView` switches four tabs, owns the item query, hosts both modals |
| `Pantry/Views/HomeView.swift` (modify) | Header pill reduced to the sort control; four pieces of presentation state deleted |
| `Pantry/Views/CustomTabBar.swift` (delete) | Superseded by `BottomBar.swift` |
| `Pantry.xcodeproj/project.pbxproj` (modify) | Register `BottomBar.swift`, unregister `CustomTabBar.swift` |

## Three corrections to the spec

Found while planning. The plan is correct; the spec text is slightly off in these three places.

**Scrim ownership.** The spec put the open/closed state in `NavMenuButton`. The scrim must be full-bleed, and only `BottomBar` can place a layer outside the padded `HStack`. So `BottomBar` owns `isMenuOpen` and passes a `Binding` down. `NavMenuButton` still owns no navigation knowledge.

**Only one glass helper carries over.** The spec said both `glassCapsuleBackground()` and `accentGlassCircleBackground()` move to the new file unchanged. `glassCapsuleBackground()` existed to style the two-tab pill, which this change deletes — nothing would call it. `NavMenuPill` styles itself inline instead. Only the circle helper moves.

**There is no `isExpanded` accessibility trait in SwiftUI.** The spec asked for one on the closed button. SwiftUI's `AccessibilityTraits` has no such member, so state is conveyed through the label instead: it reads "Open menu. Current section: Pantry" when closed and "Close menu" when open.

**No double-wrap risk.** The spec listed this as the likeliest failure. Verified false in advance: `ShoppingListView`'s only `NavigationStack` is at line 167, inside its editor sheet, and `StatisticsView` has none. Task 4 confirms rather than fixes.

---

### Task 1: Extend PantryTab to four cases

Adding cases breaks the exhaustive `switch` in `RootView`, so this task adds the new branches in the same commit to stay buildable. The old `CustomTabBar` still shows only two tabs, so the new tabs are unreachable until Task 3 — that is expected.

**Files:**
- Modify: `Pantry/PantryApp.swift:20` (the `PantryTab` enum) and `Pantry/PantryApp.swift:41-46` (the `switch`)

- [ ] **Step 1: Replace the PantryTab enum**

Replace this line:

```swift
enum PantryTab { case pantry, recipes }
```

with:

```swift
enum PantryTab: CaseIterable {
    case pantry, recipes, shoppingList, statistics

    var icon: String {
        switch self {
        case .pantry:       return "basket.fill"
        case .recipes:      return "fork.knife"
        case .shoppingList: return "cart.fill"
        case .statistics:   return "chart.bar.fill"
        }
    }

    var label: String {
        switch self {
        case .pantry:       return S.pantry
        case .recipes:      return S.recipesTab
        case .shoppingList: return S.shoppingList
        case .statistics:   return S.statistics
        }
    }
}
```

- [ ] **Step 2: Add the two new switch branches**

In `RootView.mainApp`, replace:

```swift
                switch selectedTab {
                case .pantry:
                    NavigationStack { HomeView(showAddFlow: $showAddFlow) }
                case .recipes:
                    NavigationStack { RecipesView() }
                }
```

with:

```swift
                switch selectedTab {
                case .pantry:
                    NavigationStack { HomeView(showAddFlow: $showAddFlow) }
                case .recipes:
                    NavigationStack { RecipesView() }
                case .shoppingList:
                    NavigationStack { ShoppingListView() }
                case .statistics:
                    NavigationStack { StatisticsView() }
                }
```

Neither `ShoppingListView` nor `StatisticsView` wraps itself in a `NavigationStack` — verified: `ShoppingListView`'s only occurrence is at line 167 inside its editor sheet, and `StatisticsView` has none. So these will not double-wrap.

- [ ] **Step 3: Build**

Run the build command. Expected: `** BUILD SUCCEEDED **`.

- [ ] **Step 4: Launch and confirm no regression**

Run the install/launch/screenshot command, then read `/tmp/pantry-shot.png`. Expected: the home screen renders exactly as before, with the two-tab pill and `+` button unchanged.

- [ ] **Step 5: Commit**

```bash
git add Pantry/PantryApp.swift
git commit -m "feat(nav): extend PantryTab to four cases with icon and label"
```

---

### Task 2: Create BottomBar.swift

Nothing consumes these types yet, so this task only has to compile. The two glass helpers are `private extension View`, so defining them here while `CustomTabBar.swift` still has its own copies causes no redeclaration conflict — `private` is file-scoped.

**Files:**
- Create: `Pantry/Views/BottomBar.swift`
- Modify: `Pantry.xcodeproj/project.pbxproj`

- [ ] **Step 1: Write BottomBar.swift**

```swift
import SwiftUI

// MARK: - Modal actions

/// Menu entries that are not tabs. Kept separate from `PantryTab` so
/// "switch to the settings tab" is not expressible.
enum NavMenuAction: CaseIterable {
    case cleanup, settings

    var icon: String {
        switch self {
        case .cleanup:  return "sparkles"
        case .settings: return "gearshape.fill"
        }
    }

    var label: String {
        switch self {
        case .cleanup:  return S.cleanup
        case .settings: return S.settingsTitle
        }
    }
}

// MARK: - One menu row

struct NavMenuPill: View {
    let icon: String
    let label: String
    let isActive: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .medium))
                    .frame(width: 22)
                Text(label)
                    .font(.system(size: 15, weight: isActive ? .semibold : .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(isActive ? Color.pantryOnAccent : Color.primary.opacity(0.92))
            .padding(.horizontal, 16)
            .frame(height: 44)
            .background {
                if isActive {
                    Capsule().fill(Color.pantryAccent)
                } else {
                    Capsule()
                        .fill(.ultraThinMaterial)
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.34), lineWidth: 1))
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isActive ? [.isSelected] : [])
    }
}

// MARK: - Left button and its expansion

struct NavMenuButton: View {
    @Binding var selectedTab: PantryTab
    @Binding var isOpen: Bool
    let onAction: (NavMenuAction) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let diameter: CGFloat = 64

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if isOpen {
                ForEach(Array(PantryTab.allCases.enumerated()), id: \.element) { index, tab in
                    NavMenuPill(
                        icon: tab.icon,
                        label: tab.label,
                        isActive: tab == selectedTab
                    ) {
                        close()
                        selectedTab = tab
                    }
                    .transition(transition)
                    .animation(motion.delay(delay(for: index)), value: isOpen)
                }

                Divider()
                    .frame(width: 132)
                    .padding(.vertical, 2)
                    .transition(.opacity)

                ForEach(Array(NavMenuAction.allCases.enumerated()), id: \.element) { index, action in
                    NavMenuPill(
                        icon: action.icon,
                        label: action.label,
                        isActive: false
                    ) {
                        close()
                        onAction(action)
                    }
                    .transition(transition)
                    .animation(motion.delay(delay(for: PantryTab.allCases.count + index)), value: isOpen)
                }
            }

            toggleButton
        }
    }

    // MARK: Toggle

    private var toggleButton: some View {
        Button {
            UISelectionFeedbackGenerator().selectionChanged()
            withAnimation(motion) { isOpen.toggle() }
        } label: {
            Image(systemName: isOpen ? "xmark" : selectedTab.icon)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Color.pantryOnAccent)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: diameter, height: diameter)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accentGlassCircleBackground()
        .accessibilityLabel(isOpen ? S.navMenuCollapse : S.navMenuExpand(selectedTab.label))
    }

    // MARK: Motion

    private var motion: Animation {
        reduceMotion ? .easeInOut(duration: 0.18) : .spring(response: 0.34, dampingFraction: 0.8)
    }

    private var transition: AnyTransition {
        reduceMotion
            ? .opacity
            : .move(edge: .bottom).combined(with: .opacity)
    }

    private func delay(for index: Int) -> Double {
        guard !reduceMotion, isOpen else { return 0 }
        return Double(index) * 0.04
    }

    private func close() {
        withAnimation(motion) { isOpen = false }
    }
}

// MARK: - Bar layout

struct BottomBar: View {
    @Binding var selectedTab: PantryTab
    let onAddTap: () -> Void
    let onAction: (NavMenuAction) -> Void

    @State private var isMenuOpen = false

    private let diameter: CGFloat = 64
    private let outerPadding: CGFloat = 20

    var body: some View {
        ZStack(alignment: .bottom) {
            if isMenuOpen {
                Color.black.opacity(0.2)
                    .ignoresSafeArea()
                    .transition(.opacity)
                    .onTapGesture {
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.8)) {
                            isMenuOpen = false
                        }
                    }
                    .accessibilityLabel(S.navMenuCollapse)
            }

            GeometryReader { geo in
                HStack(alignment: .bottom) {
                    NavMenuButton(
                        selectedTab: $selectedTab,
                        isOpen: $isMenuOpen,
                        onAction: onAction
                    )
                    Spacer(minLength: 0)
                    addButton
                }
                .padding(.horizontal, outerPadding)
                .padding(.bottom, geo.safeAreaInsets.bottom + outerPadding)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
            .ignoresSafeArea()
        }
    }

    private var addButton: some View {
        Button(action: onAddTap) {
            Image(systemName: "plus")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(Color.pantryOnAccent)
                .frame(width: diameter, height: diameter)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accentGlassCircleBackground()
        .accessibilityLabel(S.addItem)
    }
}

// MARK: - Glass treatments

private extension View {
    func accentGlassCircleBackground() -> some View {
        background {
            Circle()
                .fill(Color.pantryAccent)
                .overlay {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.34),
                                    Color.pantryAccentSoft.opacity(0.18),
                                    Color.black.opacity(0.08)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
                .overlay {
                    Circle()
                        .strokeBorder(Color.white.opacity(0.42), lineWidth: 1)
                }
                .shadow(color: Color.pantryAccent.opacity(0.28), radius: 10, x: 0, y: 5)
                .shadow(color: .black.opacity(0.12), radius: 12, x: 0, y: 7)
        }
    }
}
```

- [ ] **Step 2: Add the two accessibility strings**

In `Pantry/Localization/Strings.swift`, immediately after the line defining `static var settingsTitle`, add:

```swift
    // MARK: – Bottom navigation menu
    static var navMenuCollapse:     String { isSv ? "Stäng menyn"                    : "Close menu" }
    static func navMenuExpand(_ section: String) -> String {
        isSv ? "Öppna menyn. Nuvarande vy: \(section)" : "Open menu. Current section: \(section)"
    }
```

- [ ] **Step 3: Register BottomBar.swift in the project**

The main target uses explicit file references, so the file must be registered in four places. Run:

```bash
python3 - <<'PYEOF'
p = 'Pantry.xcodeproj/project.pbxproj'
s = open(p).read()
ref, bld = 'CC00000300000000000000C0', 'CC00000300000000000000C1'
if ref in s:
    print('already registered'); raise SystemExit
anchor_b = "\t\tCC00000100000000000000A1 /* CleanupView.swift in Sources */ = {isa = PBXBuildFile; fileRef = CC00000100000000000000A0 /* CleanupView.swift */; };"
anchor_f = "\t\tCC00000100000000000000A0 /* CleanupView.swift */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = CleanupView.swift; sourceTree = \"<group>\"; };"
anchor_g = "\t\t\t\tCC00000100000000000000A0 /* CleanupView.swift */,"
anchor_s = "\t\t\t\tCC00000100000000000000A1 /* CleanupView.swift in Sources */,"
s = s.replace(anchor_b, anchor_b + "\n\t\t%s /* BottomBar.swift in Sources */ = {isa = PBXBuildFile; fileRef = %s /* BottomBar.swift */; };" % (bld, ref), 1)
s = s.replace(anchor_f, anchor_f + "\n\t\t%s /* BottomBar.swift */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = BottomBar.swift; sourceTree = \"<group>\"; };" % ref, 1)
s = s.replace(anchor_g, anchor_g + "\n\t\t\t\t%s /* BottomBar.swift */," % ref, 1)
s = s.replace(anchor_s, anchor_s + "\n\t\t\t\t%s /* BottomBar.swift in Sources */," % bld, 1)
open(p, 'w').write(s)
print('references:', s.count('BottomBar.swift'))
PYEOF
```

Expected output: `references: 4`.

- [ ] **Step 4: Build**

Run the build command. Expected: `** BUILD SUCCEEDED **`.

If it fails with "cannot find `pantryOnAccent`" or "cannot find `pantryAccentSoft`", those colours are defined in `Pantry/Theme.swift` — confirm the names with `grep -n "pantryOnAccent\|pantryAccentSoft" Pantry/Theme.swift` and correct the usage.

- [ ] **Step 5: Commit**

```bash
git add Pantry/Views/BottomBar.swift Pantry/Localization/Strings.swift Pantry.xcodeproj/project.pbxproj
git commit -m "feat(nav): add BottomBar with expanding menu button"
```

---

### Task 3: Wire RootView to BottomBar

**Files:**
- Modify: `Pantry/PantryApp.swift`

- [ ] **Step 1: Add imports and state to RootView**

`PantryApp.swift` currently imports `SwiftUI` and `SwiftData`. In `RootView`, add these below `@State private var showAddFlow = false`:

```swift
    @State private var showSettings = false
    @State private var showCleanup = false
    @Query(filter: #Predicate<PantryItem> { $0.needsDateTriage == false })
    private var allItems: [PantryItem]

    private var cleanupItems: [PantryItem] {
        allItems.filter { !$0.isFrozen }
    }
```

- [ ] **Step 2: Swap CustomTabBar for BottomBar**

Replace:

```swift
            CustomTabBar(selectedTab: $selectedTab, onAddTap: { showAddFlow = true })
```

with:

```swift
            BottomBar(
                selectedTab: $selectedTab,
                onAddTap: { showAddFlow = true },
                onAction: { action in
                    switch action {
                    case .cleanup:  showCleanup = true
                    case .settings: showSettings = true
                    }
                }
            )
```

- [ ] **Step 3: Host the two modals**

Directly after the existing `.fullScreenCover(isPresented: $showAddFlow) { AddFlowCoordinator() }`, add:

```swift
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
        .fullScreenCover(isPresented: $showCleanup) {
            CleanupView(items: cleanupItems)
        }
```

- [ ] **Step 4: Build**

Run the build command. Expected: `** BUILD SUCCEEDED **`.

- [ ] **Step 5: Launch and screenshot the closed state**

Run the install/launch/screenshot command and read `/tmp/pantry-shot.png`. Expected: a circular amber button bottom-left showing the basket icon, and the `+` button bottom-right, unchanged in size and position.

- [ ] **Step 6: Screenshot the open menu**

```bash
osascript -e 'tell application "Simulator" to activate' -e 'delay 1' -e 'tell application "System Events" to click at {597, 834}'
sleep 2 && xcrun simctl io $SIM screenshot /tmp/pantry-menu.png
```

Read `/tmp/pantry-menu.png`. Expected: six pills in a column — Pantry (accent filled), Recipes, Shopping list, Statistics, a divider, Cleanup, Settings — with the left button now showing ✕ and a dimmed backdrop.

Confirm the pills animate in with a visible stagger. If they all appear together, that is an accepted fallback: the uniform spring is fine, note it and move on rather than fighting SwiftUI's transition timing.

- [ ] **Step 7: Commit**

```bash
git add Pantry/PantryApp.swift
git commit -m "feat(nav): route RootView through BottomBar with four tabs and two modals"
```

---

### Task 4: Confirm each destination renders as a tab root

No code change is expected here. This task exists because a tab root that owns its own `NavigationStack` would produce two stacked nav bars, and that is the likeliest failure in this change.

**Files:** none unless a defect is found.

- [ ] **Step 1: Visit each of the four tabs**

For each tab, open the menu and tap the pill, then screenshot. Pill centres in device points, from the bottom edge: Pantry 310, Recipes 266, Shopping list 222, Statistics 178. Convert with `screen_y = 64 + dy_from_top * 0.928` where `dy_from_top = 874 - dy_from_bottom`, and use `screen_x = 640`.

Pantry → screen (640, 587). Recipes → (640, 628). Shopping list → (640, 669). Statistics → (640, 710).

- [ ] **Step 2: Check each screenshot for a doubled navigation bar**

Expected: exactly one title area per screen. Statistics should show its chart content; Shopping list should show its empty state with the "Shopping List" title.

If any screen shows two nav bars, add an `embedInNavigationStack: Bool = true` parameter to that view following the pattern already used in `Pantry/Views/AddItemView.swift:9-11`, pass `false` from `RootView`, and rebuild.

- [ ] **Step 3: Check the two modal actions**

Open the menu, tap Cleanup → screen (640, 793). Expected: a full-screen cover with cards to sort, not an empty state (the pantry must contain at least one non-frozen item for this to be meaningful; add one first via the `+` flow if empty).

Open the menu, tap Settings → screen (640, 834). Expected: the settings sheet, dismissible by swipe.

- [ ] **Step 4: Commit only if a fix was needed**

```bash
git add -A && git commit -m "fix(nav): avoid double navigation stack in tab roots"
```

If no fix was needed, skip the commit and record that all four tabs and both modals rendered correctly.

---

### Task 5: Reduce the HomeView header to the sort control

**Files:**
- Modify: `Pantry/Views/HomeView.swift`

- [ ] **Step 1: Delete four buttons from the header pill**

In `floatingHeaderPill`, delete the four `Button` blocks whose accessibility labels are `S.shoppingList`, `S.cleanup`, `S.statistics` and `S.settingsTitle` — that is, everything between `sortMenu` and the closing `}` of the title `HStack`. Keep `sortMenu` and the `Spacer()` before it.

- [ ] **Step 2: Delete the now-unused state**

Remove these four properties:

```swift
    @State private var showSettings = false
    @State private var isShowingStatistik = false
    @State private var showCleanup = false
    @State private var showShoppingList = false
```

- [ ] **Step 3: Delete their presentations**

Remove the `.sheet(isPresented: $showSettings)`, `.sheet(isPresented: $isShowingStatistik)`, `.sheet(isPresented: $showShoppingList)` and `.fullScreenCover(isPresented: $showCleanup)` modifiers, and the `cleanupItems` computed property (it now lives in `RootView`).

- [ ] **Step 4: Build**

Run the build command. Expected: `** BUILD SUCCEEDED **`.

The compiler will name anything still referencing the deleted state. Fix each by removing the reference — do not reintroduce the state.

- [ ] **Step 5: Launch and confirm the header**

Run the install/launch/screenshot command and read `/tmp/pantry-shot.png`. Expected: the header pill shows the title, the item count, and only the sort control.

- [ ] **Step 6: Commit**

```bash
git add Pantry/Views/HomeView.swift
git commit -m "refactor(home): move header actions into the bottom navigation menu"
```

---

### Task 6: Delete CustomTabBar.swift

**Files:**
- Delete: `Pantry/Views/CustomTabBar.swift`
- Modify: `Pantry.xcodeproj/project.pbxproj`

- [ ] **Step 1: Confirm nothing references it**

```bash
grep -rn "CustomTabBar" --include="*.swift" Pantry
```

Expected: no output. If anything appears, stop and resolve it before deleting.

- [ ] **Step 2: Remove the file and its four project entries**

```bash
git rm Pantry/Views/CustomTabBar.swift
python3 - <<'PYEOF'
p = 'Pantry.xcodeproj/project.pbxproj'
s = open(p).read()
kept = [l for l in s.split('\n') if 'CustomTabBar.swift' not in l]
open(p, 'w').write('\n'.join(kept))
print('remaining references:', '\n'.join(kept).count('CustomTabBar'))
PYEOF
```

Expected output: `remaining references: 0`.

- [ ] **Step 3: Build**

Run the build command. Expected: `** BUILD SUCCEEDED **`.

- [ ] **Step 4: Commit**

```bash
git add -A
git commit -m "refactor(nav): remove the superseded CustomTabBar"
```

---

### Task 7: Verify the Reduce Motion path

**Files:** none unless a defect is found.

- [ ] **Step 1: Enable Reduce Motion in the simulator**

```bash
xcrun simctl ui $SIM increase_contrast disabled
osascript -e 'tell application "Simulator" to activate'
```

Reduce Motion has no `simctl ui` subcommand, so set it through the UI: open Settings in the simulator, then Accessibility → Motion → Reduce Motion. Alternatively set it directly and restart the app:

```bash
xcrun simctl spawn $SIM defaults write com.apple.Accessibility ReduceMotionEnabled -bool true
xcrun simctl terminate $SIM com.filipmilotic.Pantry && xcrun simctl launch $SIM com.filipmilotic.Pantry
```

- [ ] **Step 2: Open the menu and screenshot**

```bash
osascript -e 'tell application "System Events" to click at {597, 834}'
sleep 2 && xcrun simctl io $SIM screenshot /tmp/pantry-reduce.png
```

Read it. Expected: all six pills present and legible, arriving by crossfade with no vertical travel. The menu must be fully usable.

- [ ] **Step 3: Turn Reduce Motion back off**

```bash
xcrun simctl spawn $SIM defaults write com.apple.Accessibility ReduceMotionEnabled -bool false
```

- [ ] **Step 4: Commit only if a fix was needed**

```bash
git add -A && git commit -m "fix(nav): correct the reduce-motion menu presentation"
```

---

### Task 8: Final verification against the spec

**Files:** none.

- [ ] **Step 1: Walk the spec's verification list**

Confirm each of the eight points in `docs/superpowers/specs/2026-07-26-bottom-tab-bar-design.md`:

1. All four tabs reachable from the menu.
2. State survives switching — scroll Pantry, go to Recipes, return, scroll position retained.
3. The closed button's icon tracks the active tab.
4. Cleanup opens as a full-screen cover with a non-empty item list.
5. Settings opens as a sheet and dismisses.
6. Tapping the scrim collapses the menu without changing tab.
7. The HomeView header shows only the sort control.
8. With Reduce Motion enabled the menu still opens and is usable.

- [ ] **Step 2: Confirm no runtime errors**

```bash
xcrun simctl spawn $SIM log show --predicate 'process == "Pantry"' --last 120s --style compact 2>/dev/null | grep -icE 'crash|fatal error|coredata:error'
```

Expected: `0`.

- [ ] **Step 3: Confirm the accent colour regression is gone**

```bash
grep -rn "0.478" --include="*.swift" Pantry
```

Expected: no output. The old hardcoded iOS blue lived only in the deleted `CustomTabBar.swift`.

- [ ] **Step 4: Report**

State plainly which of the eight points were verified and which, if any, could not be — particularly if simulator tap injection failed. Do not claim a point was verified on the strength of the code alone.
