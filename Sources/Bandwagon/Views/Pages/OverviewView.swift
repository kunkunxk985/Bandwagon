import AppKit
import SwiftUI

struct OverviewView: View {
    @Environment(AppModel.self) private var model
    @Binding var selectedTab: ContentView.Tab

    init(selectedTab: Binding<ContentView.Tab>) {
        _selectedTab = selectedTab
    }

    var body: some View {
        // The header scrolls with the page. Pinned outside the scroll view it ran
        // wider than the panels whenever the system shows legacy scroll bars.
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                PageHeader(title: "总览") {
                    headerFacts
                }
                .pageHeaderInsets()

                // 20 after the hero, then the shared 16 panel rhythm.
                VStack(alignment: .leading, spacing: Theme.gap) {
                    bwhSection
                        .padding(.bottom, 4)
                    xuiSection
                    activitySection
                    serverSummarySection
                }
                .padding(.horizontal, Theme.pagePadding)
                .padding(.bottom, Theme.pagePadding)
                .modifier(CenterWhenShort(enabled: !pageHasSubstance, reserving: Theme.pageHeaderHeight))
            }
        }
        .navigationTitle("总览")
    }

    /// True once the page has real data or an in-layout loading skeleton — not a lone
    /// centred status card.
    private var pageHasSubstance: Bool {
        if showsBandwagonSkeleton { return true }
        return model.overview.bwh != nil || model.overview.xui != nil
    }

    private var showsBandwagonSkeleton: Bool {
        model.settings.bwhReady &&
        model.bwhLoading &&
        model.overview.bwh?.usedBytes == nil &&
        model.overview.bwh?.error == nil
    }

    // MARK: - 页头

    /// Server health and client counts, read as one line of facts beside the title
    /// and wired as direct spatial shortcuts to their respective views.
    private var headerFacts: some View {
        HStack(spacing: 14) {
            if let bwh = model.overview.bwh, bwh.usedBytes != nil {
                Button {
                    selectedTab = .vps
                } label: {
                    // Status carries colour *and* text, so health is never colour-only.
                    StatusPill(title: bwh.healthLabel, tone: bwh.healthTone)
                }
                .buttonStyle(HoverWashButtonStyle(horizontalInset: 4, verticalInset: 3, cornerRadius: 14))
                .focusEffectDisabled()
                .help("查看服务器详情")
            }
            if let xui = model.overview.xui,
               let online = xui.onlineCount, let clients = xui.clientCount {
                Button {
                    model.clientListFilter = "在线"
                    selectedTab = .clients
                } label: {
                    HeroChip(icon: "person.2", value: "\(online)", label: "在线")
                }
                .buttonStyle(HoverWashButtonStyle(horizontalInset: 6, verticalInset: 4))
                .focusEffectDisabled()
                .help("筛选在线客户端")

                Button {
                    model.clientListFilter = "全部"
                    selectedTab = .clients
                } label: {
                    HeroChip(icon: "rectangle.stack", value: "\(clients)", label: "客户端")
                }
                .buttonStyle(HoverWashButtonStyle(horizontalInset: 6, verticalInset: 4))
                .focusEffectDisabled()
                .help("查看全部客户端")
            }
            if model.xuiLoading {
                ProgressView()
                    .controlSize(.small)
            }
        }
    }

    // MARK: - Bandwagon 套餐与用量

    @ViewBuilder
    private var bwhSection: some View {
        let bwh = model.overview.bwh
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
            // Data exists, fresh or stale. A failure becomes a banner instead of
            // replacing the whole dashboard with an error page.
            VStack(alignment: .leading, spacing: 12) {
                if let error = bwh?.error {
                    BandwagonFailureBanner(error: error, selectedTab: $selectedTab)
                }
                heroCard
            }
        } else if let error = bwh?.error {
            // Failed with nothing to fall back on, so the page has to say so plainly.
            let failure = ServiceFailure(service: "Bandwagon", error: error, needsSettings: model.bwhNeedsSettings)
            StatusCard(
                title: failure.title,
                message: failure.message,
                icon: failure.icon,
                tint: Theme.pillWarningText,
                action: { failure.resolve(goToSettings: { selectedTab = .settings }, retry: { await model.load() }) },
                actionTitle: failure.actionTitle
            )
        } else if showsBandwagonSkeleton {
            OverviewLoadingSkeleton()
        } else {
            StatusCard(
                title: "正在读取 Bandwagon",
                message: "正在获取套餐与用量信息…",
                icon: "antenna.radiowaves.left.and.right",
                tint: .secondary
            )
        }
    }

    private var cycleElapsedFraction: Double? {
        guard let resetAt = model.overview.bwh?.resetAt, resetAt > 0 else { return nil }
        let seconds = resetAt > 1_000_000_000_000 ? Double(resetAt) / 1000 : Double(resetAt)
        let daysRemaining = max(0, (seconds - Date().timeIntervalSince1970) / 86_400)
        guard daysRemaining <= 31 else { return nil }
        return min(1, max(0, (30.0 - min(30.0, daysRemaining)) / 30.0))
    }

    private var todayUsedLabel: String? {
        guard let points = model.overview.bwhHistory,
              let total = TrafficChartData.todayTotal(from: points) else { return nil }
        return TrafficChartData.valueLabel(total)
    }

    private var heroCard: some View {
        let progress = (model.overview.bwh?.usedPercent ?? 0) / 100
        // The conclusion is the one glass surface in the app (macOS 26 Liquid Glass).
        // The server page keeps the full ring. This card answers the only question
        // the overview is for: how much is left, and does the forecast say it holds.
        // The altitude gradient sits behind the glass. Regular, not clear.
        // 16 radius, not the panel 12. 24pt of air, not the standard 20.
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return ZStack {
            shape.fill(Theme.surface)
            shape.fill(Theme.altitudeHero).opacity(0.55)
            VStack(alignment: .leading, spacing: 16) {
                QuotaConclusion(
                    progress: progress,
                    percentage: ByteFormat.percent(model.overview.bwh?.usedPercent),
                    remaining: ByteFormat.string(remaining),
                    used: ByteFormat.string(model.overview.bwh?.usedBytes),
                    quota: ByteFormat.string(model.overview.bwh?.quotaBytes),
                    today: todayUsedLabel,
                    cycleElapsed: cycleElapsedFraction,
                    reset: ByteFormat.daysLeft(resetAt: model.overview.bwh?.resetAt),
                    resetDate: ByteFormat.resetDate(model.overview.bwh?.resetAt),
                    tint: UsageRing.color(for: progress, forecast: model.forecast?.verdict)
                )
                if let forecast = model.forecast {
                    Rectangle()
                        .fill(Theme.altitudeHeroText.opacity(0.2))
                        .frame(height: 1)
                    ForecastStrip(forecast: forecast, onGradient: true)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular, in: shape)
        }
    }

    // MARK: - 3X-UI 状态提示

    @ViewBuilder
    private var xuiSection: some View {
        if let xui = model.overview.xui, let error = xui.error {
            xuiFailure(xui: xui, error: error)
        }
    }

    /// Shown only when 3X-UI failed. A healthy panel adds nothing here.
    private func xuiFailure(xui: XUIOverview, error: String) -> some View {
        let failure = ServiceFailure(service: "3X-UI", error: error, needsSettings: model.xuiNeedsSettings)
        return Group {
            if xui.clientCount != nil {
                StatusBanner(
                    title: failure.staleTitle,
                    message: failure.message,
                    icon: failure.icon,
                    tint: Theme.pillWarningText,
                    actionTitle: failure.actionTitle,
                    action: { failure.resolve(goToSettings: { selectedTab = .settings }, retry: { await model.load() }) }
                )
            } else {
                StatusCard(
                    title: failure.title,
                    message: failure.message,
                    icon: failure.icon,
                    tint: Theme.pillWarningText,
                    action: { failure.resolve(goToSettings: { selectedTab = .settings }, retry: { await model.load() }) },
                    actionTitle: failure.actionTitle
                )
            }
        }
    }

    private var bwhHeroVisible: Bool {
        model.settings.bwhReady && model.overview.bwh?.usedBytes != nil
    }

    // MARK: - 流量与客户端

    @ViewBuilder
    private var activitySection: some View {
        let history = model.overview.bwhHistory ?? []
        let clients = topClients ?? []
        if !history.isEmpty && !clients.isEmpty {
            // One row, two equal columns of equal height. The traffic chart absorbs
            // the extra height, so neither panel ends in empty space.
            HStack(alignment: .top, spacing: Theme.gap) {
                MiniTrafficCard(points: history, onOpen: { selectedTab = .vps })
                    .frame(maxWidth: .infinity)
                topClientsCard(clients)
                    .frame(maxWidth: .infinity)
            }
            .fixedSize(horizontal: false, vertical: true)
        } else if !history.isEmpty {
            MiniTrafficCard(points: history, onOpen: { selectedTab = .vps })
        } else if !clients.isEmpty {
            topClientsCard(clients)
        }
    }

    private func topClientsCard(_ clients: [Client]) -> some View {
        Panel(padding: 0, fillsHeight: true) {
            PanelHeader(title: "用量最高的客户端") {
                PanelLink(title: "查看全部") { selectedTab = .clients }
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 12)

            VStack(spacing: 0) {
                ForEach(Array(clients.enumerated()), id: \.element.id) { index, client in
                    if index > 0 {
                        CardDivider()
                            .padding(.leading, 48)
                    }
                    TopClientRow(rank: index + 1, client: client, share: share(of: client, in: clients))
                }
            }
            .padding(.bottom, 8)
        }
    }

    /// A client's usage against the top client, for the row's relative bar.
    private func share(of client: Client, in clients: [Client]) -> Double {
        let peak = clients.compactMap(\.used).max() ?? 0
        guard peak > 0, let used = client.used else { return 0 }
        return min(1, Double(used) / Double(peak))
    }

    // MARK: - 服务器概况

    @ViewBuilder
    private var serverSummarySection: some View {
        let items = specItems
        if !items.isEmpty {
            Panel(padding: 20) {
                VStack(alignment: .leading, spacing: 16) {
                    PanelHeader(title: "服务器") {
                        PanelLink(title: "服务器详情") { selectedTab = .vps }
                    }

                    HStack(alignment: .top, spacing: 20) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                            if index > 0 {
                                StatDivider(height: 44)
                            }
                            InfoCell(icon: item.icon, title: item.title, value: item.value, barFraction: item.fraction)
                        }
                    }
                }
            }
        }
    }

    private var specItems: [SpecRow] {
        var items: [SpecRow] = []
        let bwh = model.overview.bwh
        appendSpecRow(&items, icon: "globe", title: "位置", value: bwh?.location)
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

    // MARK: - 数据辅助

    private var remaining: Int? {
        guard let used = model.overview.bwh?.usedBytes,
              let quota = model.overview.bwh?.quotaBytes else { return nil }
        return max(0, quota - used)
    }

    private var topClients: [Client]? {
        model.overview.xui?.clients?.prefix(8).map { $0 }
    }
}

/// Overview's answer: what is left, against a thin meter with a cycle-elapsed tick.
/// The ring lives on the server page, so this card does not repeat it.
private struct QuotaConclusion: View {
    var progress: Double
    var percentage: String = "—"
    var remaining: String
    var used: String
    var quota: String
    var today: String? = nil
    var cycleElapsed: Double? = nil
    var reset: String
    var resetDate: String? = nil
    var tint: Color

    private var labelColor: Color { Theme.altitudeHeroText.opacity(0.66) }

    private var usageSummaryLine: String {
        var parts = ["已用 \(used) / \(quota)（\(percentage)）"]
        if let today {
            parts.append("今日 \(today)")
        }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        HStack(alignment: .center, spacing: 28) {
            VStack(alignment: .leading, spacing: 8) {
                Text("剩余")
                    .font(Theme.label)
                    .foregroundStyle(labelColor)
                HeroFigureText(value: remaining, size: 30, unitColor: labelColor)
                HStack(spacing: 8) {
                    Text(usageSummaryLine)
                        .font(Theme.ui(12.5, weight: .medium))
                        .foregroundStyle(labelColor)
                        .monospacedDigit()
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    if let cycleElapsed {
                        Text("周期已过 \(Int((cycleElapsed * 100).rounded()))%")
                            .font(Theme.label)
                            .foregroundStyle(Theme.altitudeHeroText.opacity(0.55))
                            .monospacedDigit()
                            .lineLimit(1)
                    }
                }
                Capsule()
                    .fill(Theme.altitudeHeroTrack)
                    .frame(height: 8)
                    .overlay(alignment: .leading) {
                        GeometryReader { proxy in
                            let clamped = min(1, max(0, progress))
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(tint)
                                    .frame(width: max(6, proxy.size.width * clamped))
                                if let cycleElapsed, cycleElapsed > 0.03, cycleElapsed < 0.97 {
                                    RoundedRectangle(cornerRadius: 1, style: .continuous)
                                        .fill(Theme.altitudeHeroText.opacity(0.75))
                                        .frame(width: 2, height: 12)
                                        .offset(x: proxy.size.width * cycleElapsed - 1)
                                }
                            }
                        }
                    }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .trailing, spacing: 4) {
                Text("距重置")
                    .font(Theme.label)
                    .foregroundStyle(labelColor)
                HeroFigureText(value: reset, size: 20, unitColor: labelColor)
                if let resetDate {
                    Text(resetDate)
                        .font(Theme.label)
                        .foregroundStyle(labelColor)
                        .monospacedDigit()
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("套餐结论，剩余 \(remaining)，已用 \(used)，套餐 \(quota)，\(reset)后重置")
    }
}

private struct TopClientRow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let rank: Int
    let client: Client
    /// Usage relative to the top client (0...1), drawn as a quiet bar
    /// under the figure so 27 GB and 5 GB differ at a glance, not only
    /// in digits (Batch J).
    var share: Double = 0

    @State private var copied = false
    @State private var hovered = false
    @State private var copyHovered = false
    @FocusState private var copyFocused: Bool

    private var isSelected: Bool { model.inspectedClientID == client.id }

    var body: some View {
        // The row and the copy control are siblings. A button inside a button
        // handed the click to whichever one SwiftUI felt like.
        HStack(spacing: 12) {
            Button {
                model.inspectedClientID = isSelected ? nil : client.id
            } label: {
                HStack(spacing: 12) {
                    Text("\(rank)")
                        .font(Theme.figure(12, weight: rank <= 3 ? .semibold : .medium))
                        .foregroundStyle(rank <= 3 ? Theme.accent : Theme.tertiaryText)
                        .frame(width: 18, alignment: .trailing)

                    Text(client.name)
                        .font(Theme.ui(13, weight: .medium))
                        .lineLimit(1)
                        .layoutPriority(1)

                    Spacer(minLength: 8)

                    StatusPill(title: client.state.title, tone: client.state.pillTone)
                        // Tinted pills are wider than the old dot-and-word ones.
                        .frame(width: 60, alignment: .leading)

                    VStack(alignment: .trailing, spacing: 4) {
                        Text(ByteFormat.string(client.used))
                            .font(Theme.figure(13))
                        // 72×4: at 56×3 the bar was nearly invisible on
                        // the user's Mac (2026-12-16), which defeats the
                        // at-a-glance comparison it exists for.
                        Capsule()
                            .fill(Theme.fill)
                            .frame(width: 72, height: 4)
                            .overlay(alignment: .leading) {
                                Capsule()
                                    .fill(Theme.accent.opacity(0.9))
                                    .frame(width: max(4, 72 * share), height: 4)
                            }
                    }
                    .frame(minWidth: 64, alignment: .trailing)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()

            Button {
                let text = client.email ?? client.name
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
                copied = true
                model.showToast("已复制「\(client.name)」的邮箱")
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                    copied = false
                }
            } label: {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(copied ? ClientState.online.swiftColor : Color.secondary)
                    .contentTransition(.symbolEffect(.replace))
                    // S-tier icon button (Batch I): 28×28, hover wash.
                    .frame(width: 28, height: 28)
                    .background(
                        copyHovered ? Theme.rowHover : Color.clear,
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .help(copied ? "已复制" : "复制邮箱")
            // Name the client so this button is distinguishable from the seven
            // others on the card when read by VoiceOver.
            .accessibilityLabel(copied ? "已复制 \(client.name) 的邮箱" : "复制 \(client.name) 的邮箱")
            // Focus keeps the button visible: hover alone hides it from
            // keyboard users, whose focus ring vanished with the button.
            .focused($copyFocused)
            .onHover { copyHovered = $0 }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: copyHovered)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: copied)
            .opacity(hovered || copied || copyFocused ? 1 : 0)
        }
        .padding(.horizontal, 20)
        .frame(minHeight: Theme.overviewClientRowHeight)
        .background(isSelected ? Theme.sidebarSelection : (hovered ? Theme.rowHover : Color.clear))
        .overlay(alignment: .leading) {
            if isSelected {
                Capsule()
                    .fill(Theme.accent)
                    .frame(width: 3, height: 22)
                    .padding(.leading, 6)
            }
        }
        .contentShape(Rectangle())
        .onHover { hovering in
            hovered = hovering
        }
        .contextMenu {
            Button(isSelected ? "收起详情面板" : "打开详情面板") {
                model.inspectedClientID = isSelected ? nil : client.id
            }
            if client.subId?.isEmpty == false {
                Divider()
                Button("复制通用订阅链接") {
                    Task { await model.copyClientSubscription(client, format: .standard) }
                }
                Button("复制 Clash 订阅链接") {
                    Task { await model.copyClientSubscription(client, format: .clash) }
                }
            }
            Divider()
            Button("复制邮箱") {
                let text = client.email ?? client.name
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
                model.showToast("已复制「\(client.name)」的邮箱")
            }
        }
    }
}
