import AppKit
import SwiftUI

struct ClientsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var searchFocused: Bool
    @FocusState private var listFocused: Bool

    private var filter: Filter {
        get { Filter(rawValue: model.clientListFilter) ?? .all }
        nonmutating set { model.clientListFilter = newValue.rawValue }
    }
    private var query: String {
        get { model.clientListQuery }
        nonmutating set { model.clientListQuery = newValue }
    }
    private var sort: SortMode {
        get { SortMode(rawValue: model.clientListSort) ?? .usage }
        nonmutating set { model.clientListSort = newValue.rawValue }
    }
    private var ascending: Bool {
        get { model.clientListSortAscending }
        nonmutating set { model.clientListSortAscending = newValue }
    }
    private var filterBinding: Binding<Filter> { Binding(get: { filter }, set: { filter = $0 }) }
    private var queryBinding: Binding<String> { Binding(get: { query }, set: { query = $0 }) }
    private var sortBinding: Binding<SortMode> { Binding(get: { sort }, set: { sort = $0 }) }
    private var ascendingBinding: Binding<Bool> { Binding(get: { ascending }, set: { ascending = $0 }) }
    @Binding var selectedTab: ContentView.Tab

    enum Filter: String, CaseIterable {
        case all = "全部"
        case online = "在线"
        case warn = "预警"
        case off = "停用"
    }

    enum SortMode: String, CaseIterable {
        case usage = "用量"
        case name = "客户端"
        case recent = "上次在线"
        case quota = "配额"

        /// The direction a first click sorts in: names A→Z, everything else
        /// biggest or most recent first.
        var defaultAscending: Bool { self == .name }
    }

    init(selectedTab: Binding<ContentView.Tab>) {
        _selectedTab = selectedTab
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                PageHeader(title: "客户端")
                    .pageHeaderInsets()
                if let clients = loadedClients, !clients.isEmpty {
                    header(clients)
                }
                listContent
            }
        }
        .scrollEdgeEffectHidden(for: .top)
        .ignoresSafeArea(.container, edges: .top)
        .navigationTitle("客户端")
        .focusable()
        .focusEffectDisabled()
        .focused($listFocused)
        .onChange(of: selectedTab) { _, tab in
            if tab == .clients, !searchFocused { listFocused = true }
        }
        .onChange(of: model.focusClientSearchCount) { _, _ in
            searchFocused = true
        }
        .onKeyPress(.upArrow) {
            moveSelection(-1)
            return .handled
        }
        .onKeyPress(.downArrow) {
            moveSelection(1)
            return .handled
        }
    }

    /// ↑↓ walks the visible rows and opens each one in the inspector.
    private func moveSelection(_ delta: Int) {
        let visible = visibleClients
        guard !visible.isEmpty else { return }
        let next: Int
        if let current = visible.firstIndex(where: { $0.id == model.inspectedClientID }) {
            next = min(max(0, current + delta), visible.count - 1)
        } else {
            next = delta < 0 ? visible.count - 1 : 0
        }
        model.inspectedClientID = visible[next].id
    }

    private var loadedClients: [Client]? {
        guard let xui = model.overview.xui, xui.error == nil else { return nil }
        return xui.clients
    }

    // MARK: - 汇总与筛选

    private func header(_ clients: [Client]) -> some View {
        // One pass for both counts; the header re-renders on every
        // keystroke in the search field.
        var warnCount = 0
        var onlineCount = 0
        for client in clients {
            if client.isWarned { warnCount += 1 }
            if client.isConnected { onlineCount += 1 }
        }
        let filteredCount = visibleClients.count
        let isFiltered = filter != .all || !query.isEmpty
        return VStack(alignment: .leading, spacing: Theme.gap) {
            Panel(padding: 20) {
                HStack(spacing: 20) {
                    filterableTile(target: .all) {
                        SummaryTile(title: "客户端", value: "\(clients.count)")
                    }
                    StatDivider(height: 40)
                    filterableTile(target: .online) {
                        SummaryTile(
                            dotColor: ClientState.online.swiftColor,
                            title: "在线",
                            value: model.overview.xui?.onlineUnknown == true ? "未知" : "\(onlineCount)"
                        )
                    }
                    StatDivider(height: 40)
                    filterableTile(target: .warn) {
                        SummaryTile(
                            dotColor: warnCount > 0 ? ClientState.warn.swiftColor : nil,
                            title: "预警",
                            value: "\(warnCount)",
                            valueColor: warnCount > 0 ? ClientState.warn.textColor : .primary
                        )
                    }
                    StatDivider(height: 40)
                    // Sum of the clients' counters, not the cycle
                    // total on the overview hero — the bare 总用量
                    // label invited comparing the two (2026-12-16).
                    SummaryTile(title: "客户端合计", value: ByteFormat.string(totalUsed(clients)))
                }
            }

            HStack(spacing: 12) {
                Picker("筛选", selection: filterBinding) {
                    ForEach(Filter.allCases, id: \.self) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .focusEffectDisabled()
                .frame(width: 288, height: Theme.controlHeight)

                if isFiltered {
                    HStack(spacing: 6) {
                        Text("\(filteredCount) / \(clients.count)")
                            .font(Theme.figure(12, weight: .medium))
                            .foregroundStyle(Theme.secondaryText)
                        Button("重置") {
                            filter = .all
                            query = ""
                        }
                        .buttonStyle(TextActionButtonStyle())
                        .focusEffectDisabled()
                    }
                }

                Spacer(minLength: 12)

                // M-tier field (Batch I): 32pt tall on the control
                // surface, single subtle focus stroke while editing.
                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                    TextField("搜索名称或邮箱 (⌘F)", text: queryBinding)
                        .textFieldStyle(.plain)
                        .focusEffectDisabled()
                        .font(Theme.ui(12.5))
                        .focused($searchFocused)
                        .onKeyPress(.escape) {
                            if !query.isEmpty {
                                query = ""
                                return .handled
                            }
                            if searchFocused {
                                searchFocused = false
                                listFocused = true
                                return .handled
                            }
                            return .ignored
                        }
                    if !query.isEmpty {
                        Button {
                            query = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 14))
                                .foregroundStyle(.secondary)
                                .frame(width: 28, height: 28)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .focusEffectDisabled()
                        .help("清空搜索")
                        .accessibilityLabel("清空搜索")
                    }
                }
                .padding(.leading, 11)
                .padding(.trailing, query.isEmpty ? 11 : 2)
                .frame(width: 232, height: Theme.controlHeight)
                .background(Theme.controlSurface, in: RoundedRectangle(cornerRadius: Theme.fieldRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.fieldRadius, style: .continuous)
                        .strokeBorder(
                            searchFocused ? Theme.focusRing : Theme.controlBorder,
                            lineWidth: searchFocused ? 1.5 : 1
                        )
                )
                .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: searchFocused)
                .onChange(of: searchFocused) { _, focused in
                    model.searchFieldFocused = focused
                }
            }
        }
        .padding(.horizontal, Theme.pagePadding)
        .padding(.bottom, Theme.gap)
    }

    private func filterableTile<Content: View>(target: Filter, @ViewBuilder content: () -> Content) -> some View {
        let active = filter == target && target != .all
        return Button {
            if filter == target {
                filter = .all
            } else {
                filter = target
            }
        } label: {
            content()
                .overlay(alignment: .bottomLeading) {
                    if active {
                        Capsule()
                            .fill(Theme.accent)
                            .frame(width: 24, height: 2.5)
                            .offset(y: 7)
                    }
                }
        }
        .buttonStyle(HoverWashButtonStyle(horizontalInset: 8, verticalInset: 6, cornerRadius: 8))
        .focusEffectDisabled()
        .help(active ? "取消「\(target.rawValue)」筛选" : "筛选：\(target.rawValue)")
    }

    private func totalUsed(_ clients: [Client]) -> Int {
        clients.reduce(0) { partial, client in
            let (result, overflow) = partial.addingReportingOverflow(client.used ?? 0)
            return overflow ? Int.max : result
        }
    }

    // MARK: - 列表

    @ViewBuilder
    private var listContent: some View {
        // Filter+sort once per render, not once for the empty check and
        // again for the rows.
        let visible = visibleClients
        if model.overview.xui == nil && model.xuiLoading {
            ClientsLoadingSkeleton()
        } else if let error = model.overview.xui?.error {
            let failure = ServiceFailure(service: "3X-UI", error: error, needsSettings: model.xuiNeedsSettings)
            StatusCard(
                title: failure.title,
                message: failure.message,
                icon: failure.icon,
                tint: Theme.pillWarningText,
                action: { failure.resolve(goToSettings: { selectedTab = .settings }, retry: { await model.load() }) },
                actionTitle: failure.actionTitle
            )
            .padding(.horizontal, Theme.pagePadding)
            .modifier(CenterWhenShort(enabled: true, reserving: Theme.pageHeaderHeight))
        } else if let clients = model.overview.xui?.clients {
            if clients.isEmpty {
                StatusCard(
                    title: model.settings.xuiReady ? "暂无客户端" : "未配置",
                    message: model.settings.xuiReady ? "面板已连接，返回的客户端列表为空" : "请在设置中接入客户端中心",
                    icon: "person.2.fill",
                    tint: .secondary,
                    action: { selectedTab = .settings },
                    actionTitle: "前往设置"
                )
                .padding(.horizontal, Theme.pagePadding)
                .modifier(CenterWhenShort(enabled: true, reserving: Theme.pageHeaderHeight))
            } else if visible.isEmpty {
                filteredEmptyState
            } else {
                Panel(padding: 0) {
                    LazyVStack(spacing: 0, pinnedViews: .sectionHeaders) {
                        Section {
                            ForEach(Array(visible.enumerated()), id: \.element.id) { index, client in
                                if index > 0 {
                                    CardDivider()
                                        .padding(.leading, ClientColumns.inset)
                                }
                                ClientRow(client: client)
                            }
                        } header: {
                            ClientTableHeader(sort: sortBinding, ascending: ascendingBinding)
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: Theme.panelRadius, style: .continuous))
                .padding(.horizontal, Theme.pagePadding)
                .padding(.bottom, Theme.pagePadding)
            }
        } else {
            StatusCard(
                title: "未配置",
                message: "请在设置中接入客户端中心",
                icon: "person.2.fill",
                tint: .secondary,
                action: { selectedTab = .settings },
                actionTitle: "前往设置"
            )
            .padding(.horizontal, Theme.pagePadding)
            .modifier(CenterWhenShort(enabled: true, reserving: Theme.pageHeaderHeight))
        }
    }

    /// Filter/search matched nothing. Same StatusCard shape as the other
    /// empty states, with the way out attached (Batch H).
    private var filteredEmptyState: some View {
        StatusCard(
            title: "没有匹配的客户端",
            message: "当前筛选或搜索条件下没有客户端，清除后显示全部。",
            icon: "magnifyingglass",
            tint: .secondary,
            action: {
                filter = .all
                query = ""
            },
            actionTitle: "清除筛选"
        )
        .padding(.horizontal, Theme.pagePadding)
    }

    private var visibleClients: [Client] {
        guard let all = model.overview.xui?.clients else { return [] }
        let q = query.lowercased()
        var list = all.filter { client in
            let hit: Bool
            switch filter {
            case .all: hit = true
            // 在线 follows the connection, not the exclusive pill. A warned client
            // who is still online belongs here and in 预警.
            case .online: hit = client.isConnected
            case .warn: hit = client.isWarned
            case .off: hit = client.isDeactivated
            }
            guard hit else { return false }
            if q.isEmpty { return true }
            return client.name.lowercased().contains(q) ||
                (client.email?.lowercased().contains(q) ?? false) ||
                (client.inbound?.lowercased().contains(q) ?? false)
        }
        list.sort { lhs, rhs in
            let order = compare(lhs, rhs)
            if order == .orderedSame {
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            }
            return ascending ? order == .orderedAscending : order == .orderedDescending
        }
        return list
    }

    private func compare(_ lhs: Client, _ rhs: Client) -> ComparisonResult {
        func order<T: Comparable>(_ a: T, _ b: T) -> ComparisonResult {
            a < b ? .orderedAscending : (a > b ? .orderedDescending : .orderedSame)
        }
        switch sort {
        case .usage:
            return order(lhs.used ?? 0, rhs.used ?? 0)
        case .name:
            return lhs.name.localizedStandardCompare(rhs.name)
        case .recent:
            // Online now counts as the most recent of all.
            func key(_ client: Client) -> Int { client.online == true ? Int.max : (client.lastOnline ?? 0) }
            return order(key(lhs), key(rhs))
        case .quota:
            // The column shows the cap. Unlimited (0) sorts as the largest.
            func cap(_ client: Client) -> Int {
                let total = client.total ?? 0
                return total > 0 ? total : Int.max
            }
            return order(cap(lhs), cap(rhs))
        }
    }
}

/// Column titles, pinned to the top of the table while it scrolls. The same
/// `ClientColumnLayout` as `ClientRow`, so a header stays over its column when
/// the window grows.
private struct ClientTableHeader: View {
    @Binding var sort: ClientsView.SortMode
    @Binding var ascending: Bool

    var body: some View {
        ClientColumnLayout {
            Text("状态")
                .frame(maxWidth: .infinity, alignment: .leading)
            sortable(.name, alignment: .leading)
            sortable(.recent, alignment: .leading)
            sortable(.usage, alignment: .leading)
            sortable(.quota, alignment: .leading)
            Color.clear
                .frame(maxWidth: .infinity, maxHeight: 1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .font(Theme.ui(11, weight: .medium))
        .foregroundStyle(Theme.secondaryText)
        .padding(.horizontal, ClientColumns.inset)
        .frame(height: Theme.clientTableHeaderHeight)
        .background(Theme.panelGradientTop)
        .overlay(alignment: .bottom) { CardDivider() }
    }

    /// A column title that sorts by that column; clicking the active column again
    /// flips the direction. The active one is darker and carries the arrow.
    /// The shared wash style gives hover/pressed feedback so the title
    /// reads as clickable (Batch H).
    private func sortable(_ mode: ClientsView.SortMode, alignment: HorizontalAlignment) -> some View {
        let active = sort == mode
        return Button {
            if active {
                ascending.toggle()
            } else {
                sort = mode
                ascending = mode.defaultAscending
            }
        } label: {
            HStack(spacing: 3) {
                Text(mode.rawValue)
                Image(systemName: ascending ? "chevron.up" : "chevron.down")
                    .font(.system(size: 8, weight: .bold))
                    .opacity(active ? 1 : 0)
            }
            .foregroundStyle(active ? AnyShapeStyle(.primary) : AnyShapeStyle(Theme.secondaryText))
            .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center))
        }
        .buttonStyle(HoverWashButtonStyle(horizontalInset: 6, verticalInset: 4))
        .focusEffectDisabled()
        .help("按\(mode.rawValue)排序")
        .accessibilityLabel("按\(mode.rawValue)排序")
        .accessibilityValue(active ? (ascending ? "升序" : "降序") : "")
    }
}

private enum ClientColumns {
    static let inset = CGFloat(ClientColumnShare.inset)
}

/// One point size for the clients-table row body. Status, name, last online,
/// the usage figures, and the quota all use it, matching `Theme.body`, so none
/// of them reads as a stray larger or smaller label. The email under the name
/// stays smaller; it is a second line, not another column.
private enum ClientRowTypography {
    static let size: CGFloat = 13
}

/// Quota column: a capped client shows its cap figure over a small
/// cap-relative bar; an unlimited client reads as quiet 不限 text. The old
/// column printed ∞ down every row — a glyph that said nothing nineteen
/// times over. Not UsageBar: that bar measures cycle usage, this one
/// measures the cap, and the two must never be confused.
private struct QuotaCell: View {
    let client: Client

    var body: some View {
        if let total = client.total, total > 0 {
            let fraction = min(1, max(0, Double(client.used ?? 0) / Double(total)))
            VStack(alignment: .leading, spacing: 4) {
                Text(client.quotaLabel)
                    .font(Theme.figure(ClientRowTypography.size, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.fill)
                    GeometryReader { proxy in
                        Capsule()
                            .fill(UsageTint.color(for: fraction))
                            .frame(width: proxy.size.width * fraction)
                    }
                }
                // 6pt, matching UsageBar: at 4 the filled length was hard
                // to read at small fractions (Batch H).
                .frame(height: 6)
            }
        } else {
            Text("不限")
                .font(Theme.figure(ClientRowTypography.size, weight: .medium))
                .foregroundStyle(Theme.tertiaryText)
                .lineLimit(1)
        }
    }
}

struct ClientRow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let client: Client
    @State private var copied = false
    @State private var hovered = false
    @State private var copyHovered = false
    @FocusState private var copyFocused: Bool

    private var isSelected: Bool { model.inspectedClientID == client.id }

    private var quotaExhausted: Bool {
        guard let total = client.total, total > 0 else { return false }
        return (client.used ?? 0) >= total
    }

    var body: some View {
        // Copy sits in its own column, above a full-row button. The other
        // columns ignore hits so they fall through to that button, and a
        // click on copy cannot also open the inspector.
        ClientColumnLayout {
            StatusPill(title: client.state.title, tone: client.state.pillTone, size: ClientRowTypography.size)
                .frame(maxWidth: .infinity, alignment: .leading)
                .allowsHitTesting(false)

            VStack(alignment: .leading, spacing: 2) {
                Text(client.name)
                    .font(Theme.ui(ClientRowTypography.size, weight: .medium))
                    .lineLimit(1)
                if let email = client.email, !email.isEmpty, email != client.name {
                    Text(email)
                        .font(Theme.ui(11.5))
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .allowsHitTesting(false)

            Text(client.lastOnlineRelativeText())
                .font(Theme.figure(ClientRowTypography.size, weight: .medium))
                .foregroundStyle(client.isConnected ? AnyShapeStyle(ClientState.online.textColor) : AnyShapeStyle(Theme.tertiaryText))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity, alignment: .leading)
                .help("上次在线 \(client.lastOnlineText())")
                .accessibilityLabel("上次在线 \(client.lastOnlineText())")
                .allowsHitTesting(false)

            usageLine
                .allowsHitTesting(false)

            QuotaCell(client: client)
                .frame(width: CGFloat(ClientColumnShare.quotaFigureWidth), alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .help("配额上限")
                .allowsHitTesting(false)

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
                    .frame(width: CGFloat(ClientColumnShare.copy.minimum), height: 28)
                    .background(
                        copyHovered ? Theme.rowHover : Color.clear,
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .help(copied ? "已复制" : "复制邮箱")
            .accessibilityLabel(copied ? "已复制 \(client.name) 的邮箱" : "复制 \(client.name) 的邮箱")
            .focused($copyFocused)
            .onHover { copyHovered = $0 }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: copyHovered)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: copied)
            .opacity(hovered || copied || copyFocused ? 1 : 0)
        }
        .padding(.horizontal, ClientColumns.inset)
        .padding(.vertical, 8)
        .frame(minHeight: Theme.clientTableRowHeight)
        .background(rowFill)
        .overlay(alignment: .leading) {
            if isSelected {
                Capsule()
                    .fill(Theme.accent)
                    .frame(width: 3, height: 24)
                    .padding(.leading, 6)
            }
        }
        .background {
            Button {
                model.inspectedClientID = isSelected ? nil : client.id
            } label: {
                Color.clear
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .accessibilityLabel("查看 \(client.name) 的详情")
        }
        .opacity(client.isDeactivated ? 0.55 : 1)
        .contentShape(Rectangle())
        .onHover { hovering in
            hovered = hovering
        }
        .help("查看详情与管理（右键可快捷复制订阅）")
        .contextMenu {
            Button(isSelected ? "收起客户端详情" : "查看客户端详情") {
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

    private var rowFill: Color {
        if isSelected { return Theme.sidebarSelection }
        return hovered ? Theme.rowHover : Color.clear
    }

    private var usageLine: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(ByteFormat.string(client.used))
                .font(Theme.figure(ClientRowTypography.size, weight: quotaExhausted ? .semibold : .medium))
                .foregroundStyle(quotaExhausted ? ClientState.off.textColor : Color.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Capsule()
                .fill(Theme.fill)
                .frame(height: 3)
                .overlay(alignment: .leading) {
                    GeometryReader { proxy in
                        Capsule()
                            .fill(quotaExhausted ? ClientState.off.swiftColor : Theme.accent.opacity(0.9))
                            .frame(width: max(3, proxy.size.width * usageShare))
                    }
                }
        }
        .padding(.trailing, CGFloat(ClientColumnShare.usageQuotaPadding))
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityLabel("已用 \(ByteFormat.string(client.used))")
    }

    /// Share of this client's usage against the busiest client in the list,
    /// so the thin bar compares people rather than repeating the quota meter.
    private var usageShare: Double {
        let peak = model.overview.xui?.clients?.compactMap(\.used).max() ?? 0
        guard peak > 0, let used = client.used else { return 0 }
        return min(1, Double(used) / Double(peak))
    }
}

/// Shares one row across the clients columns. Header and body both use it, so
/// they stay aligned, and a wider window widens the columns instead of leaving
/// an empty band on the right.
struct ClientColumnLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let width = resolvedWidth(proposal)
        let widths = columnWidths(available: width, count: subviews.count)
        var height: CGFloat = 0
        for (offset, subview) in subviews.enumerated() {
            let columnWidth = offset < widths.count ? widths[offset] : 0
            let measured = subview.sizeThatFits(
                ProposedViewSize(width: columnWidth, height: proposal.height)
            ).height
            height = max(height, measured)
        }
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        let widths = columnWidths(available: bounds.width, count: subviews.count)
        var x = bounds.minX
        for (offset, subview) in subviews.enumerated() {
            let columnWidth = offset < widths.count ? widths[offset] : 0
            subview.place(
                at: CGPoint(x: x, y: bounds.midY),
                anchor: .leading,
                proposal: ProposedViewSize(width: columnWidth, height: bounds.height)
            )
            x += columnWidth + CGFloat(ClientColumnShare.spacing)
        }
    }

    private func resolvedWidth(_ proposal: ProposedViewSize) -> CGFloat {
        if let proposed = proposal.width, proposed.isFinite, proposed > 0 {
            return proposed
        }
        return CGFloat(ClientColumnShare.minimumRowWidth)
    }

    private func columnWidths(available: CGFloat, count: Int) -> [CGFloat] {
        if count == ClientColumnShare.columns.count {
            return ClientColumnShare.widths(available: Double(available)).map { CGFloat($0) }
        }
        guard count > 0 else { return [] }
        let gaps = CGFloat(ClientColumnShare.spacing) * CGFloat(count - 1)
        let each = max(0, available - gaps) / CGFloat(count)
        return Array(repeating: each, count: count)
    }
}
