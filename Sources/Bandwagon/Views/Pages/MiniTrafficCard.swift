import SwiftUI

struct MiniTrafficCard: View {
    let points: [HistoryPoint]
    var onOpen: (() -> Void)? = nil

    /// One derivation per frame, not one per read: this card's footer and its
    /// two bar rows touched the buckets ten times, and each touch rebuilt a
    /// 2,000-entry sample array.
    @State private var sampleCache = TrafficSampleCache()
    /// Measured height of the plot area. The bars scale to whatever the card was
    /// stretched to, so extra row height becomes a taller chart rather than padding.
    @State private var plotHeight: CGFloat = 116

    private var buckets: [DailyBucket] {
        sampleCache.buckets(for: points, range: .week).compactMap { bucket in
            guard case .day(let day) = bucket else { return nil }
            return day
        }
    }

    private var inboundTotal: Int {
        buckets.reduce(0) { saturatingAdd($0, $1.inbound) }
    }

    private var outboundTotal: Int {
        buckets.reduce(0) { saturatingAdd($0, $1.outbound) }
    }

    private var maxValue: Int {
        max(1, buckets.map { max($0.inbound, $0.outbound) }.max() ?? 0)
    }

    private var dayTotal: Int {
        buckets.reduce(0) { saturatingAdd($0, saturatingAdd($1.inbound, $1.outbound)) }
    }

    private var todayTotal: Int? {
        guard let last = buckets.last, Calendar.current.isDateInToday(last.day) else { return nil }
        return saturatingAdd(last.inbound, last.outbound)
    }

    private var dailyAverage: Int {
        guard !buckets.isEmpty else { return 0 }
        return dayTotal / buckets.count
    }

    var body: some View {
        Panel(padding: 20, fillsHeight: true) {
            VStack(alignment: .leading, spacing: 16) {
                header
                bars
                CardDivider()
                footer
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 9) {
            PanelHeader(title: "近 7 天流量") {
                if let onOpen {
                    PanelLink(title: "流量趋势", action: onOpen)
                        .help("打开流量趋势")
                }
            }
            HStack(spacing: 18) {
                legend("下载", value: inboundTotal, color: Theme.series2)
                legend("上传", value: outboundTotal, color: Theme.accent, dashed: true)
                Spacer(minLength: 0)
            }
        }
    }

    private func legend(_ title: String, value: Int, color: Color, dashed: Bool = false) -> some View {
        HStack(spacing: 6) {
            // The trend page's line sample, not a square: the dashed upload
            // encoding has to survive the trip to this card (L3).
            Path { path in
                path.move(to: CGPoint(x: 0, y: 2))
                path.addLine(to: CGPoint(x: 14, y: 2))
            }
            .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: dashed ? [4, 3] : []))
            .frame(width: 14, height: 4)
            Text(title)
                .font(Theme.label)
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(1)
            Text(TrafficChartData.valueLabel(value))
                .font(Theme.figure(12.5, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
    }

    private var bars: some View {
        HStack(alignment: .top, spacing: 8) {
            yScale
            VStack(spacing: 7) {
                ZStack(alignment: .bottom) {
                    Rectangle()
                        .fill(Theme.hairline)
                        .frame(height: 1)
                    HStack(alignment: .bottom, spacing: 8) {
                        ForEach(buckets) { bucket in
                            HStack(alignment: .bottom, spacing: 4) {
                                bar(height: barHeight(bucket.inbound), color: Theme.series2, highlighted: isToday(bucket.day))
                                bar(height: barHeight(bucket.outbound), color: Theme.accent, highlighted: isToday(bucket.day))
                            }
                            .frame(maxWidth: .infinity, alignment: .center)
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel("\(dayLabel(bucket.day))，下载 \(TrafficChartData.valueLabel(bucket.inbound))，上传 \(TrafficChartData.valueLabel(bucket.outbound))")
                        }
                    }
                    .frame(height: plotHeight, alignment: .bottom)
                }
                // minHeight holds the chart at its original size when the card is not in a
                // row to fill — alone in a ScrollView the proposal is unbounded, and
                // without the floor the plot would collapse to nothing.
                .frame(minHeight: 116, maxHeight: .infinity, alignment: .bottom)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { plotHeight = $0 }
                // The date is already in each bar's VoiceOver label; reading the row
                // again would announce every date twice.
                HStack(spacing: 6) {
                    ForEach(buckets) { bucket in
                        Text(dayLabel(bucket.day))
                            .font(Theme.ui(11, weight: isToday(bucket.day) ? .semibold : .medium))
                            .foregroundStyle(isToday(bucket.day) ? AnyShapeStyle(Color.primary) : AnyShapeStyle(Theme.secondaryText))
                            .monospacedDigit()
                            .frame(maxWidth: .infinity)
                    }
                }
                .accessibilityHidden(true)
            }
        }
    }

    /// Y scale for the mini chart: max, half, and zero in the trend page's
    /// axis units. The card used to draw bars against nothing, so a short
    /// today bar read as a collapse in traffic; a scale makes the heights
    /// legible. Values, not gridlines: the card is too small for both.
    private var yScale: some View {
        VStack(spacing: 0) {
            scaleLabel(TrafficChartData.axisLabel(Double(maxValue)))
            Spacer(minLength: 0)
            scaleLabel(TrafficChartData.axisLabel(Double(maxValue) / 2))
            Spacer(minLength: 0)
            scaleLabel("0")
        }
        .frame(width: 40, height: plotHeight, alignment: .trailing)
        .accessibilityHidden(true)
    }

    private func scaleLabel(_ text: String) -> some View {
        Text(text)
            .font(Theme.ui(11, weight: .medium))
            .foregroundStyle(Theme.secondaryText)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.75)
    }

    private var footer: some View {
        HStack(spacing: 18) {
            stat(
                title: todayTotal != nil ? "今日" : "最新一天",
                value: TrafficChartData.valueLabel(todayTotal ?? lastDayTotal)
            )
            Spacer(minLength: 8)
            stat(title: "日均", value: TrafficChartData.valueLabel(dailyAverage))
        }
    }

    private var lastDayTotal: Int {
        guard let last = buckets.last else { return 0 }
        return saturatingAdd(last.inbound, last.outbound)
    }

    private func stat(title: String, value: String) -> some View {
        HStack(spacing: 6) {
            Text(title)
                .font(Theme.label)
                .foregroundStyle(Theme.secondaryText)
            Text(value)
                .font(Theme.figure(12.5, weight: .medium))
        }
    }

    /// Flat bars, rounded only at the top. 12pt wide: at 9 the pairs read as
    /// pinstripes beside the clients card, and the chart had no weight of its
    /// own. The partial current day is drawn lighter so its short bar reads
    /// as "not over yet" rather than as a drop in traffic — 0.7, not 0.45:
    /// at 0.45 the today pair looked greyed out, a rendering fault rather
    /// than a deliberate dimming. The "今日" label already names the partial
    /// day, so the dimming only needs to whisper.
    private func bar(height: CGFloat, color: Color, highlighted: Bool) -> some View {
        UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3, style: .continuous)
            .fill(color.opacity(highlighted ? 0.7 : 1))
            .frame(width: 12, height: height)
    }

    private func barHeight(_ value: Int) -> CGFloat {
        let ratio = Double(value) / Double(maxValue)
        return max(3, CGFloat(ratio) * plotHeight)
    }

    private func isToday(_ date: Date) -> Bool {
        Calendar.current.isDateInToday(date)
    }

    private func dayLabel(_ date: Date) -> String {
        // The newest bar covers a partial day. Left as a bare date the short bar
        // reads as a collapse in traffic, so it is named for what it actually is.
        if isToday(date) { return "今日" }
        return DateFormats.string("M/d", date)
    }

    private func saturatingAdd(_ lhs: Int, _ rhs: Int) -> Int {
        let (result, overflow) = lhs.addingReportingOverflow(rhs)
        return overflow ? Int.max : result
    }
}