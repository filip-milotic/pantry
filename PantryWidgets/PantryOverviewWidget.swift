import SwiftUI
import SwiftData
import WidgetKit

// MARK: - Widget configurations

struct PantryOverviewWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: PantryShared.widgetKind, provider: PantryOverviewProvider()) { entry in
            PantryOverviewWidgetView(entry: entry)
        }
        .configurationDisplayName(S.widgetDisplayName)
        .description(S.widgetDescription)
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
        .containerBackgroundRemovable()
    }
}

struct PantryCountWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "pantry.widget.count", provider: PantryOverviewProvider()) { entry in
            PantryCountWidgetView(entry: entry)
        }
        .configurationDisplayName(S.widgetCountDisplayName)
        .description(S.widgetCountDescription)
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
        .containerBackgroundRemovable()
    }
}

// MARK: - Provider & entry (shared)

private struct PantryOverviewProvider: TimelineProvider {
    func placeholder(in context: Context) -> PantryOverviewEntry {
        PantryOverviewEntry(date: .now, snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (PantryOverviewEntry) -> Void) {
        let snapshot = context.isPreview ? .placeholder : PantryWidgetStore.loadSnapshot()
        completion(PantryOverviewEntry(date: .now, snapshot: snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PantryOverviewEntry>) -> Void) {
        let entry = PantryOverviewEntry(date: .now, snapshot: PantryWidgetStore.loadSnapshot())
        let refresh = Calendar.current.date(byAdding: .hour, value: 1, to: .now) ?? .now.addingTimeInterval(3600)
        completion(Timeline(entries: [entry], policy: .after(refresh)))
    }
}

private struct PantryOverviewEntry: TimelineEntry {
    let date: Date
    let snapshot: PantryWidgetSnapshot
}

// MARK: - Snapshot model

private struct PantryWidgetSnapshot {
    let items: [PantryWidgetItem]
    let urgentCount: Int
    let weekCount: Int
    let totalCount: Int
    let healthyCount: Int
    let deepLinkURL: URL?

    var soonestItems: [PantryWidgetItem] { Array(items.prefix(6)) }

    static var placeholder: PantryWidgetSnapshot {
        PantryWidgetSnapshot(
            items: [
                PantryWidgetItem(id: UUID(), name: "Hallon",   category: S.widgetPlaceholderBerries,     numericValue:  0, status: .critical),
                PantryWidgetItem(id: UUID(), name: "Spenat",   category: S.widgetPlaceholderLeafyGreens, numericValue:  2, status: .critical),
                PantryWidgetItem(id: UUID(), name: "Mjölk",    category: S.widgetPlaceholderDairyMilk,   numericValue:  5, status: .warning),
                PantryWidgetItem(id: UUID(), name: "Bröd",     category: S.widgetPlaceholderBread,       numericValue: -1, status: .expired),
                PantryWidgetItem(id: UUID(), name: "Äpplen",   category: "Other fruit",                  numericValue: 10, status: .good),
                PantryWidgetItem(id: UUID(), name: "Parmesan", category: "Dairy – cheese",               numericValue: 18, status: .good),
            ],
            urgentCount: 2,
            weekCount: 4,
            totalCount: 9,
            healthyCount: 5,
            deepLinkURL: PantryShared.deepLinkURL(for: UUID())
        )
    }
}

private struct PantryWidgetItem: Identifiable {
    let id: UUID
    let name: String
    let category: String
    let numericValue: Int
    let status: ExpiryStatus

    var categorySymbol: String { PantryShared.categorySymbol(for: category) }
}

// MARK: - Store

private enum PantryWidgetStore {
    private static let container: ModelContainer? = PantryShared.makeWidgetModelContainer()

    static func loadSnapshot() -> PantryWidgetSnapshot {
        let empty = PantryWidgetSnapshot(
            items: [], urgentCount: 0, weekCount: 0, totalCount: 0, healthyCount: 0,
            deepLinkURL: PantryShared.deepLinkURL(for: nil)
        )
        guard let container else { return empty }

        let ctx = ModelContext(container)
        guard let raw = try? ctx.fetch(FetchDescriptor<PantryItem>()) else { return empty }

        var widgetItems: [PantryWidgetItem] = raw.map { item in
            let days: Int        = item.estimatedDaysRemaining ?? item.daysUntilExpiry
            let st: ExpiryStatus = item.estimatedDuration == nil ? item.expiryStatus : item.estimatedExpiryStatus
            return PantryWidgetItem(id: item.id, name: item.name, category: item.category,
                                    numericValue: days, status: st)
        }
        widgetItems.sort {
            if $0.numericValue == $1.numericValue {
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
            return $0.numericValue < $1.numericValue
        }

        let urgentCount  = widgetItems.filter { $0.status == ExpiryStatus.critical || $0.status == ExpiryStatus.expired }.count
        let weekCount    = widgetItems.filter { $0.numericValue <= 7 }.count
        let healthyCount = widgetItems.filter { $0.status == ExpiryStatus.good }.count

        return PantryWidgetSnapshot(
            items: widgetItems,
            urgentCount: urgentCount,
            weekCount: weekCount,
            totalCount: raw.count,
            healthyCount: healthyCount,
            deepLinkURL: PantryShared.deepLinkURL(for: widgetItems.first?.id)
        )
    }
}

// MARK: - Entry views

private struct PantryOverviewWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PantryOverviewEntry

    var body: some View {
        Group {
            switch family {
            case .systemSmall:  WidgetSmallNextUpView(snapshot: entry.snapshot)
            case .systemMedium: WidgetMediumView(snapshot: entry.snapshot)
            default:            WidgetLargeView(snapshot: entry.snapshot)
            }
        }
        .widgetURL(entry.snapshot.deepLinkURL)
        .containerBackground(Color.pantrySurface, for: .widget)
    }
}

private struct PantryCountWidgetView: View {
    let entry: PantryOverviewEntry

    var body: some View {
        WidgetSmallCountView(snapshot: entry.snapshot)
            .widgetURL(entry.snapshot.deepLinkURL)
            .containerBackground(Color.pantryAccent, for: .widget)
    }
}

// MARK: - Small · Next Up

private struct WidgetSmallNextUpView: View {
    let snapshot: PantryWidgetSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(alignment: .center) {
                WidgetLogoMark(size: 16)
                Spacer()
                Text(S.widgetNextUp)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.pantryTextMuted)
                    .textCase(.uppercase)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if let item = snapshot.items.first {
                Text(item.name)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.pantryText)
                    .lineLimit(1)

                Text(S.widgetFreshnessLabel(item.numericValue))
                    .font(.system(size: 28, weight: .bold).monospacedDigit())
                    .foregroundStyle(item.status.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.top, 2)

                HStack(spacing: 4) {
                    ForEach(Array(snapshot.items.prefix(5)), id: \.id) { itm in
                        WidgetPip(status: itm.status, size: 6)
                    }
                }
                .padding(.top, 8)
            } else {
                Text(S.widgetAllGood)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.pantryText)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
    }
}

// MARK: - Small · Count (amber background)

private struct WidgetSmallCountView: View {
    let snapshot: PantryWidgetSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(alignment: .center) {
                WidgetLogoMark(size: 16, color: .pantryOnAccent, dotColor: .pantrySurface)
                Spacer()
                Text(S.widgetExpiringEyebrow)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.pantryOnAccent.opacity(0.7))
                    .textCase(.uppercase)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            // Big count
            Text("\(snapshot.weekCount)")
                .font(.system(size: 56, weight: .bold).monospacedDigit())
                .foregroundStyle(Color.pantryOnAccent)
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            Text(S.widgetThisWeek)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.pantryOnAccent.opacity(0.75))
                .lineLimit(1)
        }
        .padding(14)
    }
}

// MARK: - Medium · Expiring list

private struct WidgetMediumView: View {
    let snapshot: PantryWidgetSnapshot

    private var items: [PantryWidgetItem] {
        Array(snapshot.items.prefix(3))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(spacing: 6) {
                WidgetLogoMark(size: 14)
                Text(S.widgetExpiringHeader)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.pantryText)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text("\(snapshot.weekCount)")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(Color.pantryTextMuted)
            }

            if items.isEmpty {
                Spacer(minLength: 10)
                Text(S.widgetMediumEmptySubtitle)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(Color.pantryTextMuted)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            } else {
                Spacer(minLength: 0)
                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                        WidgetItemRow(item: item, showIcon: false)
                        if idx < items.count - 1 {
                            Color.pantrySep
                                .frame(height: 0.5)
                                .padding(.leading, 17)
                        }
                    }
                }
            }
        }
        .padding(14)
    }
}

// MARK: - Large · Overview

private struct WidgetLargeView: View {
    let snapshot: PantryWidgetSnapshot

    private var items: [PantryWidgetItem] { snapshot.soonestItems }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(spacing: 8) {
                HStack(spacing: 8) {
                    WidgetLogoMark(size: 20)
                    Text(S.widgetDisplayName)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Color.pantryText)
                }
                Spacer(minLength: 8)
                Text("\(snapshot.totalCount) \(S.widgetItemsLabel)".uppercased())
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.pantryTextMuted)
                    .lineLimit(1)
            }

            // Subtitle
            HStack(alignment: .lastTextBaseline, spacing: 8) {
                Text("\(snapshot.weekCount) \(S.widgetExpiringWord)")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Color.pantryText)
                Text(S.widgetThisWeek)
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(Color.pantryTextMuted)
            }
            .padding(.top, 6)
            .padding(.bottom, 12)

            if items.isEmpty {
                Text(S.widgetEmptySubtitle)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(Color.pantryTextMuted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                        WidgetItemRow(item: item, showIcon: true)
                        if idx < items.count - 1 {
                            Color.pantrySep
                                .frame(height: 0.5)
                                .padding(.leading, 38)
                        }
                    }
                }
            }
        }
        .padding(16)
    }
}

// MARK: - Shared item row

private struct WidgetItemRow: View {
    let item: PantryWidgetItem
    let showIcon: Bool

    var body: some View {
        HStack(spacing: 10) {
            if showIcon {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.pantryText.opacity(0.05))
                        .frame(width: 28, height: 28)
                    Image(systemName: item.categorySymbol)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.pantryTextMuted)
                }
            } else {
                WidgetPip(status: item.status, size: 7)
            }

            Text(item.name)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.pantryText)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(S.widgetFreshnessLabel(item.numericValue))
                .font(.system(size: 15, weight: .bold).monospacedDigit())
                .foregroundStyle(item.status.color)
                .lineLimit(1)
        }
        .padding(.vertical, 8)
    }
}

// MARK: - Logo mark (SwiftUI Canvas recreation of the SVG mark)

private struct WidgetLogoMark: View {
    var size: CGFloat = 20
    var color: Color = .pantryText
    var dotColor: Color = .pantryAccentSoft

    var body: some View {
        Canvas { ctx, sz in
            let s  = sz.width / 64
            let lw = max(1, 7.5 * s)
            let style = StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round)
            let ctr   = CGPoint(x: 32 * s, y: 36 * s)

            // Outer dome arc  (center 32,36 · r=20 · 180°→0° · dome)
            var outer = Path()
            outer.addArc(center: ctr, radius: 20 * s,
                         startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            ctx.stroke(outer, with: .color(color), style: style)

            // Inner dome arc  (center 32,36 · r=9 · 180°→0°)
            var inner = Path()
            inner.addArc(center: ctr, radius: 9 * s,
                         startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            ctx.stroke(inner, with: .color(color), style: style)

            // Left stem  (12,36) → (12,53)
            var stem = Path()
            stem.move(to: CGPoint(x: 12 * s, y: 36 * s))
            stem.addLine(to: CGPoint(x: 12 * s, y: 53 * s))
            ctx.stroke(stem, with: .color(color), style: StrokeStyle(lineWidth: lw, lineCap: .round))

            // Accent pip at (32,11)
            let r = 3.5 * s
            ctx.fill(
                Path(ellipseIn: CGRect(x: 32 * s - r, y: 11 * s - r, width: r * 2, height: r * 2)),
                with: .color(dotColor)
            )
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Freshness pip

private struct WidgetPip: View {
    let status: ExpiryStatus
    var size: CGFloat = 6

    var body: some View {
        Circle()
            .fill(status.color)
            .frame(width: size, height: size)
    }
}

// MARK: - Previews

#Preview(as: .systemSmall) {
    PantryOverviewWidget()
} timeline: {
    PantryOverviewEntry(date: .now, snapshot: .placeholder)
}

#Preview(as: .systemMedium) {
    PantryOverviewWidget()
} timeline: {
    PantryOverviewEntry(date: .now, snapshot: .placeholder)
}

#Preview(as: .systemLarge) {
    PantryOverviewWidget()
} timeline: {
    PantryOverviewEntry(date: .now, snapshot: .placeholder)
}

#Preview(as: .systemSmall) {
    PantryCountWidget()
} timeline: {
    PantryOverviewEntry(date: .now, snapshot: .placeholder)
}
