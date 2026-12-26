import Charts
import SwiftData
import SwiftUI

struct TrendsView: View {
    @Query private var sessions: [Session]
    @Query(sort: \ExerciseType.name) private var types: [ExerciseType]

    /// nil = all exercises.
    @State private var selectedType: UUID?
    @State private var rawSelectedDate: Date?
    @State private var metric: TrendMetric = .oneRepMax

    var body: some View {
        let trend = Logic.buildTrend(sessions, selected: selectedType, metric: metric)

        NavigationStack {
            ScrollView {
                ScreenHeader(title: "Trends")

                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 10) {
                        typeMenu
                        metricMenu
                    }

                    if trend.points.isEmpty {
                        Text("No data yet. Log some sets to see your trends.")
                            .font(.system(size: 15))
                            .foregroundStyle(Theme.fg3)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 60)
                    } else {
                        chartCard(trend)
                    }
                }
                .padding(.horizontal, 16)
            }
            .background(Theme.bg0)
            .toolbarVisibility(.hidden, for: .navigationBar)
        }
    }

    private var typeMenu: some View {
        Menu {
            Picker("Exercise", selection: Binding(
                get: { selectedType },
                set: { selectedType = $0; rawSelectedDate = nil }
            )) {
                Text("All exercises").tag(UUID?.none)
                ForEach(types.sorted { $0.name.localizedCompare($1.name) == .orderedAscending }) { t in
                    Text(t.name).tag(UUID?.some(t.id))
                }
            }
        } label: {
            HStack {
                Text(types.first { $0.id == selectedType }?.name ?? "All exercises")
                    .foregroundStyle(Theme.fg1)
                Spacer()
                Image(systemName: "chevron.down")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            }
            .font(.system(size: 16, weight: .medium))
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .card()
        }
    }

    private var metricMenu: some View {
        Menu {
            Picker("Measure", selection: Binding(
                get: { metric },
                set: { metric = $0; rawSelectedDate = nil }
            )) {
                ForEach(TrendMetric.allCases) { m in
                    Text(m.rawValue).tag(m)
                }
            }
        } label: {
            HStack(spacing: 8) {
                Text(metric.rawValue)
                    .foregroundStyle(Theme.fg1)
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            }
            .font(.system(size: 16, weight: .medium))
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .card()
        }
        .fixedSize()
    }

    private func chartCard(_ trend: TrendResult) -> some View {
        let single = trend.series.count == 1
        let colors = Dictionary(uniqueKeysWithValues: trend.series.map { ($0.key, $0.color) })
        let names = Dictionary(uniqueKeysWithValues: trend.series.map { ($0.key, $0.name) })
        let selectedDate = nearestDate(to: rawSelectedDate, in: trend.points)
        let selectedPoints = trend.points.filter { $0.date == selectedDate }

        return VStack(alignment: .leading, spacing: 8) {
            Text(metric.axisLabel)
                .font(.system(size: 11, weight: .semibold))
                .tracking(1.5)
                .foregroundStyle(Theme.fg3)

            Chart {
                if single {
                    ForEach(trend.points) { p in
                        AreaMark(x: .value("Date", p.date, unit: .day), y: .value("KG", p.kg))
                            .interpolationMethod(.monotone)
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [Theme.accent.opacity(0.22), Theme.accent.opacity(0)],
                                    startPoint: .top, endPoint: .bottom
                                )
                            )
                    }
                }
                ForEach(trend.points) { p in
                    LineMark(
                        x: .value("Date", p.date, unit: .day),
                        y: .value("KG", p.kg),
                        series: .value("Exercise", p.seriesKey)
                    )
                    .interpolationMethod(.monotone)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .foregroundStyle(colors[p.seriesKey] ?? Theme.accent)

                    PointMark(x: .value("Date", p.date, unit: .day), y: .value("KG", p.kg))
                        .foregroundStyle(colors[p.seriesKey] ?? Theme.accent)
                        .symbolSize(p.date == selectedDate ? 90 : 40)
                }
                if let selectedDate {
                    RuleMark(x: .value("Date", selectedDate, unit: .day))
                        .foregroundStyle(Theme.border2)
                        .annotation(position: .top, spacing: 4, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                            tooltip(date: selectedDate, points: selectedPoints, colors: colors, names: names)
                        }
                }
            }
            .chartXScale(range: .plotDimension(padding: 24))
            .chartOverlay { proxy in
                // Tap or drag to pick a day. The tooltip stays after the finger lifts.
                GeometryReader { geo in
                    Rectangle()
                        .fill(.clear)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0).onChanged { drag in
                                guard let plot = proxy.plotFrame else { return }
                                let x = drag.location.x - geo[plot].origin.x
                                if let date: Date = proxy.value(atX: x) { rawSelectedDate = date }
                            }
                        )
                }
            }
            .chartXAxis {
                AxisMarks(values: axisDates(trend.points)) { value in
                    AxisValueLabel {
                        if let d = value.as(Date.self) {
                            Text(Day.short(d)).foregroundStyle(Theme.fg3)
                        }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading) { _ in
                    AxisGridLine().foregroundStyle(Theme.border1)
                    AxisValueLabel().foregroundStyle(Theme.fg3)
                }
            }
            .frame(height: 320)

            if !single {
                FlowLegend(series: trend.series)
                    .padding(.top, 6)
            }
        }
        .padding(16)
        .card()
    }

    private func tooltip(date: Date, points: [TrendPoint], colors: [String: Color], names: [String: String]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Day.short(date))
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.fg2)
            ForEach(points) { p in
                HStack(spacing: 6) {
                    Circle().fill(colors[p.seriesKey] ?? Theme.accent).frame(width: 7, height: 7)
                    Text(names[p.seriesKey] ?? "").foregroundStyle(Theme.fg2)
                    Text("\(p.kg.formatted(.number.precision(.fractionLength(0...2)))) kg")
                        .foregroundStyle(Theme.fg1)
                        .fontWeight(.semibold)
                }
                .font(.system(size: 12))
            }
        }
        .padding(10)
        .background(Theme.bg4, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Theme.border2))
    }

    /// Up to 4 axis labels, all on days that have data, spread evenly.
    private func axisDates(_ points: [TrendPoint]) -> [Date] {
        let days = Array(Set(points.map(\.date))).sorted()
        guard days.count > 4 else { return days }
        return (0..<4).map { days[Int((Double($0) * Double(days.count - 1) / 3).rounded())] }
    }

    /// Snap a touched date to the closest day that has a data point.
    private func nearestDate(to date: Date?, in points: [TrendPoint]) -> Date? {
        guard let date else { return nil }
        return points.map(\.date).min { abs($0.timeIntervalSince(date)) < abs($1.timeIntervalSince(date)) }
    }
}

/// Legend that wraps onto more lines when it runs out of width.
private struct FlowLegend: View {
    let series: [TrendSeries]

    var body: some View {
        FlowLayout(spacing: 12) {
            ForEach(series) { s in
                HStack(spacing: 6) {
                    Circle().fill(s.color).frame(width: 8, height: 8)
                    Text(s.name).font(.system(size: 12)).foregroundStyle(Theme.fg2)
                }
            }
        }
    }
}

private struct FlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for v in subviews {
            let size = v.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width {
                x = 0
                y += rowHeight + 6
                rowHeight = 0
            }
            x += size.width + spacing
            maxX = max(maxX, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxX, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for v in subviews {
            let size = v.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + 6
                rowHeight = 0
            }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
