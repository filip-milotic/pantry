import SwiftUI
import Charts
import SwiftData

// MARK: - Local data types

private struct MonthStat: Identifiable {
    let id = UUID()
    let label: String
    let consumed: Int
    let discarded: Int
}

private struct ChartEntry: Identifiable {
    let id = UUID()
    let month: String
    let outcomeKey: String   // "consumed" | "discarded"
    let count: Int
}

private struct CategoryWaste: Identifiable {
    let id = UUID()
    let name: String
    let count: Int
}

// MARK: - Helpers

private extension Calendar {
    func startOfMonth(for date: Date) -> Date {
        let c = dateComponents([.year, .month], from: date)
        return self.date(from: c) ?? date
    }
}

private let shortMonthFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateFormat = "MMM"
    return f
}()

// MARK: - StatisticsView

struct StatisticsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \PantryItem.expiryDate) private var items: [PantryItem]
    @Query(sort: \ConsumptionLog.loggedDate, order: .reverse) private var allLogs: [ConsumptionLog]

    // MARK: Computed

    private var cutoff: Date {
        Calendar.current.date(byAdding: .month, value: -12, to: .now) ?? .now
    }

    private var logs: [ConsumptionLog] {
        allLogs.filter { $0.loggedDate >= cutoff }
    }

    private var consumedLogs: [ConsumptionLog] { logs.filter { $0.outcome == .consumed } }
    private var discardedLogs: [ConsumptionLog] { logs.filter { $0.outcome == .discarded } }

    private var wasteRate: Double {
        logs.isEmpty ? 0 : Double(discardedLogs.count) / Double(logs.count)
    }

    private var monthlyStats: [MonthStat] {
        let cal = Calendar.current
        return (0..<6).reversed().compactMap { offset -> MonthStat? in
            guard let start = cal.date(byAdding: .month, value: -offset,
                                       to: cal.startOfMonth(for: .now)),
                  let end   = cal.date(byAdding: .month, value: 1, to: start)
            else { return nil }
            let slice = logs.filter { $0.loggedDate >= start && $0.loggedDate < end }
            return MonthStat(
                label: shortMonthFormatter.string(from: start),
                consumed:  slice.filter { $0.outcome == .consumed  }.count,
                discarded: slice.filter { $0.outcome == .discarded }.count
            )
        }
    }

    private var chartEntries: [ChartEntry] {
        monthlyStats.flatMap { stat in
            [
                ChartEntry(month: stat.label, outcomeKey: "consumed",  count: stat.consumed),
                ChartEntry(month: stat.label, outcomeKey: "discarded", count: stat.discarded),
            ]
        }
    }

    private var topWasted: [CategoryWaste] {
        var counts: [String: Int] = [:]
        for log in discardedLogs { counts[log.category, default: 0] += 1 }
        return counts
            .sorted { $0.value > $1.value }
            .prefix(5)
            .map { CategoryWaste(name: $0.key, count: $0.value) }
    }

    private var hasMonthlyData: Bool {
        monthlyStats.contains { $0.consumed + $0.discarded > 0 }
    }

    // MARK: Body

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                healthCard
                if !logs.isEmpty {
                    wasteCard
                    if hasMonthlyData { trendCard }
                    if topWasted.count >= 2 { wastedCategoryCard }
                } else {
                    noHistoryNote
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 60)
        }
        .background(Color.pantryBgGroup)
        .navigationTitle(S.statistics)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { pruneOldLogs() }
    }

    private func pruneOldLogs() {
        for log in allLogs where log.loggedDate < cutoff {
            modelContext.delete(log)
        }
    }

    // MARK: - Pantry health card

    private var healthCard: some View {
        let expired  = items.filter { !$0.isFrozen && $0.expiryStatus == .expired  }.count
        let critical = items.filter { !$0.isFrozen && $0.expiryStatus == .critical }.count
        let warning  = items.filter { !$0.isFrozen && $0.expiryStatus == .warning  }.count
        let good     = items.filter { !$0.isFrozen && $0.expiryStatus == .good     }.count
        let frozen   = items.filter { $0.isFrozen }.count
        let total    = items.count

        return StatCard(title: S.isSv ? "Kylen just nu" : "Right now") {
            if items.isEmpty {
                Text(S.emptyPantryTitle)
                    .font(.subheadline)
                    .foregroundStyle(Color.pantryTextMuted)
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    // Big item count
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text("\(total)")
                            .font(.system(size: 52, weight: .bold))
                            .foregroundStyle(Color.pantryText)
                            .contentTransition(.numericText())
                        Text(S.isSv ? "varor" : "items")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Color.pantryTextMuted)
                            .padding(.bottom, 5)
                    }

                    // Segmented freshness bar
                    GeometryReader { geo in
                        HStack(spacing: 3) {
                            freshSeg(.pantryExpired,  count: expired,  of: total, width: geo.size.width)
                            freshSeg(.pantryExpiring, count: critical, of: total, width: geo.size.width)
                            freshSeg(.pantrySoon,     count: warning,  of: total, width: geo.size.width)
                            freshSeg(.pantryFresh,    count: good,     of: total, width: geo.size.width)
                            freshSeg(.pantryFrozen,   count: frozen,   of: total, width: geo.size.width)
                        }
                    }
                    .frame(height: 10)
                    .clipShape(Capsule())

                    // Legend — wrapping grid
                    let chips: [(Color, String, Int)] = [
                        (.pantryExpired,  S.isSv ? "Utgånget" : "Expired",  expired),
                        (.pantryExpiring, S.isSv ? "Kritiskt" : "Critical", critical),
                        (.pantrySoon,     S.isSv ? "Snart"    : "Soon",     warning),
                        (.pantryFresh,    S.isSv ? "Fräscht"  : "Fresh",    good),
                        (.pantryFrozen,   S.isSv ? "Fryst"    : "Frozen",   frozen),
                    ].filter { $0.2 > 0 }

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 88), spacing: 6)],
                              alignment: .leading, spacing: 6) {
                        ForEach(chips, id: \.1) { color, label, count in
                            HStack(spacing: 5) {
                                Circle().fill(color).frame(width: 7, height: 7)
                                Text("\(count) \(label)")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(Color.pantryTextMuted)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func freshSeg(_ color: Color, count: Int, of total: Int, width: CGFloat) -> some View {
        if count > 0 {
            let w = width * CGFloat(count) / CGFloat(total)
            Rectangle().fill(color).frame(width: max(w - 3, 1))
        }
    }

    // MARK: - Waste card

    private var wasteCard: some View {
        StatCard(title: S.isSv ? "Senaste 12 månaderna" : "Last 12 months") {
            HStack(spacing: 28) {
                // Donut ring
                ZStack {
                    Circle()
                        .stroke(Color.pantryExpiredBg, lineWidth: 11)
                    Circle()
                        .trim(from: 0, to: wasteRate)
                        .stroke(Color.pantryExpired,
                                style: StrokeStyle(lineWidth: 11, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.spring(response: 0.7, dampingFraction: 0.8), value: wasteRate)

                    VStack(spacing: 1) {
                        Text("\(Int(wasteRate * 100))%")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(wasteRate > 0.25 ? Color.pantryExpired : Color.pantryText)
                        Text(S.isSv ? "kastat" : "wasted")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(Color.pantryTextMuted)
                    }
                }
                .frame(width: 88, height: 88)

                // Stats
                VStack(alignment: .leading, spacing: 12) {
                    wasteRow(count: consumedLogs.count,
                             label: S.isSv ? "Ätna"    : "Consumed",
                             color: .pantryFresh)
                    wasteRow(count: discardedLogs.count,
                             label: S.isSv ? "Kastade" : "Discarded",
                             color: .pantryExpired)
                    Divider().overlay(Color.pantrySep)
                    wasteRow(count: logs.count,
                             label: S.isSv ? "Totalt"  : "Total",
                             color: .pantryTextMuted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func wasteRow(count: Int, label: String, color: Color) -> some View {
        HStack(spacing: 10) {
            Text("\(count)")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(color)
                .monospacedDigit()
                .frame(width: 44, alignment: .leading)
                .contentTransition(.numericText())
            Text(label)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Color.pantryTextMuted)
        }
    }

    // MARK: - Trend card

    private var trendCard: some View {
        StatCard(title: S.isSv ? "6 månader" : "6 months") {
            VStack(alignment: .leading, spacing: 12) {
                Chart(chartEntries) { entry in
                    BarMark(
                        x: .value("Month", entry.month),
                        y: .value("Items", entry.count)
                    )
                    .foregroundStyle(by: .value("Outcome", entry.outcomeKey))
                    .cornerRadius(3)
                }
                .chartForegroundStyleScale([
                    "consumed":  Color.pantryFresh,
                    "discarded": Color.pantryExpired,
                ])
                .chartLegend(.hidden)
                .chartXAxis {
                    AxisMarks { _ in
                        AxisValueLabel()
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Color.pantryTextMuted)
                    }
                }
                .chartYAxis {
                    AxisMarks(values: .automatic(desiredCount: 3)) { _ in
                        AxisValueLabel()
                            .font(.system(size: 11))
                            .foregroundStyle(Color.pantryTextDim)
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3]))
                            .foregroundStyle(Color.pantrySep)
                    }
                }
                .frame(height: 150)

                HStack(spacing: 16) {
                    trendLegendItem(color: .pantryFresh,
                                    label: S.isSv ? "Äten"    : "Consumed")
                    trendLegendItem(color: .pantryExpired,
                                    label: S.isSv ? "Kastad"  : "Discarded")
                }
            }
        }
    }

    private func trendLegendItem(color: Color, label: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 12, height: 8)
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color.pantryTextMuted)
        }
    }

    // MARK: - Most wasted categories

    private var wastedCategoryCard: some View {
        let maxCount = topWasted.first?.count ?? 1

        return StatCard(title: S.isSv ? "Kastas mest" : "Most wasted") {
            VStack(spacing: 12) {
                ForEach(topWasted) { cat in
                    HStack(spacing: 10) {
                        Text(cat.name)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Color.pantryText)
                            .lineLimit(1)
                            .frame(minWidth: 80, maxWidth: 110, alignment: .leading)

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.pantryExpiredBg)
                                Capsule()
                                    .fill(Color.pantryExpired)
                                    .frame(width: geo.size.width * CGFloat(cat.count) / CGFloat(maxCount))
                                    .animation(.spring(response: 0.5, dampingFraction: 0.8),
                                               value: cat.count)
                            }
                        }
                        .frame(height: 8)

                        Text("\(cat.count)")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Color.pantryExpired)
                            .monospacedDigit()
                            .frame(width: 26, alignment: .trailing)
                    }
                }
            }
        }
    }

    // MARK: - Empty history note

    private var noHistoryNote: some View {
        VStack(spacing: 16) {
            Image(systemName: "chart.bar")
                .font(.system(size: 44, weight: .thin))
                .foregroundStyle(Color.pantryAccent.opacity(0.55))

            VStack(spacing: 6) {
                Text(S.isSv ? "Ingen historik ännu" : "No history yet")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.pantryText)
                Text(S.isSv
                     ? "Svep bort varor och logga vad du åt eller kastade för att se statistik"
                     : "Swipe items and log whether you ate or discarded them to see statistics")
                    .font(.subheadline)
                    .foregroundStyle(Color.pantryTextMuted)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.top, 64)
        .padding(.horizontal, 24)
    }
}

// MARK: - StatCard

private struct StatCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Color.pantryTextMuted)
                .tracking(0.8)

            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.pantrySurface,
                    in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .strokeBorder(Color.pantrySep, lineWidth: 0.75)
        }
        .shadow(color: .black.opacity(0.045), radius: 8, x: 0, y: 3)
    }
}
