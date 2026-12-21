import SwiftUI

/// Preference key for showing the menu bar item. Read by the app scene and the
/// settings page; applies immediately, outside the save button, because it is
/// about this Mac rather than about the panels.
enum MenuBarPreference {
    static let key = "showMenuBarExtra"
}

/// The menu bar item itself: a glyph that carries the forecast and the used share.
/// Menu bar images are template-rendered, so state is in the symbol, not a colour.
struct MenuBarLabel: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
            if let percent = model.overview.bwh?.usedPercent {
                Text(ByteFormat.percent(percent))
                    .monospacedDigit()
            }
        }
        .task { await model.start() }
        .accessibilityLabel(accessibilityText)
    }

    private var symbol: String {
        if model.overview.bwh?.error != nil || model.overview.xui?.error != nil { return "exclamationmark.icloud" }
        switch model.forecast?.verdict {
        case .over: return "exclamationmark.triangle.fill"
        case .tight: return "exclamationmark.circle"
        default: return "gauge.with.dots.needle.33percent"
        }
    }

    private var accessibilityText: String {
        var parts = ["Bandwagon"]
        if let percent = model.overview.bwh?.usedPercent { parts.append("套餐已用 \(ByteFormat.percent(percent))") }
        if let forecast = model.forecast { parts.append(forecast.headline) }
        return parts.joined(separator: "，")
    }
}

/// The window that drops from the menu bar item: the answer to "am I fine?"
/// without opening the main window.
///
/// Laid out like the system's own menu bar panels (Wi-Fi, Control Center) and
/// painted with no background of its own, so the system's glass material shows
/// through: small grey section titles, round icon badges, inset separators, and
/// menu-style rows at the bottom. The main window keeps the flat dashboard look;
/// this one belongs to the menu bar.
struct MenuBarPanel: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, 14)
                .padding(.top, 12)
                .padding(.bottom, 10)

            quota
                .padding(.horizontal, 14)
                .padding(.bottom, 12)

            separator
            clients
            separator

            VStack(spacing: 0) {
                PanelMenuRow(title: "打开 Bandwagon…", shortcut: "⌘O") { openMain() }
                    .keyboardShortcut("o", modifiers: .command)
                PanelMenuRow(title: "退出 Bandwagon", shortcut: "⌘Q") { NSApp.terminate(nil) }
                    .keyboardShortcut("q", modifiers: .command)
            }
            .padding(.horizontal, 5)
            .padding(.vertical, 5)
        }
        .frame(width: 312)
        .task { await refreshIfStale() }
    }

    private var separator: some View {
        Divider()
            .padding(.horizontal, 14)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text("Bandwagon")
                .font(.system(size: 13, weight: .bold))
            Spacer()
            if let fetchedAt = model.overview.fetchedAt {
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    Text(ContentView.updatedLabel(fetchedAt, now: context.date))
                        .font(.system(size: 11.5))
                        .foregroundStyle(model.isStale ? ClientState.warn.swiftColor : Theme.secondaryText)
                        .monospacedDigit()
                }
            }
            Button {
                Task { await model.load() }
            } label: {
                Group {
                    if model.loading {
                        ProgressView().controlSize(.mini)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11, weight: .semibold))
                    }
                }
                .frame(width: 22, height: 22)
                .background(Color.primary.opacity(0.08), in: Circle())
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .keyboardShortcut("r", modifiers: .command)
            .help("刷新 (⌘R)")
            .accessibilityLabel("刷新")
        }
    }

    @ViewBuilder
    private var quota: some View {
        if let bwh = model.overview.bwh, bwh.usedBytes != nil {
            let progress = (bwh.usedPercent ?? 0) / 100
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 14) {
                    RingMeter(
                        progress: progress,
                        label: ByteFormat.percent(bwh.usedPercent),
                        tint: UsageRing.color(for: progress, forecast: model.forecast?.verdict),
                        size: 62,
                        lineWidth: 7,
                        labelSize: 14
                    )
                    VStack(alignment: .leading, spacing: 1) {
                        Text("本期已用")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Theme.tertiaryText)
                        HeroFigureText(value: ByteFormat.string(bwh.usedBytes), size: 24)
                        Text(quotaDetail(bwh))
                            .font(.system(size: 11.5))
                            .foregroundStyle(Theme.secondaryText)
                            .monospacedDigit()
                            .lineLimit(1)
                    }
                }
                if let history = model.overview.bwhHistory, !history.isEmpty {
                    WeekSparkline(points: history)
                }
                if let forecast = model.forecast {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: forecast.verdict.icon)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(forecast.verdict.tint)
                        Text(forecast.headline)
                            .font(.system(size: 12))
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
                }
                if let error = bwh.error {
                    errorLine(error)
                }
            }
        } else if let error = model.overview.bwh?.error {
            errorLine(error)
        } else if !model.settings.bwhReady {
            Text("尚未配置 Bandwagon")
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.secondaryText)
        } else {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("正在读取…")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.secondaryText)
            }
        }
    }

    /// Remaining first (the number that decides worry), then today's use
    /// when the history has it, then the reset countdown. One quiet line.
    private func quotaDetail(_ bwh: BWHOverview) -> String {
        var parts: [String] = []
        if let used = bwh.usedBytes, let quota = bwh.quotaBytes, quota > 0 {
            parts.append("剩余 \(ByteFormat.string(max(0, quota - used)))")
        } else {
            parts.append("套餐 \(ByteFormat.string(bwh.quotaBytes))")
        }
        if let history = model.overview.bwhHistory,
           let today = TrafficChartData.todayTotal(from: history) {
            parts.append("今日 \(ByteFormat.string(today))")
        }
        parts.append("\(ByteFormat.daysLeft(resetAt: bwh.resetAt))后重置")
        return parts.joined(separator: " · ")
    }

    /// The online count as one row, then only the clients that need a look —
    /// each a row that opens its detail sheet. A healthy panel shows one line.
    @ViewBuilder
    private var clients: some View {
        if let xui = model.overview.xui, let list = xui.clients {
            let flagged = list.filter { $0.state == .warn }
            VStack(alignment: .leading, spacing: 0) {
                Text("客户端")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.secondaryText)
                    .padding(.horizontal, 14)
                    .padding(.top, 9)
                    .padding(.bottom, 3)

                VStack(spacing: 0) {
                    PanelItemRow(
                        icon: "person.2.fill",
                        badge: ClientState.online.swiftColor,
                        title: "\(xui.onlineCount ?? 0) 个在线",
                        detail: "共 \(xui.clientCount ?? list.count) 个"
                    ) {
                        openMain(tab: "clients")
                    }
                    ForEach(flagged.prefix(3)) { client in
                        PanelItemRow(
                            icon: "exclamationmark",
                            badge: ClientState.warn.swiftColor,
                            title: client.name,
                            detail: client.expiryWarning ?? client.percent.map { "已用 \(Int($0.rounded()))%" } ?? "预警"
                        ) {
                            openMain(tab: "clients")
                            model.inspectedClientID = client.id
                        }
                    }
                    if flagged.isEmpty, let top = list.first {
                        PanelItemRow(
                            icon: "chart.bar.fill",
                            badge: Theme.accent,
                            title: top.name,
                            detail: "用量最高 \(ByteFormat.string(top.used))"
                        ) {
                            openMain(tab: "clients")
                            model.inspectedClientID = top.id
                        }
                    }
                }
                .padding(.horizontal, 5)
                .padding(.bottom, 5)

                if let error = xui.error {
                    errorLine(error)
                        .padding(.horizontal, 14)
                        .padding(.bottom, 10)
                }
            }
        }
    }

    private func errorLine(_ message: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11))
                .foregroundStyle(Theme.warning)
            Text(message)
                .font(.system(size: 11.5))
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Opening the panel is a question about now, so data older than a
    /// minute refreshes itself instead of waiting for the button. The
    /// model's load() de-duplicates, so a poll already in flight is shared.
    private func refreshIfStale() async {
        guard !model.loading else { return }
        let age = model.overview.fetchedAt.map { Date().timeIntervalSince1970 - $0 }
        if age == nil || age! > 60 { await model.load() }
    }

    private func openMain(tab: String? = nil) {
        if let tab {
            model.requestedTabRawValue = tab
        }
        openWindow(id: BandwagonApp.mainWindowID)
        NSApp.activate()
    }
}

/// Seven daily totals, oldest at the left. Empty days stay in the line so a
/// quiet week does not collapse into a single spike.
private struct WeekSparkline: View {
    let points: [HistoryPoint]

    var body: some View {
        let days = Array(TrafficChartData.dailyBuckets(
            from: TrafficChartData.samples(from: points)
        ).suffix(7))
        let amounts = days.map { $0.inbound + $0.outbound }
        let totals = amounts.map { TrafficChartData.valueLabel($0) }
        let weekTotal = amounts.reduce(0, +)
        let peak = amounts.max() ?? 0
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("近 7 天")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.tertiaryText)
                Spacer()
                Text(TrafficChartData.valueLabel(weekTotal))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.secondaryText)
                    .monospacedDigit()
            }
            GeometryReader { proxy in
                let width = proxy.size.width
                let height = proxy.size.height
                let step = days.count > 1 ? width / CGFloat(days.count - 1) : 0
                let coords: [CGPoint] = amounts.enumerated().map { index, amount in
                    let y = peak > 0
                        ? height - (CGFloat(amount) / CGFloat(peak)) * (height - 6) - 3
                        : height - 2
                    return CGPoint(x: CGFloat(index) * step, y: y)
                }
                ZStack(alignment: .bottom) {
                    Rectangle()
                        .fill(Theme.hairline)
                        .frame(height: 1)
                    if coords.count > 1 {
                        Path { path in
                            path.move(to: CGPoint(x: coords[0].x, y: height))
                            for pt in coords { path.addLine(to: pt) }
                            if let last = coords.last {
                                path.addLine(to: CGPoint(x: last.x, y: height))
                            }
                            path.closeSubpath()
                        }
                        .fill(
                            LinearGradient(
                                colors: [Theme.accent.opacity(0.20), Color.clear],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    }
                    Path { path in
                        for (index, pt) in coords.enumerated() {
                            if index == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
                        }
                    }
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                    if let last = coords.last {
                        Circle()
                            .fill(Theme.accent)
                            .frame(width: 5, height: 5)
                            .position(x: last.x, y: last.y)
                    }
                }
            }
            .frame(height: 30)
            .accessibilityLabel("近 7 天流量")
            .accessibilityValue(totals.joined(separator: "，"))
        }
    }
}

/// A row with a round coloured badge, like the network rows in the Wi-Fi panel.
private struct PanelItemRow: View {
    let icon: String
    let badge: Color
    let title: String
    let detail: String
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 26, height: 26)
                    .background(badge, in: Circle())
                Text(title)
                    .font(.system(size: 13))
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.secondaryText)
                    .monospacedDigit()
                    .lineLimit(1)
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Theme.tertiaryText)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(hovered ? Color.primary.opacity(0.08) : Color.clear, in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .animation(.easeOut(duration: 0.12), value: hovered)
    }
}

/// A plain text row at the foot of the panel, like "Wi-Fi 设置…".
private struct PanelMenuRow: View {
    let title: String
    var shortcut: String? = nil
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.system(size: 13))
                Spacer(minLength: 8)
                if let shortcut {
                    Text(shortcut)
                        .font(.system(size: 11.5))
                        .foregroundStyle(Theme.tertiaryText)
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(hovered ? Color.primary.opacity(0.08) : Color.clear, in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .animation(.easeOut(duration: 0.12), value: hovered)
    }
}
