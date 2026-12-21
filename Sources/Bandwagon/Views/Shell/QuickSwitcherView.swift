import AppKit
import SwiftUI

/// Spotlight-style ⌘K command palette: jump to any client, filter view, or page,
/// or copy a client's subscription link in one keystroke without leaving your place.
struct QuickSwitcherView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var selectedTab: ContentView.Tab

    @State private var query = ""
    @State private var selectionIndex = 0
    @State private var copiedID: String?
    @FocusState private var fieldFocused: Bool

    private enum Entry: Identifiable {
        case client(Client)
        case command(id: String, title: String, subtitle: String, icon: String, shortcut: String?, run: () -> Void)

        var id: String {
            switch self {
            case .client(let client): "client:\(client.id)"
            case .command(let id, _, _, _, _, _): "cmd:\(id)"
            }
        }
    }

    private var entries: [Entry] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let q = trimmed.lowercased()

        let commands: [Entry] = [
            .command(id: "overview", title: "前往总览", subtitle: "查看套餐余量、预测时间线与热门客户端", icon: "square.grid.2x2", shortcut: "⌘1") {
                selectedTab = .overview
            },
            .command(id: "vps", title: "前往服务器", subtitle: "查看流量历史趋势与机器规格", icon: "server.rack", shortcut: "⌘2") {
                selectedTab = .vps
            },
            .command(id: "clients-all", title: "前往客户端（全部）", subtitle: "浏览与排序所有客户端", icon: "person.2", shortcut: "⌘3") {
                model.clientListFilter = "全部"
                selectedTab = .clients
            },
            .command(id: "clients-online", title: "筛选在线客户端", subtitle: "只看当前正在连接的客户端", icon: "dot.radiowaves.left.and.right", shortcut: nil) {
                model.clientListFilter = "在线"
                selectedTab = .clients
            },
            .command(id: "clients-warn", title: "筛选预警客户端", subtitle: "查看接近配额上限或即将过期的客户端", icon: "exclamationmark.triangle", shortcut: nil) {
                model.clientListFilter = "预警"
                selectedTab = .clients
            },
            .command(id: "refresh", title: "立即刷新数据", subtitle: "重新同步云端主机与客户端中心", icon: "arrow.clockwise", shortcut: "⌘R") {
                Task { await model.load() }
            },
            .command(id: "settings", title: "前往设置", subtitle: "管理服务接入、同步节拍与界面主题", icon: "gearshape", shortcut: "⌘,") {
                selectedTab = .settings
            },
        ]

        let allClients = model.overview.xui?.clients ?? []
        if q.isEmpty {
            let prioritized = allClients
                .sorted { lhs, rhs in
                    let lw = (lhs.isWarned ? 2 : 0) + (lhs.isConnected ? 1 : 0)
                    let rw = (rhs.isWarned ? 2 : 0) + (rhs.isConnected ? 1 : 0)
                    if lw != rw { return lw > rw }
                    return (lhs.used ?? 0) > (rhs.used ?? 0)
                }
                .prefix(6)
                .map(Entry.client)
            return prioritized + Array(commands.prefix(5))
        }

        let matchedClients = allClients.filter { client in
            client.name.lowercased().contains(q) ||
            (client.email?.lowercased().contains(q) ?? false) ||
            (client.inbound?.lowercased().contains(q) ?? false) ||
            (client.protocol?.lowercased().contains(q) ?? false) ||
            client.state.title.lowercased().contains(q)
        }
        .prefix(10)
        .map(Entry.client)

        let matchedCommands = commands.filter { entry in
            guard case let .command(_, title, subtitle, _, _, _) = entry else { return false }
            return title.lowercased().contains(q) || subtitle.lowercased().contains(q)
        }

        return matchedClients + matchedCommands
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.primary.opacity(0.16)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { dismiss() }

            VStack(alignment: .leading, spacing: 0) {
                searchBar
                CardDivider()
                resultsList
                CardDivider()
                footerHints
            }
            .frame(width: Theme.quickSwitcherWidth)
            .panelSurface()
            .padding(.top, 56)
        }
        .onAppear {
            selectionIndex = 0
            fieldFocused = true
        }
        .onChange(of: fieldFocused) { _, focused in
            model.quickSwitcherFocused = focused
        }
        .onDisappear {
            model.quickSwitcherFocused = false
        }
        .onChange(of: query) { _, _ in
            selectionIndex = 0
        }
        .onKeyPress(.escape) {
            dismiss()
            return .handled
        }
        .onKeyPress(.upArrow) {
            let count = entries.count
            guard count > 0 else { return .handled }
            selectionIndex = (selectionIndex - 1 + count) % count
            return .handled
        }
        .onKeyPress(.downArrow) {
            let count = entries.count
            guard count > 0 else { return .handled }
            selectionIndex = (selectionIndex + 1) % count
            return .handled
        }
        .onKeyPress(.return) {
            activateSelected()
            return .handled
        }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.accent)
            TextField("搜索客户端、状态（在线 / 预警）或跳转页面…", text: $query)
                .textFieldStyle(.plain)
                .focusEffectDisabled()
                .font(Theme.ui(14))
                .focused($fieldFocused)
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.secondaryText)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()
                .accessibilityLabel("清空关键词")
            }
            Text("ESC")
                .font(Theme.figure(11, weight: .semibold))
                .foregroundStyle(Theme.tertiaryText)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(Theme.fill, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
        }
        .padding(.horizontal, 16)
        .frame(height: 50)
    }

    @ViewBuilder
    private var resultsList: some View {
        let items = entries
        if items.isEmpty {
            VStack(spacing: 6) {
                Text("没有找到匹配项")
                    .font(Theme.ui(13, weight: .medium))
                Text("试试客户端名称、邮箱、协议或页面名")
                    .font(Theme.label)
                    .foregroundStyle(Theme.secondaryText)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 28)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                            row(for: item, index: index, active: index == clampedSelection(count: items.count))
                                .id(item.id)
                        }
                    }
                    .padding(8)
                }
                .frame(maxHeight: 340)
                .onChange(of: selectionIndex) { _, next in
                    if next >= 0, next < items.count {
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.12)) {
                            proxy.scrollTo(items[next].id, anchor: .center)
                        }
                    }
                }
            }
        }
    }

    private func row(for item: Entry, index: Int, active: Bool) -> some View {
        HStack(spacing: 10) {
            Button {
                selectionIndex = index
                activate(item)
            } label: {
                HStack(spacing: 10) {
                    switch item {
                    case .client(let client):
                        StatusPill(title: client.state.title, tone: client.state.pillTone)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(client.name)
                                .font(Theme.ui(13, weight: .medium))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            if let sub = clientSubtitle(client) {
                                Text(sub)
                                    .font(Theme.ui(11.5))
                                    .foregroundStyle(Theme.secondaryText)
                                    .lineLimit(1)
                            }
                        }
                        Spacer(minLength: 8)
                        Text(ByteFormat.string(client.used))
                            .font(Theme.figure(12.5, weight: .medium))
                            .foregroundStyle(Theme.secondaryText)
                    case let .command(_, title, subtitle, icon, shortcut, _):
                        Image(systemName: icon)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(active ? Theme.accent : Theme.secondaryText)
                            .frame(width: 26, height: 26)
                            .background(Theme.fill, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        VStack(alignment: .leading, spacing: 1) {
                            Text(title)
                                .font(Theme.ui(13, weight: .medium))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Text(subtitle)
                                .font(Theme.ui(11.5))
                                .foregroundStyle(Theme.secondaryText)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 8)
                        if let shortcut {
                            Text(shortcut)
                                .font(Theme.figure(11.5, weight: .medium))
                                .foregroundStyle(Theme.tertiaryText)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()

            if case .client(let client) = item, client.subId?.isEmpty == false {
                let isCopied = copiedID == client.id
                Button {
                    Task {
                        if await model.copyClientSubscription(client, format: .standard) {
                            copiedID = client.id
                            try? await Task.sleep(for: .seconds(1.2))
                            if copiedID == client.id { copiedID = nil }
                        }
                    }
                } label: {
                    Image(systemName: isCopied ? "checkmark" : "link")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(isCopied ? Theme.pillSuccessText : Theme.secondaryText)
                        .frame(width: 28, height: 28)
                        .background(Theme.controlSurface, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()
                .help("复制 \(client.name) 的订阅链接")
                .accessibilityLabel("复制 \(client.name) 的订阅链接")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            active ? Theme.sidebarSelection : Color.clear,
            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
        .onHover { hovering in
            if hovering { selectionIndex = index }
        }
    }

    private var footerHints: some View {
        HStack(spacing: 14) {
            hint(key: "↑↓", text: "选择")
            hint(key: "↵", text: "打开")
            hint(key: "⌘F", text: "客户端筛选")
            Spacer(minLength: 8)
            if let total = model.overview.xui?.clients?.count, total > 0 {
                Text("共 \(total) 个客户端")
                    .font(Theme.label)
                    .foregroundStyle(Theme.tertiaryText)
                    .monospacedDigit()
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    private func hint(key: String, text: String) -> some View {
        HStack(spacing: 5) {
            Text(key)
                .font(Theme.figure(11, weight: .semibold))
                .foregroundStyle(Theme.secondaryText)
                .padding(.horizontal, 5)
                .padding(.vertical, 1.5)
                .background(Theme.fill, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            Text(text)
                .font(Theme.label)
                .foregroundStyle(Theme.tertiaryText)
        }
    }

    private func clientSubtitle(_ client: Client) -> String? {
        var parts: [String] = []
        if let email = client.email, !email.isEmpty, email != client.name { parts.append(email) }
        if let inbound = client.inbound, !inbound.isEmpty { parts.append(inbound) }
        if let warning = client.expiryWarning { parts.append(warning) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func clampedSelection(count: Int) -> Int {
        guard count > 0 else { return 0 }
        return min(max(0, selectionIndex), count - 1)
    }

    private func activateSelected() {
        let items = entries
        guard !items.isEmpty else { return }
        activate(items[clampedSelection(count: items.count)])
    }

    private func activate(_ item: Entry) {
        switch item {
        case .client(let client):
            model.inspectedClientID = client.id
            dismiss()
        case .command(_, _, _, _, _, let run):
            run()
            dismiss()
        }
    }

    private func dismiss() {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.14)) {
            model.showQuickSwitcher = false
        }
    }
}
