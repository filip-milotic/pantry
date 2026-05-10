import SwiftUI
import SwiftData

struct ItemCardView: View {
    @Bindable var item: PantryItem
    var onDelete: () -> Void
    var onEdit: () -> Void

    @State private var showMoveToFridgeExpanded = false
    @State private var postFreezedays: Int = 2

    var body: some View {
        cardContent
            .contextMenu(menuItems: {
                contextMenuItems
            }, preview: {
                cardContent
                    .frame(width: 300)
                    .padding()
                    .background(Theme.Color.cardBackground, in: RoundedRectangle(cornerRadius: Theme.Radius.card))
            })
    }

    // MARK: - Card body

    @ViewBuilder
    private var cardContent: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name)
                        .font(.headline)
                    if !item.brand.isEmpty {
                        Text(item.brand)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                statusBadge
            }

            switch item.freezeState {
            case .normal:
                normalCountdown
            case .frozen:
                frozenInfo
            case .defrosted:
                defrostedCountdown
            }

            if showMoveToFridgeExpanded {
                moveToFridgeStepper
            }
        }
        .padding(Theme.Space.lg)
        .background(cardBackgroundColor, in: RoundedRectangle(cornerRadius: Theme.Radius.card))
    }

    // MARK: - Status badge

    private var statusBadge: some View {
        Group {
            switch item.freezeState {
            case .frozen:
                Label("Frozen", systemImage: "snowflake")
                    .font(.caption).bold()
                    .foregroundStyle(.blue)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.blue.opacity(0.12), in: Capsule())
            case .defrosted:
                Label(S.cardDefrosted, systemImage: "thermometer.medium")
                    .font(.caption).bold()
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.orange.opacity(0.12), in: Capsule())
            case .normal:
                Text(daysLabel)
                    .font(.caption).bold()
                    .foregroundStyle(item.expiryStatus.color)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(item.expiryStatus.color.opacity(0.12), in: Capsule())
            }
        }
    }

    private var daysLabel: String {
        let d = item.daysUntilExpiry
        switch d {
        case ..<0: return S.cardExpired
        case 0:    return S.cardToday
        case 1:    return S.cardTomorrow
        default:   return S.cardDaysLeft(d)
        }
    }

    // MARK: - State-specific rows

    private var normalCountdown: some View {
        HStack {
            let d = item.daysUntilExpiry
            Text(d < 0 ? S.cardExpired : "\(d)")
                .font(.title2).bold()
                .foregroundStyle(item.expiryStatus.color)
            if d >= 0 {
                Text(S.unitDaysLeft)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var frozenInfo: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let orig = item.originalExpiryDate {
                Text("\(S.originalDate): \(orig, format: .dateTime.day().month().year())")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            if let frozen = item.frozenDate {
                Text("\(S.frozenSince): \(frozen, format: .dateTime.day().month())")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
    }

    private var defrostedCountdown: some View {
        HStack {
            let d = item.daysUntilExpiry
            Text(d < 0 ? S.cardExpired : "\(d)")
                .font(.title2).bold()
                .foregroundStyle(d <= 1 ? .red : .orange)
            Text(S.unitDaysLeft)
                .font(.caption).foregroundStyle(.secondary)
            Spacer()
            if let orig = item.originalExpiryDate {
                Text("\(S.originalDate): \(orig, format: .dateTime.day().month().year())")
                    .font(.caption2).foregroundStyle(.tertiary)
            }
        }
    }

    // MARK: - Inline move-to-fridge stepper

    private var moveToFridgeStepper: some View {
        VStack(spacing: Theme.Space.sm) {
            Text(S.useWithinDays)
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(spacing: Theme.Space.xl) {
                Button { if postFreezedays > 1 { postFreezedays -= 1 } } label: {
                    Image(systemName: "minus.circle.fill")
                        .font(.title2).foregroundStyle(.green)
                }
                Text("\(postFreezedays)")
                    .font(.title).bold()
                    .frame(minWidth: 32)
                Text(postFreezedays == 1 ? "day" : "days")
                    .font(.caption).foregroundStyle(.secondary)
                Button { postFreezedays += 1 } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2).foregroundStyle(.green)
                }
            }
            Button {
                item.moveToFridge(days: postFreezedays)
                showMoveToFridgeExpanded = false
            } label: {
                Label(S.moveToFridge, systemImage: "thermometer.medium")
                    .font(.subheadline).bold()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(.green, in: RoundedRectangle(cornerRadius: Theme.Radius.button))
                    .foregroundStyle(.black)
            }
        }
        .padding(Theme.Space.sm)
        .background(.green.opacity(0.08), in: RoundedRectangle(cornerRadius: Theme.Radius.small))
    }

    // MARK: - Context menu items

    @ViewBuilder
    private var contextMenuItems: some View {
        switch item.freezeState {
        case .normal:
            Button {
                item.freeze()
            } label: { Label(S.freezeItem, systemImage: "snowflake") }

            Button { onEdit() } label: { Label(S.editItem, systemImage: "pencil") }

            Divider()

            Button(role: .destructive) { onDelete() } label: {
                Label(S.delete, systemImage: "trash")
            }

        case .frozen:
            Button {
                postFreezedays = CategoryDefaults.postFreezeDefaultDays(for: item.category)
                showMoveToFridgeExpanded = true
            } label: { Label(S.moveToFridge, systemImage: "thermometer.medium") }

            Button {
                item.restoreOriginalDate()
            } label: { Label(S.restoreOriginalDate, systemImage: "arrow.counterclockwise") }

            Button { onEdit() } label: { Label(S.editItem, systemImage: "pencil") }

        case .defrosted:
            Button {
                item.freeze()
            } label: { Label(S.reFreeze, systemImage: "snowflake") }

            Button {
                item.restoreOriginalDate()
            } label: { Label(S.restoreOriginalDate, systemImage: "arrow.counterclockwise") }

            Button { onEdit() } label: { Label(S.editItem, systemImage: "pencil") }
        }
    }

    // MARK: - Card background

    private var cardBackgroundColor: Color {
        switch item.freezeState {
        case .frozen:    return Theme.Color.frozen.opacity(0.08)
        case .defrosted: return Theme.Color.defrosted.opacity(0.06)
        case .normal:    return Theme.Color.cardBackground
        }
    }
}
