import SwiftUI

// MARK: - Shared reveal vocabulary

/// One definition of how content arrives, so the header, the timeline bars and
/// the stat cards are visibly the same gesture rather than three lookalikes.
enum PantryReveal {
    static let spring = Animation.spring(response: 0.36, dampingFraction: 0.62)
    static let reduced = Animation.easeOut(duration: 0.2)
    /// Gap between staggered siblings.
    static let step = 0.035

    /// Process-scoped: the cascade plays once per cold launch, not on every tab
    /// switch. Persisting it would mean seeing it once, ever.
    static var hasPlayedThisSession = false

    static func animation(reduceMotion: Bool) -> Animation {
        reduceMotion ? reduced : spring
    }
}

/// One stage of the entrance: a short rise and fade. Deliberately small — the
/// cascade should read as content settling, not as an effect.
struct RevealStage: ViewModifier {
    let isRevealed: Bool
    let delay: Double
    let reduceMotion: Bool

    func body(content: Content) -> some View {
        content
            .opacity(isRevealed ? 1 : 0)
            .offset(y: isRevealed ? 0 : 8)
            .animation(PantryReveal.animation(reduceMotion: reduceMotion).delay(delay), value: isRevealed)
    }
}

// MARK: - Model

/// One column of the timeline: a single day, or the trailing catch-all.
struct ExpiryBucket: Identifiable {
    /// 0...13 are day offsets from today; `laterID` is everything beyond.
    let id: Int
    let date: Date?
    let items: [PantryItem]

    var count: Int { items.count }
    var isLater: Bool { date == nil }

    /// The most urgent status present, so a day reads as bad as its worst item.
    var status: ExpiryStatus {
        items.map(\.expiryStatus).min(by: { rank($0) < rank($1) }) ?? .good
    }

    private func rank(_ s: ExpiryStatus) -> Int {
        switch s {
        case .expired:  return 0
        case .critical: return 1
        case .warning:  return 2
        case .good:     return 3
        }
    }
}

enum ExpiryTimelineModel {
    static let dayCount = 14
    static let laterID = dayCount

    /// Items without a real date have no day to sit on, so they are excluded
    /// rather than bucketed somewhere arbitrary. That is why the caption scopes
    /// itself to what is dated instead of claiming a total.
    static func datedItems(from items: [PantryItem]) -> [PantryItem] {
        items.filter { !$0.noExpiryDate && !$0.expiryDateUnknown }
    }

    static func buckets(from items: [PantryItem]) -> [ExpiryBucket] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        var byOffset: [Int: [PantryItem]] = [:]

        for item in datedItems(from: items) {
            // Anything already overdue belongs at the near end, not off-scale.
            let offset = max(0, item.daysUntilExpiry)
            byOffset[min(offset, laterID), default: []].append(item)
        }

        var result = (0..<dayCount).map { offset in
            ExpiryBucket(
                id: offset,
                date: calendar.date(byAdding: .day, value: offset, to: today),
                items: byOffset[offset] ?? []
            )
        }
        result.append(ExpiryBucket(id: laterID, date: nil, items: byOffset[laterID] ?? []))
        return result
    }
}

// MARK: - View

/// A navigable index into the list rather than a restatement of it: because the
/// list is sorted by expiry, picking a day scrolls to it.
struct ExpiryTimeline: View {
    let items: [PantryItem]
    /// Driven by HomeView, so the bars are one stage of a single cascade rather
    /// than an animation with its own opinion about timing.
    var isRevealed: Bool = true
    /// Where this stage sits in that cascade.
    var baseDelay: Double = 0
    /// Nil clears the selection; a date asks the list to scroll there.
    var onSelectDay: (Date?) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var focusedID: Int?

    private let barSpacing: CGFloat = 3
    private let trackHeight: CGFloat = 28
    /// Below this, bars look broken rather than sparse — dots read as deliberate.
    private let sparseThreshold = 4

    private var buckets: [ExpiryBucket] { ExpiryTimelineModel.buckets(from: items) }
    private var total: Int { buckets.reduce(0) { $0 + $1.count } }
    private var maxCount: Int { max(1, buckets.map(\.count).max() ?? 1) }

    var body: some View {
        // Nothing dated means nothing to plot; the header stays search-only.
        if total > 0 {
            VStack(alignment: .leading, spacing: 7) {
                track
                Text(caption)
                    .font(.system(size: 11, weight: focusedID == nil ? .regular : .medium))
                    .foregroundStyle(focusedID == nil ? Color.pantryTextMuted : Color.pantryAccent)
                    .lineLimit(1)
                    .animation(.easeOut(duration: 0.15), value: focusedID)
                    .opacity(isRevealed ? 1 : 0)
                    .animation(.easeOut(duration: 0.25).delay(sequenceDuration), value: isRevealed)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(S.timelineAccessibility)
            .accessibilityValue(caption)
        }
    }

    // MARK: Track

    private var isSparse: Bool { total <= sparseThreshold }

    /// Bars need room to grow; dots don't. Reserving the bar height in dot mode
    /// left a band of dead space above them inside the header pill.
    private var trackLayoutHeight: CGFloat { isSparse ? 30 : 44 }

    private var track: some View {
        GeometryReader { geo in
            Group {
                if isSparse {
                    dots(width: geo.size.width)
                } else {
                    bars
                        .frame(height: trackHeight, alignment: .bottom)
                }
            }
            .frame(height: trackLayoutHeight, alignment: isSparse ? .center : .bottom)
            .contentShape(Rectangle())
            .gesture(scrub(width: geo.size.width))
        }
        .frame(height: trackLayoutHeight)
    }

    private var bars: some View {
        HStack(alignment: .bottom, spacing: barSpacing) {
            ForEach(buckets) { bucket in
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(fill(for: bucket))
                    .frame(height: height(for: bucket))
                    .overlay {
                        if focusedID == bucket.id {
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .strokeBorder(Color.pantryAccent, lineWidth: 2)
                        }
                    }
                    // Staggered by position, not by n-th populated bar, so empty
                    // days become pauses and the rhythm carries the distribution.
                    .animation(revealAnimation.delay(revealDelay(for: bucket)), value: isRevealed)
            }
        }
        .animation(.easeOut(duration: 0.15), value: focusedID)
    }

    private func dots(width: CGFloat) -> some View {
        ZStack(alignment: .leading) {
            Capsule()
                .fill(Color.primary.opacity(0.10))
                .frame(height: 2)

            ForEach(buckets.filter { $0.count > 0 }) { bucket in
                Circle()
                    .fill(isRevealed ? bucket.status.color : Color.primary.opacity(0.10))
                    .frame(width: 11, height: 11)
                    .overlay {
                        if focusedID == bucket.id {
                            Circle().strokeBorder(Color.pantryAccent, lineWidth: 2)
                        }
                    }
                    .scaleEffect(isRevealed ? 1 : 0.35)
                    .offset(x: xPosition(for: bucket, width: width))
                    .animation(revealAnimation.delay(revealDelay(for: bucket)), value: isRevealed)
            }
        }
        .frame(height: 12)
    }

    private func xPosition(for bucket: ExpiryBucket, width: CGFloat) -> CGFloat {
        let slots = CGFloat(ExpiryTimelineModel.dayCount + 1)
        let slotWidth = width / slots
        return slotWidth * CGFloat(bucket.id) + (slotWidth - 11) / 2
    }

    private func height(for bucket: ExpiryBucket) -> CGFloat {
        // Before the reveal every bar sits at the empty height, so the populated
        // ones visibly grow out of a flat grey row.
        guard bucket.count > 0, isRevealed else { return 5 }
        let ratio = CGFloat(bucket.count) / CGFloat(maxCount)
        return 11 + (trackHeight - 11) * ratio
    }

    private func fill(for bucket: ExpiryBucket) -> Color {
        guard bucket.count > 0, isRevealed else { return Color.primary.opacity(0.10) }
        // Same red / amber / green scale the item cards use, so the encoding is
        // already learned by the time anyone looks here.
        return bucket.status.color.opacity(focusedID == nil || focusedID == bucket.id ? 1 : 0.45)
    }

    // MARK: Reveal

    private var revealAnimation: Animation {
        PantryReveal.animation(reduceMotion: reduceMotion)
    }

    /// Empty buckets have nothing to grow, so they don't consume a beat.
    private func revealDelay(for bucket: ExpiryBucket) -> Double {
        guard !reduceMotion, bucket.count > 0 else { return 0 }
        return baseDelay + Double(bucket.id) * PantryReveal.step
    }

    private var sequenceDuration: Double {
        guard !reduceMotion else { return 0 }
        let last = buckets.last(where: { $0.count > 0 })?.id ?? 0
        return baseDelay + Double(last) * PantryReveal.step + 0.2
    }

    // MARK: Scrub

    private func scrub(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let slots = ExpiryTimelineModel.dayCount + 1
                let slotWidth = width / CGFloat(slots)
                let index = min(max(0, Int(value.location.x / slotWidth)), slots - 1)
                guard index != focusedID else { return }
                UISelectionFeedbackGenerator().selectionChanged()
                focusedID = index
            }
            .onEnded { _ in
                if let focusedID, let bucket = buckets.first(where: { $0.id == focusedID }) {
                    onSelectDay(bucket.date)
                }
                // Release the highlight but leave the list where it landed.
                withAnimation(.easeOut(duration: 0.25)) { self.focusedID = nil }
            }
    }

    // MARK: Caption

    private var caption: String {
        if let focusedID, let bucket = buckets.first(where: { $0.id == focusedID }) {
            if bucket.isLater {
                return S.timelineLaterBucket(bucket.count)
            }
            guard bucket.count > 0, let date = bucket.date else {
                return bucket.date.map { S.timelineEmptyDay(Self.dayLabel($0)) } ?? ""
            }
            let names = bucket.items.prefix(3).map(\.name).joined(separator: ", ")
            let suffix = bucket.count > 3 ? " +\(bucket.count - 3)" : ""
            return "\(Self.dayLabel(date)) · \(names)\(suffix)"
        }

        let summary = S.timelineSummary(total)
        // Only worth naming a busiest day when one actually stands out.
        if let busiest = buckets.filter({ !$0.isLater && $0.count > 1 }).max(by: { $0.count < $1.count }),
           let date = busiest.date {
            return summary + " · " + S.timelineBusiest(Self.weekdayLabel(date))
        }
        return summary
    }

    private static func dayLabel(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = .current
        f.setLocalizedDateFormatFromTemplate("EEE d MMM")
        return f.string(from: date)
    }

    private static func weekdayLabel(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = .current
        f.setLocalizedDateFormatFromTemplate("EEEE")
        return f.string(from: date)
    }
}
