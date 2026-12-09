import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tab: Tab = .overview
    @State private var sidebarHover: Tab?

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
            case .overview: "square.grid.2x2"
            case .vps: "server.rack"
            case .clients: "person.2"
            case .settings: "gearshape"
            }
        }

        /// Destinations under the wordmark. Settings is pinned to the bottom of the sidebar.
        static var primary: [Tab] {
            allCases.filter { $0 != .settings }
        }
    }

    var body: some View {
        splitView
    }

    private var splitView: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            VStack(spacing: 0) {
                ZStack {
                    pageBackground
                    Group {
                        switch tab {
                        case .overview: OverviewView(selectedTab: $tab)
                        case .vps: VPSView(selectedTab: $tab)
                        case .clients: ClientsView(selectedTab: $tab)
                        case .settings: SettingsView()
                        }
                    }
                    // A plain cross-fade; sliding whole pages was more motion than a tab
                    // switch deserves.
                    .transition(.opacity)
                }
                // The status bar lives under the content only: the sidebar runs
                // full height to the window bottom, so no seam sits beneath it.
                ShellStatusBar()
            }
            // No painted toolbar background: the system material is left in place so the
            // window buttons sit on the sidebar's surface. Painting the canvas colour
            // here produced an opaque strip across the top with a hard seam where the
            // sidebar started, and left the buttons on flat colour instead of material.
            // The capsules themselves are pinned in RefreshToolbar; they are AppKit and
            // do not follow preferredColorScheme.
            .toolbar(removing: .title)
            .toolbar {
                RefreshToolbar(model: model)
            }
        }
        .navigationSplitViewStyle(.balanced)
        .background(WindowChrome())
        .background {
            // macOS HIG standard keyboard shortcuts for tab navigation
            Group {
                Button("总览") { switchTab(to: .overview) }
                    .keyboardShortcut("1", modifiers: .command)
                Button("服务器") { switchTab(to: .vps) }
                    .keyboardShortcut("2", modifiers: .command)
                Button("客户端") { switchTab(to: .clients) }
                    .keyboardShortcut("3", modifiers: .command)
                Button("设置") { switchTab(to: .settings) }
                    .keyboardShortcut(",", modifiers: .command)
            }
            .frame(width: 0, height: 0)
            .opacity(0)
            .accessibilityHidden(true)
        }
        .sheet(isPresented: Binding(
            get: { model.inspectedClientID != nil },
            set: { if !$0 { model.inspectedClientID = nil } }
        )) {
            if let id = model.inspectedClientID {
                ClientDetailSheet(clientID: id)
                    .environment(model)
            }
        }
        .task {
            if DevSnapshot.directory != nil {
                await DevSnapshot.run(model: model) { tab = $0 }
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: tab)
    }

    private func switchTab(to target: Tab) {
        withAnimation(reduceMotion ? nil : .interactiveSpring(response: 0.18, dampingFraction: 0.9)) {
            tab = target
        }
    }

    static func updatedLabel(_ timestamp: Double, now: Date) -> String {
        let date = Date(timeIntervalSince1970: timestamp)
        let age = now.timeIntervalSince(date)
        if age < 60 { return "更新于 刚刚" }
        if age < 3600 { return "更新于 \(Int(age / 60)) 分钟前" }
        if Calendar.current.isDate(date, inSameDayAs: now) {
            return "更新于 \(DateFormats.string("HH:mm", date))"
        }
        return "更新于 \(DateFormats.string("M/d HH:mm", date))"
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 9) {
                BrandMark(size: 24)
                Text("Bandwagon")
                    .font(Theme.ui(14, weight: .semibold))
            }
            .padding(.horizontal, 18)
            .padding(.top, 16)
            .padding(.bottom, 26)

            VStack(spacing: 4) {
                ForEach(Tab.primary) { item in
                    sidebarItem(item)
                }
            }
            .padding(.horizontal, 10)

            Spacer()

            if let error = model.error {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.warning)
                    Text(error)
                        .font(Theme.label)
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(3)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.fill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .padding(.horizontal, 10)
                .padding(.bottom, 8)
            }

            sidebarItem(.settings)
                .padding(.horizontal, 10)
                .padding(.bottom, 14)
        }
        .background {
            VisualEffectView(material: .sidebar)
                .ignoresSafeArea()
        }
        .navigationSplitViewColumnWidth(min: 196, ideal: 214, max: 232)
    }

    private func sidebarItem(_ item: Tab) -> some View {
        SidebarButton(item: item, tab: $tab, isHovered: sidebarHover == item)
            .onHover { hovering in
                if hovering { sidebarHover = item } else if sidebarHover == item { sidebarHover = nil }
            }
    }

    private var pageBackground: some View {
        Theme.canvas
            .ignoresSafeArea()
    }
}

private struct SidebarButton: View {
    let item: ContentView.Tab
    @Binding var tab: ContentView.Tab
    var isHovered: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button {
            withAnimation(reduceMotion ? nil : .interactiveSpring(response: 0.18, dampingFraction: 0.9)) {
                tab = item
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: item.icon)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(tab == item ? Theme.accent : Color.secondary)
                    .frame(width: 20)
                Text(item.title)
                    .font(Theme.ui(14, weight: tab == item ? .semibold : .regular))
                    .foregroundStyle(.primary)
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
            .background(
                tab == item
                ? Theme.accent.opacity(0.12)
                : (isHovered ? Theme.fill : Color.clear),
                in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(tab == item ? .isSelected : [])
    }
}

/// Freshness label and refresh button, pushed to the trailing edge. With the title
/// removed the toolbar would otherwise pack them against the sidebar toggle.
private struct RefreshToolbar: ToolbarContent {
    let model: AppModel

    var body: some ToolbarContent {
        ToolbarItem(placement: .automatic) {
            // The glass capsule the system draws around a toolbar item is sized to its
            // content, so the breathing room has to come from padding in here — there
            // is no outer knob for it. Horizontal only: the height was already right,
            // and padding vertically just made the capsule look puffy.
            HStack(spacing: 12) {
                if let fetchedAt = model.overview.fetchedAt {
                    // Ticks, so the age stays honest while the window sits
                    // open, and falls back to a date once it is a day old.
                    TimelineView(.periodic(from: .now, by: 30)) { context in
                        Text(ContentView.updatedLabel(fetchedAt, now: context.date))
                            .font(Theme.label)
                            .foregroundStyle(model.isStale ? ClientState.warn.swiftColor : Theme.secondaryText)
                            .monospacedDigit()
                    }
                }
                Button {
                    Task { await model.load() }
                } label: {
                    if model.loading {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                .disabled(model.loading)
                .help("刷新 (⌘R)")
            }
            .padding(.horizontal, 14)
            // Inside the item, so the walk reaches the glass capsule AppKit wraps
            // around this control. Zero size and no hit testing: it must not change
            // the capsule or steal the refresh click.
            .overlay {
                ToolbarItemAppearance(mode: model.settings.appearance)
                    .frame(width: 0, height: 0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
}
