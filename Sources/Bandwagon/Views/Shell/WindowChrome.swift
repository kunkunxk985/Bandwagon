import AppKit
import Observation
import SwiftUI

/// Thin wrapper over `NSVisualEffectView` for material backdrops.
struct VisualEffectView: NSViewRepresentable {
    var material: NSVisualEffectView.Material
    var blendingMode: NSVisualEffectView.BlendingMode = .withinWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

/// Configures the hosting window for a Gemini-style seamless full-height sidebar:
/// transparent hidden titlebar, no toolbar, no separator hairline, and full-size content.
struct WindowChrome: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            Self.configure(view.window)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            Self.configure(nsView.window)
        }
    }

    @MainActor
    private static func configure(_ window: NSWindow?) {
        guard let window else { return }
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.titlebarSeparatorStyle = .none
        if window.toolbar != nil {
            window.toolbar = nil
        }
        if !window.styleMask.contains(.fullSizeContentView) {
            window.styleMask.insert(.fullSizeContentView)
        }
    }
}

extension AppearanceMode {
    /// Light and dark force that scheme. System installs the Mac's current
    /// scheme. `nil` is not returned: after `preferredColorScheme(.dark)`,
    /// clearing the override does not restore a light Mac.
    func colorScheme(systemGeneration: Int) -> ColorScheme? {
        if ProcessInfo.processInfo.environment["BANDWAGON_SNAPSHOT_APPEARANCE"] == "dark" {
            return .dark
        }
        switch self {
        case .light:
            return .light
        case .dark:
            return .dark
        case .system:
            _ = systemGeneration
            return SystemInterfaceStyle.colorScheme
        }
    }

    /// A concrete appearance. System resolves the current OS style on every
    /// call. Assigning `nil` after `darkAqua` leaves the last concrete
    /// appearance in place, so 系统 on a light Mac stays dark.
    var nsAppearance: NSAppearance? {
        switch self {
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        case .system: return SystemInterfaceStyle.nsAppearance
        }
    }
}

/// Live OS appearance. `AppleInterfaceStyle` is the Mac setting.
enum SystemInterfaceStyle {
    static var colorScheme: ColorScheme {
        interfaceIsDark ? .dark : .light
    }

    static var nsAppearance: NSAppearance? {
        NSAppearance(named: interfaceIsDark ? .darkAqua : .aqua)
    }

    private static var interfaceIsDark: Bool {
        AppearanceMode.interfaceStyleIsDark(UserDefaults.standard.string(forKey: "AppleInterfaceStyle"))
    }
}

/// Bumped when the Mac theme changes so a follow-system window re-reads
/// `SystemInterfaceStyle`. The saved choice stays `.system`.
@MainActor
@Observable
final class SystemAppearance {
    static let shared = SystemAppearance()
    private(set) var generation = 0

    func noteSystemChange() {
        generation &+= 1
    }
}

/// Pushes the saved appearance onto the process and every window.
struct WindowAppearance: NSViewRepresentable {
    var mode: AppearanceMode

    func makeNSView(context: Context) -> NSView {
        let view = AppearanceAnchor()
        view.mode = mode
        WindowAppearance.apply(mode, deferIfNoWindow: true)
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        let anchor = nsView as? AppearanceAnchor
        anchor?.mode = mode
        WindowAppearance.apply(mode, deferIfNoWindow: nsView.window == nil)
        anchor?.push()
    }

    private static var isApplying = false
    private static var syncingChrome = false
    private static var generation = 0
    private static var applied: AppearanceMode?

    static func apply(_ mode: AppearanceMode, deferIfNoWindow: Bool, refreshWindows: Bool = false) {
        AppearanceBridge.shared.follow(mode)
        guard ProcessInfo.processInfo.environment["BANDWAGON_SNAPSHOT_APPEARANCE"] == nil else { return }
        guard !isApplying else { return }
        isApplying = true
        defer { isApplying = false }
        let modeChanged = applied != mode
        guard modeChanged || refreshWindows || deferIfNoWindow else { return }
        if modeChanged || refreshWindows {
            applied = mode
            generation &+= 1
            install(mode)
            let ticket = generation
            Task { @MainActor in
                guard WindowAppearance.generation == ticket else { return }
                WindowAppearance.reinstall(mode)
            }
        }
        guard deferIfNoWindow else { return }
        let ticket = generation
        Task { @MainActor in
            guard WindowAppearance.generation == ticket else { return }
            guard ProcessInfo.processInfo.environment["BANDWAGON_SNAPSHOT_APPEARANCE"] == nil else { return }
            WindowAppearance.assignWindows(mode.nsAppearance)
        }
    }

    private static func install(_ mode: AppearanceMode) {
        let appearance = mode.nsAppearance
        NSApp.appearance = appearance
        assignWindows(appearance)
    }

    private static func reinstall(_ mode: AppearanceMode) {
        guard ProcessInfo.processInfo.environment["BANDWAGON_SNAPSHOT_APPEARANCE"] == nil else { return }
        guard !isApplying else { return }
        isApplying = true
        install(mode)
        isApplying = false
    }

    private static func assignWindows(_ appearance: NSAppearance?) {
        let token = appearance?.name
        for window in NSApp.windows {
            if window.appearance?.name != token {
                window.appearance = appearance
            }
            syncChrome(AppearanceBridge.shared.mode, window: window)
        }
    }

    fileprivate static func syncChrome(_ mode: AppearanceMode, window: NSWindow) {
        guard ProcessInfo.processInfo.environment["BANDWAGON_SNAPSHOT_APPEARANCE"] == nil else { return }
        window.titlebarSeparatorStyle = .none
        guard window.toolbar != nil else { return }
        guard !syncingChrome else { return }
        syncingChrome = true
        defer { syncingChrome = false }

        let appearance = mode.nsAppearance
        let content = window.contentView
        let theme = content?.superview
        for item in window.toolbar?.items ?? [] {
            guard let itemView = item.view else { continue }
            pinItemChain(appearance, from: itemView, content: content, theme: theme)
        }
    }

    fileprivate static func pinItemChain(_ mode: AppearanceMode, from start: NSView) {
        guard let window = start.window else { return }
        syncChrome(mode, window: window)
        pinItemChain(
            mode.nsAppearance,
            from: start,
            content: window.contentView,
            theme: window.contentView?.superview
        )
    }

    private static func pinItemChain(
        _ appearance: NSAppearance?,
        from start: NSView,
        content: NSView?,
        theme: NSView?
    ) {
        var current: NSView? = start
        var hops = 0
        while let view = current, hops < 5 {
            if view === content || view === theme { break }
            let name = String(describing: type(of: view))
            if name.contains("Titlebar") || name.contains("ThemeFrame") { break }
            if name.contains("Toolbar") && !name.contains("Item") && !name.contains("Glass") && !name.contains("Button") {
                break
            }
            if view.appearance?.name != appearance?.name {
                view.appearance = appearance
            }
            current = view.superview
            hops += 1
        }
    }
}

struct ToolbarItemAppearance: NSViewRepresentable {
    var mode: AppearanceMode

    func makeNSView(context: Context) -> NSView {
        let view = AppearanceAnchor()
        view.pinsItemCapsule = true
        view.mode = mode
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        guard let anchor = nsView as? AppearanceAnchor else { return }
        anchor.pinsItemCapsule = true
        anchor.mode = mode
        anchor.push()
    }
}

private final class AppearanceAnchor: NSView {
    var mode: AppearanceMode = .system
    var pinsItemCapsule = false

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        push()
        DispatchQueue.main.async { [weak self] in self?.push() }
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        pinsItemCapsule ? nil : super.hitTest(point)
    }

    fileprivate func push() {
        guard let window else { return }
        if pinsItemCapsule {
            WindowAppearance.pinItemChain(mode, from: self)
        } else {
            WindowAppearance.syncChrome(mode, window: window)
        }
    }
}

@MainActor
private final class AppearanceBridge: NSObject {
    static let shared = AppearanceBridge()
    var mode: AppearanceMode = .system
    private var observing = false

    func follow(_ mode: AppearanceMode) {
        self.mode = mode
        guard !observing else { return }
        observing = true
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(systemThemeChanged(_:)),
            name: Notification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(accessibilityOptionsChanged(_:)),
            name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil
        )
    }

    @objc nonisolated private func systemThemeChanged(_ notification: Notification) {
        Task { @MainActor in
            if AppearanceBridge.shared.mode == .system {
                SystemAppearance.shared.noteSystemChange()
            }
            WindowAppearance.apply(
                AppearanceBridge.shared.mode,
                deferIfNoWindow: false,
                refreshWindows: true
            )
        }
    }

    @objc nonisolated private func accessibilityOptionsChanged(_ notification: Notification) {
        Task { @MainActor in
            SystemAppearance.shared.noteSystemChange()
            for window in NSApp.windows {
                window.contentView?.markNeedsDisplayRecursively()
            }
        }
    }
}

private extension NSView {
    func markNeedsDisplayRecursively() {
        needsDisplay = true
        for subview in subviews {
            subview.markNeedsDisplayRecursively()
        }
    }
}
