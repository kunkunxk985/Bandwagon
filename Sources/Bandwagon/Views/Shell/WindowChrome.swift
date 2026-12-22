import AppKit
import Observation
import SwiftUI

/// Thin wrapper over `NSVisualEffectView` for native macOS translucent backdrops.
struct VisualEffectView: NSViewRepresentable {
    var material: NSVisualEffectView.Material
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow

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

/// Configures the hosting `NSWindow` for a seamless full-height sidebar and canvas:
/// transparent hidden titlebar, `.fullSizeContentView`, no baseline separator, and
/// no opaque titlebar backdrop strip.
///
/// Uses a dedicated `WindowChromeAnchor` subclass that hooks `viewDidMoveToWindow()`
/// and `layout()` so the configuration always lands after SwiftUI attaches and
/// updates the `NSWindow` (avoiding the race where `view.window` was nil in `makeNSView`).
struct WindowChrome: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        WindowChromeAnchor()
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        (nsView as? WindowChromeAnchor)?.applyChrome()
    }

    @MainActor
    static func configure(_ window: NSWindow?) {
        guard let window else { return }
        if !window.styleMask.contains(.fullSizeContentView) {
            window.styleMask.insert(.fullSizeContentView)
        }
        if !window.titlebarAppearsTransparent {
            window.titlebarAppearsTransparent = true
        }
        if window.titleVisibility != .hidden {
            window.titleVisibility = .hidden
        }
        if window.titlebarSeparatorStyle != .none {
            window.titlebarSeparatorStyle = .none
        }
        if window.toolbar != nil {
            window.toolbar = nil
        }
        // Clear every opaque / visual-effect / pocket decoration inside NSTitlebarContainerView
        // while keeping the three standard traffic-light NSButtons and their ancestor chain intact.
        let buttons = [
            window.standardWindowButton(.closeButton),
            window.standardWindowButton(.miniaturizeButton),
            window.standardWindowButton(.zoomButton),
        ].compactMap { $0 }
        var keptViews = Set<ObjectIdentifier>()
        for button in buttons {
            var cursor: NSView? = button
            while let current = cursor {
                keptViews.insert(ObjectIdentifier(current))
                cursor = current.superview
            }
        }
        if let themeFrame = window.contentView?.superview {
            for child in themeFrame.subviews {
                let className = String(describing: type(of: child))
                if className.contains("Titlebar") {
                    clearTitlebarBackdrops(in: child, keeping: keptViews)
                }
            }
        }
    }

    @MainActor
    private static func clearTitlebarBackdrops(in view: NSView, keeping keptViews: Set<ObjectIdentifier>) {
        if !keptViews.contains(ObjectIdentifier(view)) {
            if !(view is NSControl) {
                view.isHidden = true
                view.alphaValue = 0
            }
            return
        }
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.clear.cgColor
        for subview in view.subviews {
            clearTitlebarBackdrops(in: subview, keeping: keptViews)
        }
    }
}

private final class WindowChromeAnchor: NSView {
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        applyChrome()
        DispatchQueue.main.async { [weak self] in
            self?.applyChrome()
        }
    }

    override func layout() {
        super.layout()
        applyChrome()
    }

    @MainActor
    func applyChrome() {
        WindowChrome.configure(window)
    }
}

extension AppearanceMode {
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

    var nsAppearance: NSAppearance? {
        switch self {
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        case .system: return SystemInterfaceStyle.nsAppearance
        }
    }
}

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

@MainActor
@Observable
final class SystemAppearance {
    static let shared = SystemAppearance()
    private(set) var generation = 0

    func noteSystemChange() {
        generation &+= 1
    }
}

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
        // Re-assert seamless transparent titlebar only on the main content window,
        // never on attached modal sheets.
        if window.sheetParent == nil && !window.className.contains("MenuBarExtra") {
            WindowChrome.configure(window)
        }
    }
}

private final class AppearanceAnchor: NSView {
    var mode: AppearanceMode = .system

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        push()
        DispatchQueue.main.async { [weak self] in self?.push() }
    }

    fileprivate func push() {
        guard let window else { return }
        WindowAppearance.syncChrome(mode, window: window)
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
