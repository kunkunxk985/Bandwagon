import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("BandwagonSidebarExpanded") private var isSidebarExpanded = true
    @State private var tab: Tab = .overview
    @State private var detailWidth: CGFloat = 1032

    enum Tab: String, Hashable, CaseIterable, Identifiable {
        case overview, vps, clients, settings
        var id: String { rawValue }

        var title: String {
            switch self {
            case .overview: "总览"
            case .vps: "服务器"
            case .clients: "客户端"
            case .settings: "设置"
            }
        }

        var icon: String {
            switch self {
            case .overview: "house"
            case .vps: "server.rack"
            case .clients: "laptopcomputer"
            case .settings: "gearshape"
            }
        }

        static var primary: [Tab] {
            allCases.filter { $0 != .settings }
        }
    }

    private var docksInspectorInline: Bool {
        detailWidth >= Theme.inspectorSplitThreshold
    }

    var body: some View {
        ZStack {
            shellLayout
            if model.showQuickSwitcher {
                QuickSwitcherView(selectedTab: $tab)
                    .environment(model)
                    .transition(.opacity)
                    .zIndex(20)
            }
        }
        .ignoresSafeArea(.container, edges: .top)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: model.showQuickSwitcher)
        .onChange(of: model.requestedTabRawValue) { _, raw in
            guard let raw, let target = Tab(rawValue: raw) else { return }
            tab = target
            model.requestedTabRawValue = nil
        }
    }

    private var shellLayout: some View {
        HStack(spacing: 0) {
            if isSidebarExpanded {
                sidebar
                    .frame(width: Theme.sidebarWidth)
                    .transition(
                        reduceMotion
                            ? .opacity
                            : .move(edge: .leading).combined(with: .opacity)
                    )

                Rectangle()
                    .fill(Theme.sidebarDivider)
                    .frame(width: 1)
                    .ignoresSafeArea()
            }

            mainCanvas
        }
        .ignoresSafeArea(.container, edges: .top)
        .background(WindowChrome())
        .focusedSceneValue(\.selectedTab, $tab)
        .focusedSceneValue(\.sidebarExpanded, $isSidebarExpanded)
        .task {
            if DevSnapshot.directory != nil {
                await DevSnapshot.run(model: model) { tab = $0 }
            }
        }
        .animation(
            reduceMotion ? nil : .spring(response: 0.26, dampingFraction: 0.90),
            value: isSidebarExpanded
        )
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.16), value: tab)
    }

    private var mainCanvas: some View {
        ZStack(alignment: .trailing) {
            HStack(spacing: 0) {
                ZStack {
                    pageBackground
                    residentPage(.overview) { OverviewView(selectedTab: $tab) }
                    residentPage(.vps) { VPSView(selectedTab: $tab) }
                    residentPage(.clients) { ClientsView(selectedTab: $tab) }
                    residentPage(.settings) { SettingsView() }
                }
                if docksInspectorInline, let id = model.inspectedClientID {
                    Rectangle()
                        .fill(Theme.hairline)
                        .frame(width: 1)
                        .ignoresSafeArea()
                    ClientDetailSheet(clientID: id)
                        .environment(model)
                        .frame(width: Theme.inspectorWidth)
                        .background(Theme.elevated)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }

            if !docksInspectorInline, let id = model.inspectedClientID {
                Color.primary.opacity(0.10)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture {
                        model.inspectedClientID = nil
                    }
                    .transition(.opacity)

                HStack(spacing: 0) {
                    Rectangle()
                        .fill(Theme.border)
                        .frame(width: 1)
                    ClientDetailSheet(clientID: id)
                        .environment(model)
                        .frame(width: min(Theme.inspectorWidth, max(320, detailWidth - 48)))
                        .background(Theme.elevated)
                }
                .shadow(color: Theme.panelShadowAmbient, radius: 22, x: -6, y: 0)
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        // Collapsed state: show sidebar expand button + quick-jump search icon (hidden when sidebar is expanded).
        .overlay(alignment: .topLeading) {
            if !isSidebarExpanded {
                HStack(spacing: 5) {
                    SidebarChromeIconButton(
                        systemName: "sidebar.left",
                        helpText: "展开侧边栏 (⌃⌘S)",
                        showsBorderWhenIdle: true
                    ) {
                        isSidebarExpanded = true
                    }
                    SidebarChromeIconButton(
                        systemName: "magnifyingglass",
                        helpText: "快速跳转 (⌘K)",
                        showsBorderWhenIdle: true
                    ) {
                        model.showQuickSwitcher = true
                    }
                }
                .padding(.leading, 78)
                .padding(.top, Theme.topBarInset)
                .transition(.opacity)
            }
        }
        // Top-right floating status & manual refresh capsule aligned on the same top centerline.
        .overlay(alignment: .topTrailing) {
            CanvasStatusCapsule { destination in
                tab = destination
            }
            .padding(.top, Theme.topBarInset)
            .padding(.trailing, 20)
        }
        // Transient 2s toast capsule for clipboard actions only.
        .overlay(alignment: .bottom) {
            if let toast = model.toastMessage {
                FloatingToastCapsule(message: toast)
                    .padding(.bottom, 18)
                    .transition(
                        reduceMotion
                            ? .opacity
                            : .move(edge: .bottom).combined(with: .opacity)
                    )
                    .allowsHitTesting(false)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { detailWidth = $0 }
        .animation(
            reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.88),
            value: model.inspectedClientID != nil
        )
        .animation(
            reduceMotion ? nil : .spring(response: 0.26, dampingFraction: 0.86),
            value: model.toastMessage
        )
    }

    static func shortAgeLabel(_ timestamp: Double, now: Date) -> String {
        let date = Date(timeIntervalSince1970: timestamp)
        let age = now.timeIntervalSince(date)
        if age < 60 { return "刚刚" }
        if age < 3600 { return "\(Int(age / 60)) 分钟前" }
        if Calendar.current.isDate(date, inSameDayAs: now) {
            return DateFormats.string("HH:mm", date)
        }
        return DateFormats.string("M/d HH:mm", date)
    }

    static func updatedLabel(_ timestamp: Double, now: Date) -> String {
        "更新于 \(shortAgeLabel(timestamp, now: now))"
    }

    // MARK: - Full-Height Seamless Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Expanded state top row: keep ONLY the sidebar collapse icon (QuickJumpPill below already covers ⌘K search).
            HStack(spacing: 4) {
                Color.clear
                    .frame(width: 68, height: 24)
                Spacer(minLength: 4)
                SidebarChromeIconButton(
                    systemName: "sidebar.left",
                    helpText: "收起侧边栏 (⌃⌘S)",
                    showsBorderWhenIdle: false
                ) {
                    isSidebarExpanded = false
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, Theme.topBarInset)
            .padding(.bottom, 12)

            HStack(spacing: 9) {
                BrandMark(size: 24)
                Text("Bandwagon")
                    .font(Theme.ui(14, weight: .semibold))
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)

            QuickJumpPill {
                model.showQuickSwitcher = true
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 16)

            VStack(spacing: 2) {
                ForEach(Tab.primary) { item in
                    sidebarItem(item)
                }
            }
            .padding(.horizontal, 10)

            Spacer()

            ForEach(serviceNotices, id: \.title) { notice in
                Button {
                    tab = notice.tab
                } label: {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.pillWarningText)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(notice.title)
                                .font(Theme.ui(11, weight: .semibold))
                                .foregroundStyle(.primary)
                            Text(notice.message)
                                .font(Theme.label)
                                .foregroundStyle(Theme.secondaryText)
                                .lineLimit(3)
                                .multilineTextAlignment(.leading)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.fill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()
                .padding(.horizontal, 10)
                .padding(.bottom, 8)
            }

            sidebarItem(.settings)
                .padding(.horizontal, 10)
                .padding(.bottom, 14)
        }
        .frame(maxHeight: .infinity)
        .background {
            ZStack {
                VisualEffectView(material: .sidebar, blendingMode: .behindWindow)
                Theme.sidebarBackdrop
            }
            .ignoresSafeArea()
        }
    }

    private var serviceNotices: [(title: String, message: String, tab: Tab)] {
        var items: [(title: String, message: String, tab: Tab)] = []
        if let message = model.overview.bwh?.error {
            items.append(("Bandwagon", message, .overview))
        }
        if let message = model.overview.xui?.error {
            items.append(("3X-UI", message, .clients))
        }
        return items
    }

    private func residentPage<Content: View>(_ item: Tab, @ViewBuilder content: () -> Content) -> some View {
        content()
            .opacity(tab == item ? 1 : 0)
            .allowsHitTesting(tab == item)
            .accessibilityHidden(tab != item)
            .zIndex(tab == item ? 1 : 0)
    }

    private func sidebarItem(_ item: Tab) -> some View {
        SidebarButton(item: item, tab: $tab)
    }

    private var pageBackground: some View {
        Theme.canvas
            .ignoresSafeArea()
    }
}

/// Top-row circular monochrome icon button (sidebar toggle & quick jump trigger).
private struct SidebarChromeIconButton: View {
    let systemName: String
    let helpText: String
    var showsBorderWhenIdle: Bool = false
    let action: () -> Void

    @State private var hovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(hovered ? Color.primary : Theme.secondaryText)
                .frame(width: 24, height: 24)
                .background(
                    hovered ? Theme.rowPressed : (showsBorderWhenIdle ? Theme.surface : Color.clear),
                    in: Circle()
                )
                .overlay {
                    if showsBorderWhenIdle || hovered {
                        Circle()
                            .strokeBorder(Theme.border, lineWidth: 1)
                    }
                }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .onHover { hovered = $0 }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hovered)
        .help(helpText)
        .accessibilityLabel(helpText)
    }
}

/// Ephemeral feedback pill shown only for 2 seconds after clipboard actions.
private struct FloatingToastCapsule: View {
    let message: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.pillSuccessText)
            Text(message)
                .font(Theme.ui(12.5, weight: .medium))
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
        .padding(.horizontal, 14)
        .frame(height: 34)
        .background(Theme.surface, in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.border, lineWidth: 1))
        .shadow(color: Theme.panelShadowAmbient, radius: 14, y: 6)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(message)
    }
}

/// Discoverable ⌘K search trigger in the sidebar.
private struct QuickJumpPill: View {
    let action: () -> Void
    @State private var hovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.secondaryText)
                Text("快速跳转")
                    .font(Theme.ui(12.5))
                    .foregroundStyle(Theme.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("⌘K")
                    .font(Theme.figure(11, weight: .medium))
                    .foregroundStyle(Theme.tertiaryText)
            }
            .padding(.horizontal, 11)
            .frame(height: 31)
            .background(
                hovered ? Theme.rowPressed : Theme.fill.opacity(0.75),
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Theme.hairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .onHover { hovered = $0 }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hovered)
        .help("快速搜索客户端或跳转页面 (⌘K)")
        .accessibilityLabel("快速跳转")
    }
}

/// Sidebar navigation row: monochrome SF Symbol + soft cool-neutral rounded
/// capsule fill when selected (zero blue outline, zero blue fill).
private struct SidebarButton: View {
    @Environment(AppModel.self) private var model
    let item: ContentView.Tab
    @Binding var tab: ContentView.Tab
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isSelected: Bool { tab == item }

    var body: some View {
        Button {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) {
                tab = item
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: item.icon)
                    .font(.system(size: 14, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Color.primary : Theme.secondaryText)
                    .frame(width: 20)
                Text(item.title)
                    .font(Theme.ui(13, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? Color.primary : Theme.secondaryText)
                Spacer(minLength: 4)
                sidebarBadge
            }
            .padding(.horizontal, 11)
            .frame(height: 34)
        }
        .buttonStyle(NeutralSidebarButtonStyle(selected: isSelected))
        .focusEffectDisabled()
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private var sidebarBadge: some View {
        switch item {
        case .vps:
            if model.overview.bwh?.usedBytes != nil {
                Circle()
                    .fill(serverHealthColor)
                    .frame(width: 7, height: 7)
                    .accessibilityLabel(model.overview.bwh?.healthLabel ?? "服务器状态")
            }
        case .clients:
            let warnings = model.overview.xui?.clients?.filter(\.isWarned).count ?? 0
            if warnings > 0 {
                Text("\(warnings)")
                    .font(Theme.figure(11, weight: .semibold))
                    .foregroundStyle(Theme.secondaryText)
                    .padding(.horizontal, 5.5)
                    .frame(minWidth: 18)
                    .frame(height: 18)
                    .background(Theme.fill, in: Capsule())
                    .accessibilityLabel("\(warnings) 个预警")
            }
        case .overview, .settings:
            EmptyView()
        }
    }

    private var serverHealthColor: Color {
        switch model.overview.bwh?.healthTone {
        case .success: ClientState.online.swiftColor
        case .danger: ClientState.off.swiftColor
        case .warning: ClientState.warn.swiftColor
        default: Theme.tertiaryText
        }
    }
}

private struct NeutralSidebarButtonStyle: ButtonStyle {
    var selected: Bool

    func makeBody(configuration: Configuration) -> some View {
        NeutralSidebarButtonBody(
            label: configuration.label,
            isPressed: configuration.isPressed,
            selected: selected
        )
    }

    private struct NeutralSidebarButtonBody<Label: View>: View {
        let label: Label
        let isPressed: Bool
        var selected: Bool
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var hovered = false

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
            label
                .background(fill, in: shape)
                .contentShape(shape)
                .scaleEffect(isPressed && !reduceMotion ? 0.99 : 1)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hovered)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: selected)
                .onHover { hovered = $0 }
        }

        private var fill: Color {
            if selected { return Theme.sidebarNeutralSelection }
            if isPressed { return Theme.rowPressed }
            return hovered ? Theme.sidebarNeutralHover : Color.clear
        }
    }
}
