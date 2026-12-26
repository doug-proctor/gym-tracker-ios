import Foundation
import SwiftUI

// MARK: - Days

/// Helpers for "yyyy-MM-dd" day keys. Day keys sort as text in date order.
enum Day {
    static func key(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 2000, c.month ?? 1, c.day ?? 1)
    }

    static func today() -> String { key(Date()) }

    static func date(_ key: String) -> Date {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        var c = DateComponents()
        c.year = parts.count > 0 ? parts[0] : 2000
        c.month = parts.count > 1 ? parts[1] : 1
        c.day = parts.count > 2 ? parts[2] : 1
        return Calendar.current.date(from: c) ?? Date()
    }

    private static let groupFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB")
        f.dateFormat = "d MMM"
        return f
    }()

    private static let shortFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB")
        f.dateFormat = "d MMM"
        return f
    }()

    /// e.g. "19 Jun"
    static func groupLabel(_ key: String) -> String { groupFormatter.string(from: date(key)) }

    /// e.g. "19 Jun"
    static func short(_ date: Date) -> String { shortFormatter.string(from: date) }
}

// MARK: - Session maths

enum Logic {
    static func nameKey(_ name: String) -> String { name.trimmed.lowercased() }

    /// Working (non warm-up) weights, e.g. "60, 70 kg". Empty if none.
    /// The kg and reps of each non warm-up set that has a kg value.
    /// Reps is an empty string when the set has no reps.
    static func setLabels(_ sets: [ExerciseSet]) -> [(kg: String, reps: String)] {
        sets.filter { !$0.warmup && !$0.kg.trimmed.isEmpty }.map { (kg: $0.kg.trimmed, reps: $0.reps.trimmed) }
    }

    /// Volume of one session: the sum of kg × reps over its non warm-up sets.
    /// A set with no number for kg or reps adds 0.
    static func volume(_ sets: [ExerciseSet]) -> Double {
        sets.filter { !$0.warmup }.reduce(0) { total, s in
            guard let kg = number(s.kg), let reps = number(s.reps) else { return total }
            return total + kg * reps
        }
    }

    private static func number(_ text: String) -> Double? {
        guard let v = Double(text.trimmed.replacingOccurrences(of: ",", with: ".")), v.isFinite else { return nil }
        return v
    }

    /// The heaviest non warm-up set: the highest kg. If two sets have the same
    /// kg, the one with more reps wins. Only sets with a number for kg and a
    /// reps number above 0 count. Nil if there are none.
    static func heaviestSet(_ sets: [ExerciseSet]) -> (kg: Double, reps: Double)? {
        sets
            .filter { !$0.warmup }
            .compactMap { s -> (kg: Double, reps: Double)? in
                guard let kg = number(s.kg), let reps = number(s.reps), reps > 0 else { return nil }
                return (kg, reps)
            }
            .max { a, b in a.kg != b.kg ? a.kg < b.kg : a.reps < b.reps }
    }

    /// Estimated one rep max, Epley formula: kg × (1 + reps / 30).
    /// A set of 1 rep returns its kg.
    static func estimatedOneRepMax(kg: Double, reps: Double) -> Double {
        reps <= 1 ? kg : kg * (1 + reps / 30)
    }
}

// MARK: - Trends

struct TrendSeries: Identifiable {
    let key: String
    let name: String
    let color: Color
    var id: String { key }
}

struct TrendPoint: Identifiable {
    let seriesKey: String
    let date: Date
    let kg: Double
    var id: String { seriesKey + "|" + String(date.timeIntervalSince1970) }
}

/// What each point on the Trends chart shows.
enum TrendMetric: String, CaseIterable, Identifiable {
    case oneRepMax = "1 rep max"
    case volume = "Volume"
    var id: String { rawValue }

    /// Label above the chart.
    var axisLabel: String {
        switch self {
        case .oneRepMax: "EST. 1RM KG"
        case .volume: "VOLUME KG"
        }
    }
}

struct TrendResult {
    let series: [TrendSeries]
    let points: [TrendPoint]
}

extension Logic {
    /// One point per exercise per day. If one exercise has more than one
    /// session on the same day, the sets of all of them are used together.
    /// - `.oneRepMax`: estimated one rep max of the heaviest working set.
    /// - `.volume`: sum of kg × reps over the working sets.
    /// A day is left out if no working set has a number for both kg and reps.
    /// `selected` is an exercise type id, or nil for one line per type.
    static func buildTrend(_ sessions: [Session], selected: UUID?, metric: TrendMetric) -> TrendResult {
        let filtered = selected == nil ? sessions : sessions.filter { $0.exerciseType?.id == selected }

        var names: [String: String] = [:]
        var sets: [String: [String: [ExerciseSet]]] = [:] // series -> day -> sets

        var typeNames: [String: String] = [:]
        for s in filtered {
            let key = s.exerciseType?.id.uuidString ?? "untitled"
            let name = s.exerciseType?.name.trimmed ?? ""
            typeNames[key] = name.isEmpty ? "Untitled exercise" : name
            sets[key, default: [:]][s.day, default: []] += s.sets ?? []
        }

        var values: [String: [String: Double]] = [:] // series -> day -> value
        for (key, days) in sets {
            for (day, daySets) in days {
                guard let top = heaviestSet(daySets) else { continue }
                values[key, default: [:]][day] = switch metric {
                case .oneRepMax: estimatedOneRepMax(kg: top.kg, reps: top.reps)
                case .volume: volume(daySets)
                }
                names[key] = typeNames[key]
            }
        }

        let keys = names.keys.sorted { names[$0]!.localizedCompare(names[$1]!) == .orderedAscending }
        var series: [TrendSeries] = []
        var points: [TrendPoint] = []
        for (i, key) in keys.enumerated() {
            let color = selected == nil ? Theme.seriesColors[i % Theme.seriesColors.count] : Theme.accent
            series.append(TrendSeries(key: key, name: names[key]!, color: color))
            for (day, oneRepMax) in values[key] ?? [:] {
                let value = (oneRepMax * 100).rounded() / 100
                points.append(TrendPoint(seriesKey: key, date: Day.date(day), kg: value))
            }
        }
        points.sort { $0.date < $1.date }
        return TrendResult(series: series, points: points)
    }
}
