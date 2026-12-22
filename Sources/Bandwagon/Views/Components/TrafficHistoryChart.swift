import Charts
import SwiftUI

struct TrafficHistoryChart: View {
    let points: [HistoryPoint]

    @State private var range: TrafficRange = .week
    @State private var hoveredDate: Date?
    @State private var sampleCache = TrafficSampleCache()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var visibleBuckets: [TrafficBucket] {
        sampleCache.buckets(for: points, range: range)
    }

    private var summary: TrafficSummary {
        TrafficChartData.summary(for: visibleBuckets)
    }

    private var yMaximum: Double {
        max(1, Double(summary.peak) * 1.18)
    }

    private var xAxisDates: [Date] {
        sampleCache.axisDates(for: points, range: range)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            summaryRow
            focusRow
            chart
        }
        .onChange(of: range) {
            hoveredDate = nil
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 20) {
            PanelHeader(title: "流量趋势", subtitle: chartHint)
            Spacer()
            Picker("时间范围", selection: $range) {
                ForEach(TrafficRange.allCases) { item in
                    Text(item.rawValue).tag(item)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .frame(width: 300, height: Theme.controlHeight)
        }
    }

    private var summaryRow: some View {
        HStack(spacing: 0) {
            TrafficMetric(
                title: "区间下载",
                value: TrafficChartData.valueLabel(summary.inboundTotal),
                color: Theme.chartDownload
            )
            StatDivider(height: 38)
            TrafficMetric(
                title: "区间上传",
                value: TrafficChartData.valueLabel(summary.outboundTotal),
                color: Theme.chartUpload
            )
            StatDivider(height: 38)
            TrafficMetric(
                title: "单日/时段峰值",
                value: TrafficChartData.valueLabel(summary.combinedPeak),
                color: nil
            )
            StatDivider(height: 38)
            TrafficMetric(
                title: averageTitle,
                value: TrafficChartData.valueLabel(perBucketAverage),
                color: nil
            )
        }
    }

    private var perBucketAverage: Int {
        guard !visibleBuckets.isEmpty else { return 0 }
        let combined = summary.inboundTotal.addingReportingOverflow(summary.outboundTotal)
        guard !combined.overflow else { return 0 }
        return combined.partialValue / visibleBuckets.count
    }

    private var averageTitle: String {
        switch range {
        case .day: return "时段均量"
        case .week, .month: return "日均"
        case .all: return "月均"
        }
    }

    @ViewBuilder
    private var focusRow: some View {
        if let bucket = focusedBucket {
            FocusCard(bucket: bucket, range: range, isHovering: hoveredDate != nil)
        }
    }

    private var chart: some View {
        Chart {
            ForEach(visibleBuckets) { bucket in
                AreaMark(
                    x: .value("时间", bucket.date),
                    yStart: .value("基线", 0),
                    yEnd: .value("下载", Double(bucket.inbound))
                )
                .foregroundStyle(Theme.downloadArea)
                .interpolationMethod(.linear)

                AreaMark(
                    x: .value("时间", bucket.date),
                    yStart: .value("基线", 0),
                    yEnd: .value("上传", Double(bucket.outbound))
                )
                .foregroundStyle(Theme.uploadArea)
                .interpolationMethod(.linear)
            }

            ForEach(visibleBuckets) { bucket in
                LineMark(
                    x: .value("时间", bucket.date),
                    y: .value("下载", Double(bucket.inbound)),
                    series: .value("方向", "下载")
                )
                .foregroundStyle(Theme.chartDownload)
                .lineStyle(StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                .interpolationMethod(.linear)

                LineMark(
                    x: .value("时间", bucket.date),
                    y: .value("上传", Double(bucket.outbound)),
                    series: .value("方向", "上传")
                )
                .foregroundStyle(Theme.chartUpload)
                .lineStyle(StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                .interpolationMethod(.linear)

                if let hoveredDate, abs(hoveredDate.timeIntervalSince(bucket.date)) < 1 {
                    RuleMark(x: .value("选中时间", bucket.date))
                        .foregroundStyle(Color.primary.opacity(0.34))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))

                    PointMark(
                        x: .value("时间", bucket.date),
                        y: .value("下载", Double(bucket.inbound))
                    )
                    .symbolSize(96)
                    .foregroundStyle(Theme.chartDownload.opacity(0.22))

                    PointMark(
                        x: .value("时间", bucket.date),
                        y: .value("下载", Double(bucket.inbound))
                    )
                    .symbolSize(36)
                    .foregroundStyle(Theme.chartDownload)

                    PointMark(
                        x: .value("时间", bucket.date),
                        y: .value("上传", Double(bucket.outbound))
                    )
                    .symbolSize(96)
                    .foregroundStyle(Theme.chartUpload.opacity(0.22))

                    PointMark(
                        x: .value("时间", bucket.date),
                        y: .value("上传", Double(bucket.outbound))
                    )
                    .symbolSize(36)
                    .foregroundStyle(Theme.chartUpload)
                }
            }
        }
        .chartYScale(domain: 0...yMaximum)
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 5)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1))
                    .foregroundStyle(Theme.border)
                if let bytes = value.as(Double.self) {
                    AxisValueLabel {
                        Text(TrafficChartData.axisLabel(bytes))
                            .font(Theme.ui(11, weight: .medium))
                            .foregroundStyle(Theme.secondaryText)
                            .monospacedDigit()
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: xAxisDates) { _ in
                AxisTick(stroke: StrokeStyle(lineWidth: 1))
                    .foregroundStyle(Color.primary.opacity(0.14))
            }
        }
        .chartPlotStyle { plot in
            plot.overlay(alignment: .bottom) {
                Rectangle()
                    .fill(Theme.border)
                    .frame(height: 1)
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geometry in
                ZStack(alignment: .topLeading) {
                    xAxisLabels(proxy: proxy, geometry: geometry)
                    Rectangle()
                        .fill(.clear)
                        .contentShape(Rectangle())
                        .onContinuousHover { phase in
                            switch phase {
                            case let .active(location):
                                guard let anchor = proxy.plotFrame else { return }
                                let frame = geometry[anchor]
                                guard frame.contains(location) else {
                                    hoveredDate = nil
                                    return
                                }
                                let plotX = location.x - frame.origin.x
                                guard let date: Date = proxy.value(atX: plotX) else { return }
                                let nearest = nearestBucketDate(to: date)
                                if hoveredDate != nearest { hoveredDate = nearest }
                            case .ended:
                                hoveredDate = nil
                            }
                        }
                }
            }
        }
        .padding(.trailing, 10)
        .padding(.bottom, 20)
        .frame(height: 300)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: range)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(chartAccessibilityLabel)
    }

    private var chartAccessibilityLabel: String {
        let span: String
        switch range {
        case .day: span = "过去 24 小时"
        case .week: span = "近 7 天"
        case .month: span = "近 30 天"
        case .all: span = "全部时间"
        }
        return "\(span)流量趋势，下载共 \(TrafficChartData.valueLabel(summary.inboundTotal))，上传共 \(TrafficChartData.valueLabel(summary.outboundTotal))，\(averageTitle) \(TrafficChartData.valueLabel(perBucketAverage))"
    }

    private func axisDate(_ date: Date) -> String {
        switch range {
        case .day:
            return DateFormats.string("HH:mm", date)
        case .week, .month:
            if Calendar.current.isDateInToday(date) { return "今日" }
            return DateFormats.string(range == .week ? "M/d E" : "M/d", date)
        case .all:
            return DateFormats.string("yyyy/M", date)
        }
    }

    @ViewBuilder
    private func xAxisLabels(proxy: ChartProxy, geometry: GeometryProxy) -> some View {
        if let anchor = proxy.plotFrame {
            let frame = geometry[anchor]
            ForEach(xAxisDates, id: \.self) { date in
                if let x = proxy.position(forX: date) {
                    Text(axisDate(date))
                        .font(Theme.ui(11, weight: .medium))
                        .foregroundStyle(Theme.secondaryText)
                        .monospacedDigit()
                        .position(
                            x: min(max(frame.origin.x + x, 24), geometry.size.width),
                            y: frame.maxY + 10
                        )
                }
            }
        }
    }

    private var chartHint: String {
        switch range {
        case .day:
            return "每小时使用量"
        case .week:
            return "每天使用量"
        case .month:
            return "每天使用量"
        case .all:
            return "每月使用量"
        }
    }

    private var focusedBucket: TrafficBucket? {
        if let hoveredDate {
            return nearestBucket(to: hoveredDate)
        }
        return visibleBuckets.last
    }

    private func nearestBucket(to date: Date) -> TrafficBucket? {
        visibleBuckets.min {
            abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date))
        }
    }

    private func nearestBucketDate(to date: Date) -> Date {
        let candidates = visibleBuckets.map(\.date)
        return candidates.min {
            abs($0.timeIntervalSince(date)) < abs($1.timeIntervalSince(date))
        } ?? date
    }
}

private struct FocusCard: View {
    let bucket: TrafficBucket
    let range: TrafficRange
    var isHovering: Bool = false

    private var title: String {
        switch range {
        case .day: "时段"
        case .week: "日期"
        case .month: "日期"
        case .all: "月份"
        }
    }

    private var detail: String {
        switch range {
        case .day: DateFormats.string("M月d日 HH:mm", bucket.date)
        case .week, .month:
            Calendar.current.isDateInToday(bucket.date)
                ? "今日"
                : DateFormats.string("M月d日", bucket.date)
        case .all: DateFormats.string("yyyy年M月", bucket.date)
        }
    }

    private var combinedBytes: Int {
        let (sum, overflow) = bucket.inbound.addingReportingOverflow(bucket.outbound)
        return overflow ? Int.max : sum
    }

    var body: some View {
        HStack(spacing: 18) {
            HStack(spacing: 8) {
                Text(title)
                    .font(Theme.label)
                    .foregroundStyle(Theme.secondaryText)
                Text(detail)
                    .font(Theme.figure(13, weight: .semibold))
                if isHovering {
                    Text("悬停")
                        .font(Theme.ui(11, weight: .medium))
                        .foregroundStyle(Theme.accent)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(Theme.sidebarSelection, in: Capsule())
                }
            }
            Spacer()
            TrafficLegendValue(
                title: "下载",
                value: TrafficChartData.valueLabel(bucket.inbound),
                color: Theme.chartDownload
            )
            TrafficLegendValue(
                title: "上传",
                value: TrafficChartData.valueLabel(bucket.outbound),
                color: Theme.chartUpload
            )
            HStack(spacing: 6) {
                Text("合计")
                    .font(Theme.label)
                    .foregroundStyle(Theme.secondaryText)
                Text(TrafficChartData.valueLabel(combinedBytes))
                    .font(Theme.figure(13))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
    }
}

private struct TrafficMetric: View {
    let title: String
    let value: String
    let color: Color?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                if let color {
                    Circle()
                        .fill(color)
                        .frame(width: 7.5, height: 7.5)
                }
                Text(title)
                    .font(Theme.label)
                    .foregroundStyle(Theme.secondaryText)
                    .lineLimit(1)
            }
            Text(value)
                .font(Theme.number(20))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 4)
    }
}

private struct TrafficLegendValue: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 7.5, height: 7.5)
            Text(title)
                .font(Theme.label)
                .foregroundStyle(Theme.secondaryText)
            Text(value)
                .font(Theme.figure(13))
        }
    }
}
