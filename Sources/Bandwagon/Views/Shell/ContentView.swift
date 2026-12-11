import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tab: Tab = .overview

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
                    // Cross-fade with a 4pt settle (Batch I); sliding whole
                    // pages was more motion than a tab switch deserves.
                    .transition(.opacity.combined(with: .offset(y: 4)))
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
        // Publish the page selection for the 显示 menu (⌘1/2/3/⌘, live
        // there now, not in zero-size hidden buttons — Batch H).
        .focusedSceneValue(\.selectedTab, $tab)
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
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.16), value: tab)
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
                BrandMark(size: 26)
                Text("Bandwagon")
                    .font(Theme.ui(14, weight: .semibold))
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 20)

            VStack(spacing: 2) {
                ForEach(Tab.primary) { item in
                    sidebarItem(item)
                }
            }
            .padding(.horizontal, 8)

            Spacer()

            if let error = model.error {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.pillWarningText)
                    Text(error)
                        .font(Theme.label)
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(3)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.fill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .padding(.horizontal, 10)
                .padding(.bottom, 8)
            }

            // Settings is pinned apart from the main navigation: a
            // hairline and a breath of space say so (Batch I).
            Rectangle()
                .fill(Theme.hairline)
                .frame(height: 1)
                .padding(.horizontal, 16)
                .padding(.bottom, 10)

            sidebarItem(.settings)
                .padding(.horizontal, 8)
                .padding(.bottom, 14)
        }
        .background {
            VisualEffectView(material: .sidebar)
                .ignoresSafeArea()
        }
        .navigationSplitViewColumnWidth(min: 196, ideal: 208, max: 224)
    }

    private func sidebarItem(_ item: Tab) -> some View {
        SidebarButton(item: item, tab: $tab)
    }

    private var pageBackground: some View {
        Theme.canvas
            .ignoresSafeArea()
    }
}

/// One sidebar destination. Tighter than the old 38pt row (Batch I):
/// 34pt tall, 13pt label, and a selected fill strong enough to find at
/// a glance — at accent 12% it dissolved into the sidebar material.
private struct SidebarButton: View {
    let item: ContentView.Tab
    @Binding var tab: ContentView.Tab
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) {
                tab = item
            }
        } label: {
            HStack(spacing: 9) {
                Image(systemName: item.icon)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(tab == item ? Theme.accent : Color.secondary)
                    .frame(width: 22)
                Text(item.title)
                    .font(Theme.ui(13, weight: tab == item ? .semibold : .medium))
                    .foregroundStyle(.primary)
                Spacer()
            }
            .padding(.horizontal, 10)
            .frame(height: 34)
        }
        .buttonStyle(SidebarButtonStyle(selected: tab == item))
        .accessibilityAddTraits(tab == item ? .isSelected : [])
    }
}

private struct SidebarButtonStyle: ButtonStyle {
    var selected: Bool

    func makeBody(configuration: Configuration) -> some View {
        SidebarButtonBody(
            label: configuration.label,
            isPressed: configuration.isPressed,
            selected: selected
        )
    }

    private struct SidebarButtonBody<Label: View>: View {
        let label: Label
        let isPressed: Bool
        var selected: Bool
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var hovered = false

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
            label
                .background(fill, in: shape)
                .overlay {
                    if selected {
                        shape.strokeBorder(Theme.sidebarHighlight, lineWidth: 1)
                    }
                }
                .contentShape(shape)
                .scaleEffect(isPressed && !reduceMotion ? 0.99 : 1)
                .animation(.easeOut(duration: 0.12), value: hovered)
                .animation(.easeOut(duration: 0.18), value: selected)
                .onHover { hovered = $0 }
        }

        private var fill: Color {
            if selected { return Theme.sidebarSelection }
            if isPressed { return Theme.sidebarPressed }
            return hovered ? Theme.fill : Color.clear
        }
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
