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
    /// Hovered day bucket for instant per-day inspection right on the overview card.
    @State private var hoveredDay: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var buckets: [DailyBucket] {
        sampleCache.buckets(for: points, range: .week).compactMap { bucket in
            guard case .day(let day) = bucket else { return nil }
            return day
        }
    }

    private var hoveredBucket: DailyBucket? {
        guard let hoveredDay else { return nil }
        return buckets.first { Calendar.current.isDate($0.day, inSameDayAs: hoveredDay) }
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

    /// Axis ceiling rounded to a whole step; bars scale to it so the
    /// labels (ceiling, half, zero) are round figures.
    private var axisMaximum: Double {
        TrafficChartData.niceAxisMaximum(Double(maxValue))
    }

    private var dayTotal: Int {
        buckets.reduce(0) { saturatingAdd($0, saturatingAdd($1.inbound, $1.outbound)) }
    }

    /// Busiest single day in the window, combined directions. The footer
    /// used to repeat the hero's 今日/日均; peak and week total are the
    /// figures this card can add instead (Batch H).
    private var peakDay: DailyBucket? {
        buckets.max {
            saturatingAdd($0.inbound, $0.outbound) < saturatingAdd($1.inbound, $1.outbound)
        }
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
                if let bucket = hoveredBucket {
                    Text(dayLabel(bucket.day))
                        .font(Theme.ui(12, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                    legend("下载", value: bucket.inbound, color: Theme.series2)
                    legend("上传", value: bucket.outbound, color: Theme.accent, dashed: true)
                } else {
                    legend("下载", value: inboundTotal, color: Theme.series2)
                    legend("上传", value: outboundTotal, color: Theme.accent, dashed: true)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func legend(_ title: String, value: Int, color: Color, dashed: Bool = false) -> some View {
        HStack(spacing: 6) {
            // A miniature of the bars below, not a line sample: the legend
            // should speak the chart's own language (Batch J). Upload keeps
            // its dashed identity as a hollow swatch.
            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                .fill(dashed ? color.opacity(0.35) : color)
                .overlay(
                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                        .strokeBorder(color, lineWidth: dashed ? 1 : 0)
                )
                .frame(width: 10, height: 10)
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
                    // Half-height gridline so bar heights have a reference
                    // besides the axis labels (Batch J).
                    Rectangle()
                        .fill(Theme.hairline.opacity(0.7))
                        .frame(height: 1)
                        .offset(y: -plotHeight / 2)
                    HStack(alignment: .bottom, spacing: 8) {
                        ForEach(buckets) { bucket in
                            let isHovered = hoveredBucket?.id == bucket.id
                            HStack(alignment: .bottom, spacing: 4) {
                                bar(height: barHeight(bucket.inbound), color: Theme.series2, highlighted: isToday(bucket.day))
                                bar(height: barHeight(bucket.outbound), color: Theme.accent, highlighted: isToday(bucket.day))
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                            .padding(.horizontal, 2)
                            .background(
                                isHovered ? Theme.rowHover : Color.clear,
                                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                            )
                            .contentShape(Rectangle())
                            .onHover { hovering in
                                if hovering {
                                    hoveredDay = bucket.day
                                } else if hoveredDay == bucket.day {
                                    hoveredDay = nil
                                }
                            }
                            .onTapGesture {
                                onOpen?()
                            }
                            .animation(reduceMotion ? nil : .easeOut(duration: 0.10), value: isHovered)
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
                        let active = hoveredBucket?.id == bucket.id || isToday(bucket.day)
                        Text(dayLabel(bucket.day))
                            .font(Theme.ui(11, weight: active ? .semibold : .medium))
                            .foregroundStyle(
                                hoveredBucket?.id == bucket.id
                                    ? AnyShapeStyle(Theme.accent)
                                    : (isToday(bucket.day) ? AnyShapeStyle(Color.primary) : AnyShapeStyle(Theme.secondaryText))
                            )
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
            scaleLabel(TrafficChartData.axisLabel(axisMaximum))
            Spacer(minLength: 0)
            scaleLabel(TrafficChartData.axisLabel(axisMaximum / 2))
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
            if let bucket = hoveredBucket {
                stat(
                    title: "\(dayLabel(bucket.day))合计",
                    value: TrafficChartData.valueLabel(saturatingAdd(bucket.inbound, bucket.outbound))
                )
            } else if let peakDay {
                stat(
                    title: "峰值日 \(dayLabel(peakDay.day))",
                    value: TrafficChartData.valueLabel(saturatingAdd(peakDay.inbound, peakDay.outbound))
                )
            }
            Spacer(minLength: 8)
            stat(title: "7 天合计", value: TrafficChartData.valueLabel(dayTotal))
        }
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

    /// Bars rounded only at the top, 10pt wide with a vertical gradient
    /// (full strength at the cap, easing toward the baseline) so the pair
    /// reads as one measured column instead of two flat slabs (Batch J).
    /// The partial current day keeps full colour but gains a ring, so its
    /// short bar reads as "still counting" rather than faded out.
    private func bar(height: CGFloat, color: Color, highlighted: Bool) -> some View {
        UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [color, color.opacity(0.72)],
                    startPoint: .top, endPoint: .bottom
                )
            )
            .overlay(
                UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4, style: .continuous)
                    .strokeBorder(color, lineWidth: highlighted ? 1.5 : 0)
            )
            .frame(width: 10, height: height)
    }

    private func barHeight(_ value: Int) -> CGFloat {
        let ratio = Double(value) / axisMaximum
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
