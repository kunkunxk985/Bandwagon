import AppKit
import SwiftUI

struct VPSView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var selectedTab: ContentView.Tab
    @State private var copiedSpecID: String?
    @State private var hoveredSpecID: String?

    init(selectedTab: Binding<ContentView.Tab>) {
        _selectedTab = selectedTab
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                PageHeader(title: "服务器") {
                    if let bwh, bwh.usedBytes != nil {
                        StatusPill(title: bwh.healthLabel, tone: bwh.healthTone)
                    }
                }
                .pageHeaderInsets()

                pageContent
                    .padding(.horizontal, Theme.pagePadding)
                    .padding(.bottom, Theme.pagePadding)
                    .modifier(CenterWhenShort(enabled: bwh?.usedBytes == nil && !showsLoadingSkeleton, reserving: Theme.pageHeaderHeight))
            }
        }
        .scrollEdgeEffectHidden(for: .top)
        .ignoresSafeArea(.container, edges: .top)
        .navigationTitle("服务器")
    }

    private var showsLoadingSkeleton: Bool {
        model.settings.bwhReady &&
        model.bwhLoading &&
        bwh?.usedBytes == nil &&
        bwh?.error == nil
    }

    private var pageContent: some View {
        VStack(alignment: .leading, spacing: Theme.gap) {
            if !model.settings.bwhReady {
                StatusCard(
                    title: "尚未配置 Bandwagon",
                    message: "请先添加 VEID 与 API Key。",
                    icon: "server.rack",
                    tint: .secondary,
                    action: { selectedTab = .settings },
                    actionTitle: "前往设置"
                )
            } else if bwh?.usedBytes != nil {
                // Keep the last good numbers on screen; a failure is a banner,
                // not a reason to blank the page.
                if let error = bwh?.error {
                    BandwagonFailureBanner(error: error, selectedTab: $selectedTab)
                }
                loadedSections
            } else if let error = bwh?.error {
                let failure = ServiceFailure(service: "Bandwagon", error: error, needsSettings: model.bwhNeedsSettings)
                StatusCard(
                    title: failure.title,
                    message: failure.message,
                    icon: failure.icon,
                    tint: Theme.pillWarningText,
                    action: { failure.resolve(goToSettings: { selectedTab = .settings }, retry: { await model.load() }) },
                    actionTitle: failure.actionTitle
                )
            } else if showsLoadingSkeleton {
                VPSLoadingSkeleton()
            } else {
                StatusCard(
                    title: "正在读取 Bandwagon",
                    message: "正在获取套餐、规格与流量信息…",
                    icon: "antenna.radiowaves.left.and.right",
                    tint: .secondary
                )
            }
        }
    }

    /// Usage hero, then the traffic trend, then system specs. Stack spacing stays
    /// at zero so a missing chart does not open a second gap under the hero.
    private var loadedSections: some View {
        VStack(alignment: .leading, spacing: 0) {
            heroCard
            if let points = model.overview.bwhHistory, !points.isEmpty {
                historyCard(points: points)
                    .padding(.top, 20)
            }
            systemCard
                .padding(.top, model.overview.bwhHistory?.isEmpty == false ? Theme.gap : 20)
        }
    }

    // MARK: - 用量概览

    /// Same middle stats as the overview hero, from the same sources.
    private var heroToday: String? {
        guard let points = model.overview.bwhHistory,
              let total = TrafficChartData.todayTotal(from: points) else { return nil }
        return TrafficChartData.valueLabel(total)
    }

    private var heroDailyAverage: String? {
        guard let forecast = model.forecast else { return nil }
        return TrafficChartData.valueLabel(forecast.dailyAverageBytes)
    }

    private var heroCard: some View {
        let progress = (bwh?.usedPercent ?? 0) / 100
        return Panel(padding: 24) {
            VStack(alignment: .leading, spacing: 20) {
                UsageHero(
                    progress: progress,
                    percentage: ByteFormat.percent(bwh?.usedPercent),
                    used: ByteFormat.string(bwh?.usedBytes),
                    quota: ByteFormat.string(bwh?.quotaBytes),
                    remaining: ByteFormat.string(remaining),
                    reset: ByteFormat.daysLeft(resetAt: bwh?.resetAt),
                    resetDate: ByteFormat.resetDate(bwh?.resetAt),
                    tint: UsageRing.color(for: progress, forecast: model.forecast?.verdict),
                    today: heroToday,
                    dailyAverage: heroDailyAverage
                )
                if let forecast = model.forecast {
                    CardDivider()
                    ForecastStrip(forecast: forecast)
                }
            }
        }
    }

    // MARK: - 系统概况

    /// Spec sheet: label-over-value cells in three columns, rows split by hairlines.
    /// Three across, not two: the two-column sheet left half the card empty.
    /// Health stays beside the page title; host, IP, and location live in these cells.
    private var systemCard: some View {
        let rows = stride(from: 0, to: specItems.count, by: 3).map { start in
            Array(specItems[start..<min(start + 3, specItems.count)])
        }
        return Panel(padding: 0) {
            PanelHeader(title: "系统概况")
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 4)

            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                if index > 0 {
                    CardDivider()
                        .padding(.horizontal, 20)
                }
                HStack(alignment: .top, spacing: 20) {
                    ForEach(row) { item in
                        specCell(item)
                    }
                    // Pad a short last row with clear cells so its columns
                    // stay on the same grid as the full rows.
                    ForEach(0..<(3 - row.count), id: \.self) { _ in
                        Color.clear.frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
            }
        }
    }

    private func specCell(_ item: SpecRow) -> some View {
        let copyable = item.fraction == nil
        let isHovered = hoveredSpecID == item.id
        let isCopied = copiedSpecID == item.id
        return ZStack(alignment: .topTrailing) {
            InfoCell(icon: item.icon, title: item.title, value: item.value, barFraction: item.fraction)
            if copyable {
                Button {
                    copySpec(item)
                } label: {
                    Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(isCopied ? ClientState.online.swiftColor : Theme.secondaryText)
                        .frame(width: 24, height: 24)
                        .background(Theme.controlSurface, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .opacity(isHovered || isCopied ? 1 : 0)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: isHovered)
                .help("复制\(item.title)")
                .accessibilityLabel("复制\(item.title)")
            }
        }
        .contentShape(Rectangle())
        .onHover { hovering in
            if hovering {
                hoveredSpecID = item.id
            } else if hoveredSpecID == item.id {
                hoveredSpecID = nil
            }
        }
        .contextMenu {
            Button("复制\(item.title)") {
                copySpec(item)
            }
        }
    }

    private func copySpec(_ item: SpecRow) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(item.value, forType: .string)
        copiedSpecID = item.id
        model.showToast("已复制\(item.title)")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) {
            if copiedSpecID == item.id { copiedSpecID = nil }
        }
    }

    private var specItems: [SpecRow] {
        var items: [SpecRow] = []
        appendSpecRow(&items, icon: "globe", title: "位置", value: bwh?.location)
        appendSpecRow(&items, icon: "network", title: "IP 地址", value: heroIP)
        appendSpecRow(&items, icon: "point.3.connected.trianglepath.dotted", title: "节点", value: bwh?.node)
        appendSpecRow(&items, icon: "desktopcomputer", title: "系统", value: bwh?.os)
        appendSpecRow(&items, icon: "shippingbox", title: "套餐", value: bwh?.plan)
        appendSpecRow(&items, icon: "cpu", title: "虚拟化", value: bwh?.vmType)
        if let ramLabel = usageLabel(total: bwh?.ramBytes, used: bwh?.ramUsedBytes) {
            items.append(SpecRow(
                icon: "memorychip",
                title: "内存",
                value: ramLabel,
                fraction: usageFraction(total: bwh?.ramBytes, used: bwh?.ramUsedBytes)
            ))
        }
        if let diskLabel = usageLabel(total: bwh?.diskBytes, used: bwh?.diskUsedBytes) {
            items.append(SpecRow(
                icon: "internaldrive",
                title: "磁盘",
                value: diskLabel,
                fraction: usageFraction(total: bwh?.diskBytes, used: bwh?.diskUsedBytes)
            ))
        }
        return items
    }

    private func historyCard(points: [HistoryPoint]) -> some View {
        Panel(padding: 20) {
            TrafficHistoryChart(points: points)
        }
    }

    // MARK: - 数据辅助

    private var bwh: BWHOverview? { model.overview.bwh }

    private var remaining: Int? {
        guard let used = bwh?.usedBytes, let quota = bwh?.quotaBytes else { return nil }
        return max(0, quota - used)
    }

    private var heroIP: String? {
        guard let ip = bwh?.ip, !ip.isEmpty else { return nil }
        return ip
    }
}
