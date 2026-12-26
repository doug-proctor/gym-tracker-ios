import SwiftData
import SwiftUI

/// Grid of days, one column per week, one row per weekday (Monday at the top).
/// A day with no session is grey. A day with sessions is coloured by its volume
/// (sum of `Logic.volume` over that day's sessions): the lowest volume in the grid is a grey
/// slightly lighter than an empty square, the highest is white, and other days are in between.
/// Shows at least the last 52 weeks, or back to the first session if that is older.
/// Scrolls sideways and opens scrolled to the current week.
struct ActivityGridView: View {
    @Query private var sessions: [Session]

    private let cell: CGFloat = 14
    private let gap: CGFloat = 3
    private let labelHeight: CGFloat = 16

    static let emptyColor = Theme.bg4
    private static let lowRGB: (Double, Double, Double) = (0x46 / 255.0, 0x44 / 255.0, 0x3F / 255.0)
    private static let highRGB: (Double, Double, Double) = (1, 1, 1)

    private static let calendar: Calendar = {
        var c = Calendar.current
        c.firstWeekday = 2 // Monday
        return c
    }()

    private static let monthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB")
        f.dateFormat = "MMM"
        return f
    }()

    private struct Week: Identifiable {
        let start: Date
        let days: [Date] // 7 days, Monday first
        var id: Date { start }
    }

    var body: some View {
        let dayVolume = volumeByDay()
        let workoutDays = Set(dayVolume.keys)
        let today = Self.calendar.startOfDay(for: Date())
        let weeks = makeWeeks(today: today, workoutDays: workoutDays)
        let labels = monthLabels(weeks)
        let shown = dayVolume.filter { $0.key <= Day.key(today) }.values
        let range = (shown.min() ?? 0)...(shown.max() ?? 0)

        HStack(alignment: .top, spacing: 6) {
            dayLabels
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: gap) {
                    ForEach(Array(weeks.enumerated()), id: \.element.id) { i, week in
                        VStack(spacing: gap) {
                            Text(labels[i] ?? "")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(Theme.fg3)
                                .fixedSize()
                                .frame(width: cell, height: labelHeight, alignment: .leading)
                            ForEach(week.days, id: \.self) { d in
                                square(d, today: today, dayVolume: dayVolume, range: range)
                            }
                        }
                    }
                }
                .padding(.trailing, 2)
            }
            .scrollIndicators(.hidden)
            .defaultScrollAnchor(.trailing)
        }
        .padding(14)
        .card()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText(workoutDays: workoutDays, today: today))
    }

    private func volumeByDay() -> [String: Double] {
        var out: [String: Double] = [:]
        for s in sessions { out[s.day, default: 0] += Logic.volume(s.orderedSets) }
        return out
    }

    private var dayLabels: some View {
        VStack(alignment: .leading, spacing: gap) {
            Color.clear.frame(width: 0, height: labelHeight)
            ForEach(0..<7, id: \.self) { row in
                Text(["Mon", "", "Wed", "", "Fri", "", ""][row])
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.fg3)
                    .frame(height: cell)
            }
        }
    }

    @ViewBuilder
    private func square(_ d: Date, today: Date, dayVolume: [String: Double], range: ClosedRange<Double>) -> some View {
        let shape = RoundedRectangle(cornerRadius: 3, style: .continuous)
        if d > today {
            Color.clear.frame(width: cell, height: cell)
        } else {
            shape
                .fill(dayVolume[Day.key(d)].map { Self.color(volume: $0, range: range) } ?? Self.emptyColor)
                .frame(width: cell, height: cell)
        }
    }

    /// Light grey at the lowest volume, white at the highest, straight-line mix between.
    /// If every day has the same volume, all days are white.
    static func color(volume: Double, range: ClosedRange<Double>) -> Color {
        let span = range.upperBound - range.lowerBound
        let t = span > 0 ? min(max((volume - range.lowerBound) / span, 0), 1) : 1
        let (r0, g0, b0) = lowRGB
        let (r1, g1, b1) = highRGB
        return Color(.sRGB, red: r0 + (r1 - r0) * t, green: g0 + (g1 - g0) * t, blue: b0 + (b1 - b0) * t)
    }

    private func makeWeeks(today: Date, workoutDays: Set<String>) -> [Week] {
        let cal = Self.calendar
        let yearAgo = cal.date(byAdding: .weekOfYear, value: -52, to: today) ?? today
        let firstSession = workoutDays.min().map(Day.date) ?? today
        let from = min(yearAgo, firstSession)

        guard
            let firstWeek = cal.dateInterval(of: .weekOfYear, for: from)?.start,
            let lastWeek = cal.dateInterval(of: .weekOfYear, for: today)?.start
        else { return [] }

        var weeks: [Week] = []
        var start = firstWeek
        while start <= lastWeek {
            let days = (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
            weeks.append(Week(start: start, days: days))
            guard let next = cal.date(byAdding: .weekOfYear, value: 1, to: start) else { break }
            start = next
        }
        return weeks
    }

    /// Month name above the first week that starts in a new month.
    /// A label is dropped if the next label is less than 3 weeks after it, so labels do not overlap.
    private func monthLabels(_ weeks: [Week]) -> [String?] {
        let cal = Self.calendar
        var starts: [Int] = []
        var lastMonth = -1
        for (i, w) in weeks.enumerated() {
            let m = cal.component(.month, from: w.start)
            if m != lastMonth {
                starts.append(i)
                lastMonth = m
            }
        }
        var out = [String?](repeating: nil, count: weeks.count)
        for (n, i) in starts.enumerated() {
            if n + 1 < starts.count, starts[n + 1] - i < 3 { continue }
            out[i] = Self.monthFormatter.string(from: weeks[i].start)
        }
        return out
    }

    private func accessibilityText(workoutDays: Set<String>, today: Date) -> String {
        let cal = Self.calendar
        let yearAgo = cal.date(byAdding: .day, value: -364, to: today) ?? today
        let fromKey = Day.key(yearAgo)
        let count = workoutDays.filter { $0 >= fromKey }.count
        return "\(count) workout days in the last year"
    }
}
