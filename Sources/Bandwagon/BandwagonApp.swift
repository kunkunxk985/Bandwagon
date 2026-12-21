import SwiftUI

/// The main window's selected page, published by `ContentView` so the
/// 显示 menu can switch pages. Menu commands are the discoverable home
/// for ⌘1/2/3/⌘, — they used to be zero-size hidden buttons (Batch H).
private struct SelectedTabKey: FocusedValueKey {
    typealias Value = Binding<ContentView.Tab>
}

/// Sidebar expand/collapse state published by `ContentView` for the 显示 menu.
private struct SidebarExpandedKey: FocusedValueKey {
    typealias Value = Binding<Bool>
}

/// Settings' save action, published by `SettingsView` while it is on
/// screen, so ⌘S lives in the File menu instead of a hidden button.
/// `isEnabled` mirrors the unsaved-changes state.
struct SettingsSaveCommand {
    var isEnabled: Bool
    var save: () -> Void
}

private struct SettingsSaveKey: FocusedValueKey {
    typealias Value = SettingsSaveCommand
}

extension FocusedValues {
    var selectedTab: Binding<ContentView.Tab>? {
        get { self[SelectedTabKey.self] }
        set { self[SelectedTabKey.self] = newValue }
    }

    var sidebarExpanded: Binding<Bool>? {
        get { self[SidebarExpandedKey.self] }
        set { self[SidebarExpandedKey.self] = newValue }
    }

    var settingsSave: SettingsSaveCommand? {
        get { self[SettingsSaveKey.self] }
        set { self[SettingsSaveKey.self] = newValue }
    }
}

@main
struct BandwagonApp: App {
    static let mainWindowID = "main"

    @State private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(MenuBarPreference.key) private var showMenuBar = true
    @FocusedBinding(\.selectedTab) private var selectedTab
    @FocusedBinding(\.sidebarExpanded) private var sidebarExpanded
    @FocusedValue(\.settingsSave) private var settingsSave

    init() {
        AppFonts.register()
    }

    var body: some Scene {
        WindowGroup(id: Self.mainWindowID) {
            AppRootView()
                .environment(model)
                .frame(minWidth: 1040, minHeight: 680)
                .background(WindowChrome())
                .onChange(of: scenePhase) { _, phase in
                    switch phase {
                    case .active:
                        // Returning to the window is exactly when stale numbers are
                        // most misleading, so top up if the snapshot has aged out.
                        Task { await model.refreshIfStale() }
                        model.startAutoRefresh()
                    case .background:
                        // The menu bar item keeps showing the numbers after the
                        // window is gone, so it keeps polling; without it, rest.
                        if !showMenuBar {
                            model.stopAutoRefresh()
                        }
                    default:
                        break
                    }
                }
        }
        .defaultSize(width: 1240, height: 800)
        .windowResizability(.contentMinSize)
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .saveItem) {
                Button("保存设置") { settingsSave?.save() }
                    .keyboardShortcut("s", modifiers: .command)
                    .disabled(settingsSave?.isEnabled != true)
            }
            CommandGroup(after: .toolbar) {
                Button("刷新") { Task { await model.load() } }
                    .keyboardShortcut("r", modifiers: .command)
                Button("快速跳转…") { model.showQuickSwitcher.toggle() }
                    .keyboardShortcut("k", modifiers: .command)
                    .disabled(selectedTab == nil)
                Button("查找客户端…") {
                    selectedTab = .clients
                    model.showQuickSwitcher = false
                    model.focusClientSearchCount += 1
                }
                .keyboardShortcut("f", modifiers: .command)
                .disabled(selectedTab == nil)
                // ⌘C copies the subscription only when a client is open and no
                // text field owns the selection. Disabled, the shortcut falls
                // through to the field.
                Button("复制订阅链接") { Task { await model.copyInspectedSubscriptionLink() } }
                    .keyboardShortcut("c", modifiers: .command)
                    .disabled(model.inspectedClientID == nil || model.suppressesSubscriptionCopy)
            }
            CommandMenu("显示") {
                Button(sidebarExpanded == false ? "显示侧边栏" : "收起侧边栏") {
                    sidebarExpanded?.toggle()
                }
                .keyboardShortcut("s", modifiers: [.command, .control])
                .disabled(sidebarExpanded == nil)
                Divider()
                pageButton(.overview, shortcut: "1")
                pageButton(.vps, shortcut: "2")
                pageButton(.clients, shortcut: "3")
                Divider()
                pageButton(.settings, shortcut: ",")
            }
        }

        MenuBarExtra(isInserted: $showMenuBar) {
            MenuBarPanel()
                .environment(model)
        } label: {
            MenuBarLabel()
                .environment(model)
        }
        .menuBarExtraStyle(.window)
    }

    /// One 显示-menu page item, checkmarked when it is the current page.
    /// Disabled while the main window is not showing the shell (first-run
    /// wizard), when no tab binding is published.
    @ViewBuilder
    private func pageButton(_ tab: ContentView.Tab, shortcut: KeyEquivalent) -> some View {
        Button {
            selectedTab = tab
        } label: {
            if selectedTab == tab {
                Label(tab.title, systemImage: "checkmark")
            } else {
                Text(tab.title)
            }
        }
        .keyboardShortcut(shortcut, modifiers: .command)
        .disabled(selectedTab == nil)
    }
}
