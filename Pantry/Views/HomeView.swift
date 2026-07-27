import SwiftUI
import SwiftData

struct HomeView: View {
    @Binding var showAddFlow: Bool

    @Environment(\.modelContext) private var modelContext
    @Query(
        filter: #Predicate<PantryItem> { $0.needsDateTriage == false },
        sort: \PantryItem.expiryDate,
        order: .forward
    ) private var items: [PantryItem]
    @Query(filter: #Predicate<PantryItem> {
        $0.expiryDateUnknown == true && $0.needsDateTriage == false
    }) private var missingExpiryItems: [PantryItem]
    @Query(filter: #Predicate<PantryItem> { $0.needsDateTriage == true })
    private var triageItems: [PantryItem]

    @AppStorage(PantryShared.dateModePreferenceKey, store: PantryShared.sharedDefaults)
    private var dateModeRaw = DateModePreference.estimatedDaysLeft.rawValue
    /// Drives the whole entrance cascade — header, timeline bars, stat cards.
    @State private var isRevealed = false

    @State private var activeFilter: ItemFilter = .total
    @State private var sortOption: SortOption = .daysLeft
    @State private var searchText = ""
    @State private var showTriageFlow = false
    @State private var triageInitialCount = 0
    @Environment(\.scenePhase) private var scenePhase
    @State private var isImportingReceipt = false
    /// Set by the timeline; consumed by the list's ScrollViewReader.
    @State private var scrollRequest: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: Pull to search
    /// 0 while resting, 1 once pulled far enough to commit. Drives the reveal so
    /// the field tracks the finger rather than snapping open.
    @State private var pullProgress: CGFloat = 0
    /// True once committed, keeping the field open independently of scroll.
    @State private var isSearchOpen = false
    @FocusState private var searchFocused: Bool

    /// How far you have to pull before search commits.
    private let pullThreshold: CGFloat = 72

    /// Open when committed, otherwise however far the pull has got.
    private var searchReveal: CGFloat {
        isSearchOpen ? 1 : pullProgress
    }

    // Shopping list
    @State private var toast: ToastContent?
    @State private var undoSnapshot: ItemSnapshot?
    @State private var undoLog: ConsumptionLog?
    @State private var pendingListAdd: ItemSnapshot?
    @State private var itemToAddToList: ShoppingTarget?
    @State private var shoppingQuantity = 1

    private var searchFilteredItems: [PantryItem] {
        guard !searchText.isEmpty else { return items }
        return items.filter {
            $0.name.localizedCaseInsensitiveContains(searchText) ||
            $0.category.localizedCaseInsensitiveContains(searchText)
        }
    }

    private var displayedItems: [PantryItem] {
        sortOption.apply(to: activeFilter.apply(to: searchFilteredItems))
    }

    /// Unfiltered this is just the count; filtered it names the filter too, so
    /// the state survives the stat cards scrolling out of view.
    private var sectionHeaderLabel: String {
        let count = displayedItems.count
        guard activeFilter != .total else { return S.itemCount(count).uppercased() }
        return "\(activeFilter.label.uppercased()) · \(count)"
    }

    private var urgentCount: Int {
        items.filter { $0.daysUntilExpiry <= 3 && !$0.expiryDateUnknown }.count
    }

    /// Lives in the list's pinned section header, directly above the rows it
    /// reorders. The label previously rendered in the accent colour without
    /// being tappable — it looked like a control and wasn't. The chevron is what
    /// makes the menu legible as a menu.
    private var sortMenu: some View {
        Menu {
            ForEach(SortOption.allCases, id: \.self) { option in
                sortMenuButton(option)
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: sortOption.icon)
                Text(sortOption.shortTitle)
                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .semibold))
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Color.pantryAccent)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(S.sortOptions)
        .accessibilityValue(sortOption.shortTitle)
    }

    private func sortMenuButton(_ option: SortOption) -> some View {
        Button {
            UISelectionFeedbackGenerator().selectionChanged()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { sortOption = option }
        } label: {
            Label(option.title, systemImage: sortOption == option ? "checkmark" : option.icon)
        }
    }

    // MARK: - Greeting

    private var greeting: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(S.greeting(hour: Calendar.current.component(.hour, from: .now)))
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.pantryText)
            Text(Self.dateLine)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color.pantryTextMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private static var dateLine: String {
        let f = DateFormatter()
        f.locale = .current
        f.setLocalizedDateFormatFromTemplate("EEEE d MMMM")
        return f.string(from: .now)
    }

    /// Greeting and search occupy one fixed-height slot and trade places as the
    /// list is pulled, so the header never changes height and nothing reflows.
    private var headerTopRow: some View {
        ZStack(alignment: .leading) {
            greeting
                .opacity(1 - Double(min(1, searchReveal * 1.4)))
                .offset(y: -8 * searchReveal)
                .allowsHitTesting(false)

            searchField
                .opacity(Double(min(1, searchReveal * 1.6)))
                .offset(y: 10 * (1 - searchReveal))
                .allowsHitTesting(searchReveal > 0.9)
        }
        .frame(height: 42)
    }

    // MARK: - Search field

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Color.pantryTextMuted)

            TextField(S.searchItems, text: $searchText)
                .font(.subheadline)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .focused($searchFocused)
                .submitLabel(.search)

            if !searchText.isEmpty || isSearchOpen {
                Button {
                    closeSearch()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(Color.pantryTextMuted)
                }
                .buttonStyle(.plain)
                .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        // Concentric with the pill: gap 12 inside radius 32 wants 20, and a
        // field this tall is a capsule at 19. The maths and the idiom agree.
        .background(Color.primary.opacity(0.06), in: Capsule())
    }

    private func openSearch() {
        guard !isSearchOpen else { return }
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        withAnimation(PantryReveal.animation(reduceMotion: reduceMotion)) {
            isSearchOpen = true
            pullProgress = 1
        }
        searchFocused = true
    }

    private func closeSearch() {
        searchFocused = false
        withAnimation(PantryReveal.animation(reduceMotion: reduceMotion)) {
            searchText = ""
            isSearchOpen = false
            pullProgress = 0
        }
    }

    /// Maps overscroll at the top of the list onto the reveal. Committing on
    /// crossing the threshold — rather than on release — is what makes it feel
    /// like the field is being pulled out rather than triggered.
    private func handleScroll(overscroll: CGFloat) {
        guard !isSearchOpen else { return }
        let pull = max(0, overscroll)
        pullProgress = min(1, pull / pullThreshold)
        if pull >= pullThreshold { openSearch() }
    }

    // MARK: - Floating header pill

    /// Search alone. The title left because the bottom bar's capsule already
    /// names the section, and sort left because it belongs above the rows it
    /// reorders — see the list's pinned section header.
    private var floatingHeaderPill: some View {
        VStack(spacing: 10) {
            headerTopRow

            // Hidden while searching: the timeline indexes the full list, and a
            // search result set makes it point at rows that aren't there.
            if searchText.isEmpty {
                // Second stage of the cascade, after the pill has settled.
                ExpiryTimeline(items: items, isRevealed: isRevealed, baseDelay: 0.10) { date in
                    scrollRequest = date
                }
            }
        }
        // Uniform gap on all four sides. Asymmetric padding makes concentricity
        // impossible at any radius, because the corner gap then differs by axis.
        .padding(12)
        .background {
            // 32 sits between what concentricity wants at a 16pt inset from a
            // ~55pt screen corner (39) and what still reads as a pill.
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 32, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.30), lineWidth: 1)
                }
                .shadow(color: Color.black.opacity(0.07), radius: 16, x: 0, y: 4)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 4)
        // First stage: the pill drops the last few points into place.
        .opacity(isRevealed ? 1 : 0)
        .offset(y: isRevealed ? 0 : -10)
        .animation(PantryReveal.animation(reduceMotion: reduceMotion), value: isRevealed)
    }

    private var widgetRefreshKey: String {
        items
            .map { "\($0.id.uuidString)|\($0.expiryDate.timeIntervalSince1970)|\($0.addedDate.timeIntervalSince1970)|\($0.dateModeRaw ?? "")" }
            .joined(separator: ",")
    }

    var body: some View {
        NavigationStack {
            Group {
                if items.isEmpty && triageItems.isEmpty {
                    emptyState
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.pantryBgGroup)
                } else {
                    mainList
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                floatingHeaderPill
                    .background(Color.pantryBgGroup)
            }
            .toolbar(.hidden, for: .navigationBar)
            // A PDF shared in from Kivra lands in the app group; pick it up on
            // return so the triage banner appears without any extra step.
            .task { await importPendingReceiptIfNeeded() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Task { await importPendingReceiptIfNeeded() } }
            }
            .sheet(item: $itemToAddToList) { target in
                QuantityPickerSheet(
                    itemName: target.name,
                    quantity: $shoppingQuantity
                ) {
                    addToShoppingList(name: target.name, quantity: shoppingQuantity)
                    itemToAddToList = nil
                    shoppingQuantity = 1
                } onCancel: {
                    itemToAddToList = nil
                    shoppingQuantity = 1
                }
            }
            .pantryToast(
                $toast,
                onAction: { addPendingToShoppingList() },
                onUndo:   { undoLastRemoval() }
            )
            .fullScreenCover(isPresented: $showTriageFlow) {
                ReceiptTriageView(items: triageItems) {
                    showTriageFlow = false
                }
            }
            .task(id: widgetRefreshKey) {
                PantryShared.reloadWidgets()
            }
            .task { beginRevealIfNeeded() }
        }
        .toolbar(.hidden, for: .tabBar)
    }

    // MARK: - Main list

    private var mainList: some View {
        ScrollViewReader { proxy in
            listBody
                // Negative offset past the top inset is the pull distance.
                .onScrollGeometryChange(for: CGFloat.self) { geometry in
                    -(geometry.contentOffset.y + geometry.contentInsets.top)
                } action: { _, overscroll in
                    handleScroll(overscroll: overscroll)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: searchFocused) { _, focused in
                    // Dismissing the keyboard with an empty query puts it away.
                    if !focused, searchText.isEmpty { closeSearch() }
                }
                .onChange(of: scrollRequest) { _, request in
                    guard let request, let target = firstItem(expiringOn: request) else {
                        scrollRequest = nil
                        return
                    }
                    withAnimation(.easeInOut(duration: 0.35)) {
                        proxy.scrollTo(target.id, anchor: .top)
                    }
                    scrollRequest = nil
                }
        }
    }

    /// The first visible row on that day, so a timeline tap has somewhere to land.
    private func firstItem(expiringOn day: Date) -> PantryItem? {
        let calendar = Calendar.current
        return displayedItems.first {
            calendar.isDate($0.expiryDate, inSameDayAs: day)
        }
        // Nothing on that exact day: settle on the next one that does exist.
        ?? displayedItems.first {
            calendar.startOfDay(for: $0.expiryDate) >= calendar.startOfDay(for: day)
        }
    }

    private var listBody: some View {
        List {
            Section {
                StatsRow(items: items, activeFilter: $activeFilter, isRevealed: isRevealed)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }

            if !triageItems.isEmpty && searchText.isEmpty {
                Section {
                    TriageBanner(count: triageItems.count) {
                        triageInitialCount = triageItems.count
                        showTriageFlow = true
                    }
                    .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 4, trailing: 16))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }
            }

            if !missingExpiryItems.isEmpty && searchText.isEmpty {
                Section {
                    Label(S.missingDatesCount(missingExpiryItems.count),
                          systemImage: "calendar.badge.exclamationmark")
                        .foregroundStyle(.orange)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 4, trailing: 16))
                        .onTapGesture {
                            triageInitialCount = missingExpiryItems.count
                            showTriageFlow = true
                        }
                }
            }

            if urgentCount > 0 && searchText.isEmpty && activeFilter != .fresh {
                Section {
                    UrgentBanner(count: urgentCount)
                        .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 4, trailing: 16))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
            }

            if displayedItems.isEmpty {
                Section {
                    VStack(spacing: 12) {
                        if searchText.isEmpty {
                            Text(activeFilter.emptyMessage)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        } else {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 32, weight: .light))
                                .foregroundStyle(.secondary)
                            Text(S.noMatchesSearch)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                            if activeFilter != .total {
                                Text(S.trySwitchFilter)
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 24)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }
            } else {
                Section {
                    ForEach(displayedItems) { item in
                        ItemCardView(
                            item: item,
                            onDelete: { logAndRemove(item, outcome: nil) },
                            onEdit: { showAddFlow = true }
                        )
                        .id(item.id)
                        .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .transition(
                            .asymmetric(
                                insertion: .move(edge: .top).combined(with: .opacity),
                                removal: .opacity
                            )
                        )
                        .swipeActions(edge: .leading, allowsFullSwipe: true) {
                            Button {
                                logAndRemove(item, outcome: .consumed)
                            } label: {
                                Label(S.ateIt, systemImage: "checkmark.circle.fill")
                            }
                            .tint(.pantryFresh)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button {
                                logAndRemove(item, outcome: .discarded)
                            } label: {
                                Label(S.hadToToss, systemImage: "trash.fill")
                            }
                            .tint(.pantryExpiring)
                        }
                    }
                } header: {
                    // Pinned by .listStyle(.plain), so this row carries both the
                    // active filter and the sort control once the stat cards have
                    // scrolled away.
                    HStack {
                        Text(sectionHeaderLabel)
                            .font(.system(size: 13, weight: .semibold))
                            .tracking(0.5)
                            .foregroundStyle(activeFilter == .total ? Color.pantryTextMuted : Color.pantryAccent)
                            .textCase(nil)
                            .contentTransition(.numericText())

                        Spacer()

                        sortMenu
                    }
                    .padding(.horizontal, 4)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color.pantryBgGroup)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: activeFilter)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: searchText)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: sortOption)
    }

    // MARK: - Empty state

    private var emptyState: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "cart.badge.plus")
                .font(.system(size: 56))
                .foregroundStyle(Color.pantryAccent.opacity(0.7))
                .accessibilityHidden(true)

            VStack(spacing: 8) {
                Text(S.emptyPantryTitle)
                    .font(.title2.bold())
                Text(S.emptyPantrySub)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: 12) {
                Button {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    showAddFlow = true
                } label: {
                    Label(S.scanItem, systemImage: "barcode.viewfinder")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Color.pantryOnAccent)
                        .frame(maxWidth: 280)
                        .frame(height: 52)
                        .background(Color.pantryAccent, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .shadow(color: Color(red: 0.76, green: 0.54, blue: 0.12).opacity(0.22), radius: 8, x: 0, y: 2)
                }
                .buttonStyle(.plain)

                Button {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    showAddFlow = true
                } label: {
                    Label(S.addManually, systemImage: "plus")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Color.pantryAccent)
                        .frame(maxWidth: 280)
                        .frame(height: 52)
                        .background(Color.pantryAccentBg, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            Spacer()
            Spacer()
        }
        .padding(.horizontal, 40)
    }

    // MARK: - Helpers

    /// Logs and removes the item immediately, then offers the shopping list via a
    /// toast. Nothing blocks the swipe.
    private func logAndRemove(_ item: PantryItem, outcome: LogOutcome?) {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()

        // Captured before the delete so Undo can rebuild the item faithfully.
        let snapshot = ItemSnapshot(item)
        var insertedLog: ConsumptionLog?

        if let outcome {
            let log = ConsumptionLog(
                productName: item.name,
                category: item.category.isEmpty ? "Other" : item.category,
                addedDate: item.addedDate,
                loggedDate: .now,
                actualDuration: item.daysSincePurchase,
                outcome: outcome
            )
            insertedLog = log
            modelContext.insert(log)
        }

        withAnimation { modelContext.delete(item) }
        try? modelContext.save()

        undoSnapshot = snapshot
        undoLog = insertedLog
        pendingListAdd = snapshot

        let message: String
        switch outcome {
        case .consumed:  message = S.loggedAte(snapshot.name)
        case .discarded: message = S.loggedTossed(snapshot.name)
        case nil:        message = snapshot.name
        }
        toast = ToastContent(message: message, actionTitle: S.addToList, undoTitle: S.undo)
    }

    /// Rebuilds the deleted item and removes the log written alongside it.
    ///
    /// SwiftData deletes cannot be rolled back, so this is a re-create: every
    /// field is restored but the item carries a new identity.
    private func undoLastRemoval() {
        guard let snapshot = undoSnapshot else { return }
        withAnimation { modelContext.insert(snapshot.rebuilt()) }
        if let log = undoLog { modelContext.delete(log) }
        try? modelContext.save()
        undoSnapshot = nil
        undoLog = nil
        pendingListAdd = nil
    }

    /// Adds the just-removed item to the default shopping list.
    private func addPendingToShoppingList() {
        guard let snapshot = pendingListAdd,
              let list = ShoppingList.defaultList(in: modelContext) else { return }
        let entry = ShoppingListItem(
            name: snapshot.name,
            quantity: 1,
            category: snapshot.category,
            list: list
        )
        modelContext.insert(entry)
        try? modelContext.save()
        pendingListAdd = nil
        // Replace the toast so the destination is never ambiguous.
        toast = ToastContent(message: S.addedToList(list.name), actionTitle: nil, undoTitle: nil)
    }

    private func importPendingReceiptIfNeeded() async {
        guard ReceiptImportService.hasPendingReceipt, !isImportingReceipt else { return }
        isImportingReceipt = true
        defer { isImportingReceipt = false }
        // Failures are silent by design: the PDF is consumed either way, and the
        // user didn't explicitly ask for an import at this moment.
        _ = try? await ReceiptImportService.shared.importPendingReceipt(into: modelContext)
    }

    private func addToShoppingList(name: String, quantity: Int, category: String = "") {
        guard let list = ShoppingList.defaultList(in: modelContext) else { return }
        let entry = ShoppingListItem(name: name, quantity: quantity, category: category, list: list)
        modelContext.insert(entry)
        try? modelContext.save()
        toast = ToastContent(message: S.addedToList(list.name), actionTitle: nil, undoTitle: nil)
    }

    /// Replaces the old full-screen splash. Nothing covers or blurs the UI — the
    /// content simply arrives in order, in the same spring the timeline bars use,
    /// so the screen and its bars read as one gesture.
    ///
    /// Header, then bars, then stat cards. All horizontal staggers run left to
    /// right, matching the timeline's direction of travel.
    private func beginRevealIfNeeded() {
        guard !isRevealed else { return }
        guard !PantryReveal.hasPlayedThisSession else {
            // Seen already this launch: land on the final state with no replay.
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { isRevealed = true }
            return
        }
        PantryReveal.hasPlayedThisSession = true
        isRevealed = true   // each stage carries its own delay
    }
}

// MARK: - Quantity Picker Sheet

private struct QuantityPickerSheet: View {
    let itemName: String
    @Binding var quantity: Int
    let onAdd: () -> Void
    let onCancel: () -> Void

    @AppStorage("app_language") private var appLang = "en"

    var body: some View {
        NavigationStack {
            VStack(spacing: 32) {
                VStack(spacing: 6) {
                    Text(itemName)
                        .font(.title3.weight(.semibold))
                    Text(S.howMany)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 8)

                HStack(spacing: 28) {
                    Button {
                        if quantity > 1 {
                            UISelectionFeedbackGenerator().selectionChanged()
                            quantity -= 1
                        }
                    } label: {
                        Image(systemName: "minus.circle.fill")
                            .font(.system(size: 36))
                            .foregroundStyle(quantity > 1 ? Color.pantryAccent : .secondary)
                    }
                    .buttonStyle(.plain)

                    Text("\(quantity)")
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                        .frame(minWidth: 60)
                        .contentTransition(.numericText())

                    Button {
                        if quantity < 99 {
                            UISelectionFeedbackGenerator().selectionChanged()
                            quantity += 1
                        }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 36))
                            .foregroundStyle(quantity < 99 ? Color.pantryAccent : .secondary)
                    }
                    .buttonStyle(.plain)
                }
                .animation(.spring(response: 0.28, dampingFraction: 0.7), value: quantity)

                Button(action: onAdd) {
                    Text(S.add)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Color.pantryOnAccent)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(Color.pantryAccent, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 24)

                Spacer()
            }
            .padding(.top, 24)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(S.cancel, action: onCancel)
                        .foregroundStyle(Color.pantryAccent)
                }
            }
        }
        .presentationDetents([.height(320)])
        .presentationDragIndicator(.visible)
    }
}

// MARK: - Filter & Sort

private enum ItemFilter {
    case total, urgent, fresh

    func apply(to items: [PantryItem]) -> [PantryItem] {
        switch self {
        case .total:  return items
        case .urgent: return items.filter { $0.daysUntilExpiry <= 7 && !$0.expiryDateUnknown }
        case .fresh:  return items.filter { $0.daysUntilExpiry > 7 && !$0.expiryDateUnknown }
        }
    }

    var emptyMessage: String {
        switch self {
        case .total:  return S.noItems
        case .urgent: return S.noUrgent
        case .fresh:  return S.noFresh
        }
    }

    /// Matches the stat card labels, so the pinned row names the same thing the
    /// card does once the cards have scrolled away.
    var label: String {
        switch self {
        case .total:  return S.total
        case .urgent: return S.urgent
        case .fresh:  return S.fresh
        }
    }
}

private enum SortOption: CaseIterable {
    case daysLeft, name, category

    var title: String {
        switch self {
        case .daysLeft:  return S.daysLeft
        case .name:      return S.nameSort
        case .category:  return S.category
        }
    }

    var shortTitle: String {
        switch self {
        case .daysLeft:  return S.daysLeft
        case .name:      return S.aToZ
        case .category:  return S.category
        }
    }

    var icon: String {
        switch self {
        case .daysLeft:  return "clock"
        case .name:      return "textformat.abc"
        case .category:  return "square.grid.2x2"
        }
    }

    func apply(to items: [PantryItem]) -> [PantryItem] {
        switch self {
        case .daysLeft:
            return items.sorted {
                if $0.daysUntilExpiry == $1.daysUntilExpiry {
                    return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
                }
                return $0.daysUntilExpiry < $1.daysUntilExpiry
            }
        case .name:
            return items.sorted {
                $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
        case .category:
            return items.sorted {
                let l = $0.category.isEmpty ? "Uncategorized" : $0.category
                let r = $1.category.isEmpty ? "Uncategorized" : $1.category
                let cmp = l.localizedCaseInsensitiveCompare(r)
                if cmp == .orderedSame {
                    return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
                }
                return cmp == .orderedAscending
            }
        }
    }
}

// MARK: - Stats Row

private struct StatsRow: View {
    let items: [PantryItem]
    @Binding var activeFilter: ItemFilter
    /// Third stage of the entrance cascade.
    var isRevealed: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Left to right, matching the timeline's direction of travel.
    private let baseDelay = 0.22

    private func stageDelay(_ index: Int) -> Double {
        guard !reduceMotion else { return 0 }
        return baseDelay + Double(index) * 0.05
    }

    private var expiredCount: Int { items.filter { $0.daysUntilExpiry < 0 && !$0.expiryDateUnknown }.count }
    private var urgentCount:  Int { items.filter { $0.daysUntilExpiry >= 0 && $0.daysUntilExpiry <= 7 && !$0.expiryDateUnknown }.count }
    private var freshCount:   Int { items.filter { $0.daysUntilExpiry > 7 && !$0.expiryDateUnknown }.count }

    var body: some View {
        HStack(spacing: 10) {
            StatCard(value: items.count, label: S.total, color: .pantryAccent, isSelected: activeFilter == .total) {
                UISelectionFeedbackGenerator().selectionChanged()
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { activeFilter = .total }
            }
            .modifier(RevealStage(isRevealed: isRevealed, delay: stageDelay(0), reduceMotion: reduceMotion))

            StatCard(value: expiredCount + urgentCount, label: S.urgent, color: expiredCount > 0 ? .pantryExpired : .pantryExpiring, isSelected: activeFilter == .urgent) {
                UISelectionFeedbackGenerator().selectionChanged()
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { activeFilter = .urgent }
            }
            .modifier(RevealStage(isRevealed: isRevealed, delay: stageDelay(1), reduceMotion: reduceMotion))

            StatCard(value: freshCount, label: S.fresh, color: .pantryFresh, isSelected: activeFilter == .fresh) {
                UISelectionFeedbackGenerator().selectionChanged()
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { activeFilter = .fresh }
            }
            .modifier(RevealStage(isRevealed: isRevealed, delay: stageDelay(2), reduceMotion: reduceMotion))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }
}

private struct StatCard: View {
    let value: Int
    let label: String
    let color: Color
    let isSelected: Bool
    let action: () -> Void

    // 16 to match ItemCardView's rows. At 14 the two were close enough to
    // compare and different enough to grate.
    private let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Text("\(value)")
                    .font(.system(size: 22, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? Color.pantryOnAccent : color)
                    .contentTransition(.numericText())
                Text(label)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(isSelected ? Color.pantryOnAccent.opacity(0.75) : Color.pantryTextMuted)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(isSelected ? color : Color.pantrySurface, in: shape)
            .overlay {
                shape.strokeBorder(isSelected ? Color.clear : Color.pantrySep, lineWidth: 0.75)
            }
            .shadow(
                color: isSelected ? color.opacity(0.28) : Color(UIColor(white: 0.08, alpha: 1)).opacity(0.04),
                radius: isSelected ? 6 : 2,
                x: 0, y: isSelected ? 3 : 1
            )
            .scaleEffect(isSelected ? 1.0 : 0.985)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Launch Overlay


// MARK: - Banners

private struct TriageBanner: View {
    let count: Int
    let onContinue: () -> Void

    private let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "calendar.badge.exclamationmark")
                .foregroundStyle(.orange)
            Text(S.triageBannerText(count))
                .font(.footnote.weight(.medium))
                .foregroundStyle(Color.pantryText)
            Spacer()
            Button(S.triageBannerContinue, action: onContinue)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.orange)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.orange.opacity(0.10), in: shape)
        .overlay { shape.strokeBorder(Color.orange.opacity(0.25), lineWidth: 0.75) }
    }
}

private struct UrgentBanner: View {
    let count: Int

    private let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundStyle(Color.pantryExpiring)
            Text(S.expiringWithin3(count))
                .font(.footnote.weight(.medium))
                .foregroundStyle(Color.pantryText)
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.pantryExpiringBg, in: shape)
        .overlay { shape.strokeBorder(Color.pantryExpiring.opacity(0.25), lineWidth: 0.75) }
    }
}

// Lightweight Identifiable wrapper to drive the quantity sheet
private struct ShoppingTarget: Identifiable {
    let id = UUID()
    let name: String
}

/// Every value needed to rebuild a deleted `PantryItem`.
///
/// SwiftData deletes cannot be rolled back, so Undo re-creates the item from this
/// rather than restoring it. Mirrors `PantryItem.init` in full so nothing is
/// silently dropped — a partial snapshot would quietly lose freeze history.
struct ItemSnapshot {
    let name: String
    let expiryDate: Date
    let barcode: String
    let brand: String
    let category: String
    let quantity: Int
    let estimatedDuration: Int?
    let dateMode: DateModePreference?
    let noExpiryDate: Bool
    let isFrozen: Bool
    let expiryDateUnknown: Bool
    let needsDateTriage: Bool
    let source: String?
    let purchaseDate: Date?
    let frozenDate: Date?
    let defrostedDate: Date?
    let postFreezeExpiryDays: Int?
    let originalExpiryDate: Date?

    init(_ item: PantryItem) {
        name                 = item.name
        expiryDate           = item.expiryDate
        barcode              = item.barcode
        brand                = item.brand
        category             = item.category
        quantity             = item.quantity
        estimatedDuration    = item.estimatedDuration
        dateMode             = item.dateMode
        noExpiryDate         = item.noExpiryDate
        isFrozen             = item.isFrozen
        expiryDateUnknown    = item.expiryDateUnknown
        needsDateTriage      = item.needsDateTriage
        source               = item.source
        purchaseDate         = item.purchaseDate
        frozenDate           = item.frozenDate
        defrostedDate        = item.defrostedDate
        postFreezeExpiryDays = item.postFreezeExpiryDays
        originalExpiryDate   = item.originalExpiryDate
    }

    func rebuilt() -> PantryItem {
        PantryItem(
            name: name,
            expiryDate: expiryDate,
            barcode: barcode,
            brand: brand,
            category: category,
            quantity: quantity,
            estimatedDuration: estimatedDuration,
            dateMode: dateMode,
            noExpiryDate: noExpiryDate,
            isFrozen: isFrozen,
            expiryDateUnknown: expiryDateUnknown,
            needsDateTriage: needsDateTriage,
            source: source,
            purchaseDate: purchaseDate,
            frozenDate: frozenDate,
            defrostedDate: defrostedDate,
            postFreezeExpiryDays: postFreezeExpiryDays,
            originalExpiryDate: originalExpiryDate
        )
    }
}
