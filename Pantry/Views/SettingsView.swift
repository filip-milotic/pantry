import SwiftUI
import UserNotifications
import CloudKit

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    @AppStorage("dateModePreference") private var dateModeRaw = DateModePreference.estimatedDaysLeft.rawValue
    @AppStorage("expiryNotificationsEnabled") private var notificationsEnabled = false
    @AppStorage("reminderDaysBefore") private var reminderDaysBefore = 3
    @AppStorage("reminderHour") private var reminderHour = 9
    @AppStorage("reminderMinute") private var reminderMinute = 0
    @AppStorage("recipeSourceAll") private var recipeSourceAll = true
    @AppStorage("aiTier") private var aiTierRaw = "localDB"
    /// Mirrors the keychain rather than UserDefaults, so the key never sits in
    /// plain preferences. Kept as view state so the row still re-renders on
    /// save and remove.
    @State private var savedAPIKey = AICredentials.apiKey

    @Environment(\.modelContext) private var modelContext

    @State private var notifStatus = "unknown"
    @State private var reminderTime = Date()
    @State private var apiKeyInput = ""
    @State private var showCategories = false
    @State private var categoryService = CategoryService()

    @State private var householdService = HouseholdService()
    @State private var shareForPresentation: CKShare?
    @State private var showCloudSharing = false
    @State private var isSyncing = false
    @State private var showHouseholdLeaveAlert = false
    @State private var showHouseholdDissolveAlert = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    displaySection
                    categoriesSection
                    notificationsSection
                    recipeSourceSection
                    aiSection
                    iCloudSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 40)
            }
            .background(Color.pantryBg.ignoresSafeArea())
            .navigationTitle(S.settingsTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(S.done) { dismiss() }
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.pantryAccent)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(.white, in: Capsule())
                }
            }
            .sheet(isPresented: $showCategories) {
                NavigationStack { CategorySettingsView(service: categoryService) }
            }
            .task {
                await checkNotifStatus()
                await householdService.refresh()
            }
            .sheet(isPresented: $showCloudSharing) {
                if let share = shareForPresentation {
                    CloudSharingView(
                        share: share,
                        container: CKContainer(identifier: "iCloud.com.filipmilotic.Pantry"),
                        onDismiss: { showCloudSharing = false }
                    )
                    .ignoresSafeArea()
                }
            }
            .onAppear {
                apiKeyInput = savedAPIKey
                reminderTime = Calendar.current.date(
                    bySettingHour: reminderHour, minute: reminderMinute, second: 0, of: Date()
                ) ?? Date()
            }
            .onChange(of: reminderTime) { _, t in
                let c = Calendar.current.dateComponents([.hour, .minute], from: t)
                reminderHour   = c.hour   ?? 9
                reminderMinute = c.minute ?? 0
            }
        }
    }

    // MARK: - Display

    private var displaySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SSettingsHeader(S.freshProduceDisplay)

            SCard {
                ForEach(Array(DateModePreference.allCases.enumerated()), id: \.element) { index, mode in
                    if index > 0 { Divider().padding(.leading, 16) }
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                            dateModeRaw = mode.rawValue
                            PantryShared.sharedDefaults?.set(mode.rawValue, forKey: PantryShared.dateModePreferenceKey)
                        }
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: mode.icon)
                                .font(.system(size: 20, weight: .medium))
                                .foregroundStyle(Color.pantryAccent)
                                .frame(width: 28, alignment: .center)
                            Text(mode.title)
                                .font(.body)
                                .foregroundStyle(Color.pantryText)
                            Spacer()
                            if dateModeRaw == mode.rawValue {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(Color.pantryAccent)
                            }
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 52)
                    }
                    .buttonStyle(.plain)
                }
            }

            SFooter(S.freshProduceFooter)
        }
    }

    // MARK: - Categories

    private var categoriesSection: some View {
        SCard {
            Button { showCategories = true } label: {
                HStack {
                    Text(S.catSettingsTitle)
                        .font(.body)
                        .foregroundStyle(Color.pantryText)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.pantryTextMuted)
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 52)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Notifications

    private var notificationsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SCard {
                HStack {
                    Text(S.expiryNotifications)
                        .font(.body)
                        .foregroundStyle(Color.pantryText)
                    Spacer()
                    Toggle("", isOn: $notificationsEnabled)
                        .labelsHidden()
                        .tint(Color.pantryAccent)
                        .onChange(of: notificationsEnabled) { _, on in
                            if on { Task { await requestNotifications() } }
                        }
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 52)
            }

            SFooter(S.notifFooter(notifStatus))

            if notifStatus == "denied" {
                SCard {
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        HStack {
                            Text(S.openNotifSettings)
                                .font(.body)
                                .foregroundStyle(Color.pantryAccent)
                            Spacer()
                            Image(systemName: "arrow.up.right.square")
                                .foregroundStyle(Color.pantryAccent)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 52)
                    }
                    .buttonStyle(.plain)
                }
            }

            if notificationsEnabled && notifStatus == "authorized" {
                SSettingsHeader(S.whenToRemindYou)
                    .padding(.top, 4)

                SCard {
                    Picker(S.reminderPicker, selection: $reminderDaysBefore) {
                        Text(S.onExpiryDay).tag(0)
                        Text(S.oneDayBefore).tag(1)
                        ForEach([2, 3, 5, 7], id: \.self) { n in Text(S.nDaysBefore(n)).tag(n) }
                    }
                    .tint(Color.pantryAccent)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 52)

                    Divider().padding(.leading, 16)

                    DatePicker(S.timeLabel, selection: $reminderTime, displayedComponents: .hourAndMinute)
                        .tint(Color.pantryAccent)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 52)
                }

                SSettingsHeader(S.previewSection)
                    .padding(.top, 4)

                SCard {
                    notifPreviewRow
                }
            }
        }
    }

    private var notifPreviewRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "bell.badge.fill")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color.pantryAccent)
                Text(S.pantryReminder)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.pantryAccent)
            }
            Text(S.previewTextForDays(reminderDaysBefore))
                .font(.body)
                .foregroundStyle(Color.pantryText)
            Text(S.deliveredAt(timeString))
                .font(.footnote)
                .foregroundStyle(Color.pantryTextMuted)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    // MARK: - Recipe source

    private var recipeSourceSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SSettingsHeader(S.recipeSourceHeader)

            SCard {
                radioRow(
                    title: S.recipeSourceExpiring,
                    subtitle: S.recipeSourceExpiringSub,
                    selected: !recipeSourceAll
                ) { recipeSourceAll = false }

                Divider().padding(.leading, 16)

                radioRow(
                    title: S.recipeSourceAll,
                    subtitle: S.recipeSourceAllSub,
                    selected: recipeSourceAll
                ) { recipeSourceAll = true }
            }

            SFooter(S.recipeSourceFooter)
        }
    }

    // MARK: - AI engine

    private var aiSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SSettingsHeader(S.aiSettingsHeader)

            SCard {
                radioRow(title: S.aiTierLocalDB, subtitle: S.aiTierLocalDBSub, selected: aiTierRaw == "localDB") {
                    aiTierRaw = "localDB"
                }
                Divider().padding(.leading, 16)
                radioRow(title: S.aiTierApple, subtitle: S.aiTierAppleSub, selected: aiTierRaw == "apple") {
                    aiTierRaw = "apple"
                }
                Divider().padding(.leading, 16)
                radioRow(title: S.aiTierAPIKey, subtitle: S.aiTierAPIKeySub, selected: aiTierRaw == "apiKey") {
                    aiTierRaw = "apiKey"
                }
                if aiTierRaw == "apiKey" {
                    Divider().padding(.leading, 16)
                    apiKeyRow
                }
            }

            SFooter(S.aiSettingsFooter)
        }
    }

    // MARK: - iCloud

    private var iCloudSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SSettingsHeader(S.iCloudSync)

            SCard {
                // Sync status
                HStack(spacing: 14) {
                    Image(systemName: "cloud.fill")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(Color.pantryFresh)
                        .frame(width: 28, alignment: .center)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(S.cloudSynced)
                            .font(.body)
                            .foregroundStyle(Color.pantryText)
                        Text(S.iCloudSubtitle)
                            .font(.footnote)
                            .foregroundStyle(Color.pantryTextMuted)
                    }
                    Spacer()
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color.pantryFresh)
                        .font(.system(size: 18))
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 52)

                Divider().padding(.leading, 16)

                // Manual sync
                Button {
                    Task {
                        isSyncing = true
                        try? modelContext.save()
                        try? await Task.sleep(for: .seconds(0.8))
                        isSyncing = false
                    }
                } label: {
                    HStack(spacing: 14) {
                        Group {
                            if isSyncing {
                                ProgressView()
                                    .scaleEffect(0.85)
                            } else {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundStyle(Color.pantryAccent)
                            }
                        }
                        .frame(width: 28, alignment: .center)
                        Text(isSyncing ? S.cloudSyncing : S.syncNow)
                            .font(.body)
                            .foregroundStyle(Color.pantryText)
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 52)
                }
                .buttonStyle(.plain)
                .disabled(isSyncing)
            }

            SFooter(S.iCloudSyncFooter)
                .padding(.bottom, 4)

            // Household sharing
            SSettingsHeader(S.householdHeader)
                .padding(.top, 4)

            SCard {
                householdRows
            }

            SFooter(S.householdFooter)
        }
    }

    @ViewBuilder
    private var householdRows: some View {
        if householdService.isLoading {
            HStack(spacing: 12) {
                ProgressView()
                Text(S.householdCreating)
                    .font(.body)
                    .foregroundStyle(Color.pantryTextMuted)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 52)
        } else {
            switch householdService.role {
            case .none:
                // No household
                HStack(spacing: 14) {
                    Image(systemName: "person.2")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Color.pantryTextMuted)
                        .frame(width: 28, alignment: .center)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(S.householdHeader)
                            .font(.body)
                            .foregroundStyle(Color.pantryText)
                        Text(S.householdSubtitle)
                            .font(.footnote)
                            .foregroundStyle(Color.pantryTextMuted)
                    }
                    Spacer()
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 58)

                Divider().padding(.leading, 16)

                Button {
                    Task {
                        do {
                            let share = try await householdService.createHousehold()
                            shareForPresentation = share
                            showCloudSharing = true
                        } catch {
                            // error surfaced via householdService.error
                        }
                    }
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "person.badge.plus")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(Color.pantryAccent)
                            .frame(width: 28, alignment: .center)
                        Text(S.householdCreate)
                            .font(.body)
                            .foregroundStyle(Color.pantryAccent)
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 52)
                }
                .buttonStyle(.plain)

            case .owner:
                HStack(spacing: 14) {
                    Image(systemName: "person.2.fill")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Color.pantryAccent)
                        .frame(width: 28, alignment: .center)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(S.householdHeader)
                            .font(.body)
                            .foregroundStyle(Color.pantryText)
                        Text(S.householdOwnerRole)
                            .font(.footnote)
                            .foregroundStyle(Color.pantryTextMuted)
                    }
                    Spacer()
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 58)

                Divider().padding(.leading, 16)

                Button {
                    Task {
                        do {
                            // If share already exists, re-present it; otherwise create fresh
                            let share: CKShare
                            if let existing = householdService.activeShare {
                                share = existing
                            } else {
                                share = try await householdService.createHousehold()
                            }
                            shareForPresentation = share
                            showCloudSharing = true
                        } catch {}
                    }
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "person.badge.plus")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(Color.pantryAccent)
                            .frame(width: 28, alignment: .center)
                        Text(S.householdInvite)
                            .font(.body)
                            .foregroundStyle(Color.pantryAccent)
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 52)
                }
                .buttonStyle(.plain)

                Divider().padding(.leading, 16)

                Button {
                    showHouseholdDissolveAlert = true
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "person.2.slash")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(Color.pantryExpired)
                            .frame(width: 28, alignment: .center)
                        Text(S.householdDissolve)
                            .font(.body)
                            .foregroundStyle(Color.pantryExpired)
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 52)
                }
                .buttonStyle(.plain)
                .alert(S.householdDissolveTitle, isPresented: $showHouseholdDissolveAlert) {
                    Button(S.householdDissolve, role: .destructive) {
                        Task { try? await householdService.leaveOrDissolveHousehold() }
                    }
                    Button(S.cancel, role: .cancel) {}
                } message: {
                    Text(S.householdDissolveMsg)
                }

            case .member:
                HStack(spacing: 14) {
                    Image(systemName: "person.2.fill")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Color.pantryAccent)
                        .frame(width: 28, alignment: .center)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(S.householdHeader)
                            .font(.body)
                            .foregroundStyle(Color.pantryText)
                        Text(S.householdMemberRole)
                            .font(.footnote)
                            .foregroundStyle(Color.pantryTextMuted)
                    }
                    Spacer()
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 58)

                Divider().padding(.leading, 16)

                Button {
                    showHouseholdLeaveAlert = true
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "rectangle.portrait.and.arrow.right")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(Color.pantryExpired)
                            .frame(width: 28, alignment: .center)
                        Text(S.householdLeave)
                            .font(.body)
                            .foregroundStyle(Color.pantryExpired)
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 52)
                }
                .buttonStyle(.plain)
                .alert(S.householdLeaveTitle, isPresented: $showHouseholdLeaveAlert) {
                    Button(S.householdLeave, role: .destructive) {
                        Task { try? await householdService.leaveOrDissolveHousehold() }
                    }
                    Button(S.cancel, role: .cancel) {}
                } message: {
                    Text(S.householdLeaveMsg)
                }
            }
        }
    }

    // MARK: - Shared row builder

    private func radioRow(title: String, subtitle: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { action() }
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(selected ? Color.pantryAccent : Color.clear)
                        .frame(width: 24, height: 24)
                    Circle()
                        .strokeBorder(selected ? Color.clear : Color(UIColor.systemGray4), lineWidth: 1.5)
                        .frame(width: 24, height: 24)
                    if selected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body)
                        .foregroundStyle(Color.pantryText)
                    if !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.footnote)
                            .foregroundStyle(Color.pantryTextMuted)
                    }
                }
                Spacer()
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 60)
        }
        .buttonStyle(.plain)
    }

    // MARK: - API key row

    @ViewBuilder
    private var apiKeyRow: some View {
        if savedAPIKey.isEmpty {
            HStack(spacing: 10) {
                SecureField(S.apiKeyPlaceholder, text: $apiKeyInput)
                    .font(.subheadline)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(Color.pantryBg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(Color.pantrySep, lineWidth: 0.75)
                    }
                Button(S.apiKeySave) {
                    AICredentials.store(apiKeyInput)
                    savedAPIKey = apiKeyInput
                }
                    .buttonStyle(.plain)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(apiKeyInput.isEmpty ? Color.pantryTextMuted : Color.pantryAccent)
                    .disabled(apiKeyInput.isEmpty)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        } else {
            HStack(spacing: 10) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .font(.system(size: 18))
                Text(S.apiKeySaved)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.green)
                Spacer()
                Button(S.apiKeyRemove) {
                    AICredentials.clear()
                    savedAPIKey = ""
                    apiKeyInput = ""
                }
                .buttonStyle(.plain)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.pantryExpired)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 52)
        }
    }

    // MARK: - Helpers

    private var timeString: String {
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm"
        return fmt.string(from: reminderTime)
    }

    @MainActor
    private func checkNotifStatus() async {
        let s = await UNUserNotificationCenter.current().notificationSettings()
        switch s.authorizationStatus {
        case .authorized, .provisional: notifStatus = "authorized"
        case .denied:                   notifStatus = "denied"
        default:                        notifStatus = "unknown"
        }
    }

    @MainActor
    private func requestNotifications() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        await checkNotifStatus()
    }
}

// MARK: - SCard

private struct SCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content
        }
        .background(.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: Color(UIColor(white: 0, alpha: 0.05)), radius: 3, y: 1)
    }
}

// MARK: - SSettingsHeader

private struct SSettingsHeader: View {
    let title: String
    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color.pantryTextMuted)
            .padding(.horizontal, 4)
            .padding(.top, 4)
    }
}

// MARK: - SFooter

private struct SFooter: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(Color.pantryTextMuted)
            .padding(.horizontal, 4)
    }
}
