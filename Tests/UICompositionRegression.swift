import Foundation

@main
struct UICompositionRegression {
    static func main() throws {
        let theme = try source("Sources/Bandwagon/Views/DesignSystem/Theme.swift")
        let sharedComponents = try source("Sources/Bandwagon/Views/DesignSystem/SharedComponents.swift")
        let statusViews = try source("Sources/Bandwagon/Views/Components/StatusViews.swift")
        let failureBanner = try source("Sources/Bandwagon/Views/Components/BandwagonFailureBanner.swift")
        let modelPresentation = try source("Sources/Bandwagon/Views/DesignSystem/ModelPresentation.swift")
        let settings = try source("Sources/Bandwagon/Views/Pages/SettingsView.swift")
        let settingsMasking = try source("Sources/Bandwagon/Views/Pages/Settings/SettingsMasking.swift")
        let flatSheetField = try source("Sources/Bandwagon/Views/Pages/Settings/FlatSheetField.swift")
        let bwhWebAuth = try source("Sources/Bandwagon/Views/Pages/Settings/BandwagonWebAuthCoordinator.swift")
        let bwhSheet = try source("Sources/Bandwagon/Views/Pages/Settings/BandwagonConnectionSheet.swift")
        let xuiSheet = try source("Sources/Bandwagon/Views/Pages/Settings/XUIConnectionSheet.swift")
        let allSettingsSources = [
            settings,
            settingsMasking,
            flatSheetField,
            bwhWebAuth,
            bwhSheet,
            xuiSheet,
        ].joined(separator: "\n")

        let overview = try source("Sources/Bandwagon/Views/Pages/OverviewView.swift")
        let clients = try source("Sources/Bandwagon/Views/Pages/ClientsView.swift")
        let contentView = try source("Sources/Bandwagon/Views/Shell/ContentView.swift")
        let canvasCapsule = try source("Sources/Bandwagon/Views/Shell/CanvasStatusCapsule.swift")
        let chrome = try source("Sources/Bandwagon/Views/Shell/WindowChrome.swift")
        let settingsStore = try source("Sources/Bandwagon/Services/SettingsStore.swift")
        let app = try source("Sources/Bandwagon/BandwagonApp.swift")
        let appRoot = try source("Sources/Bandwagon/Views/Shell/AppRootView.swift")
        let onboarding = try source("Sources/Bandwagon/Views/Pages/ConnectionOnboardingView.swift")
        let launchOnboarding = try source("Sources/Bandwagon/Services/LaunchOnboarding.swift")
        let updateCenter = try source("Sources/Bandwagon/Services/AppUpdateInstaller.swift")
        let packageApp = try source("scripts/package-app.sh")
        let fetchFonts = try source("scripts/fetch-fonts.sh")
        let connectionFields = try source("Sources/Bandwagon/Views/Components/ConnectionFields.swift")

        // 1. Seamless full-height sidebar, intact traffic lights, 0.06 sidebar divider, and collapsed-only top magnifyingglass
        let sidebarSectionStart = contentView.range(of: "private var sidebar: some View")?.lowerBound ?? contentView.endIndex
        let sidebarSectionEnd = contentView.range(of: "private var serviceNotices")?.lowerBound ?? contentView.endIndex
        let expandedSidebarBody = contentView[sidebarSectionStart..<sidebarSectionEnd]
        require(
            app.contains(".windowStyle(.hiddenTitleBar)") &&
            !app.contains(".windowStyle(.titleBar)") &&
            appRoot.contains(".toolbarBackgroundVisibility(.hidden, for: .windowToolbar)") &&
            appRoot.contains(".ignoresSafeArea(.container, edges: .top)") &&
            !appRoot.contains(".toolbarColorScheme(") &&
            chrome.contains("WindowChromeAnchor") &&
            chrome.contains("window.titlebarAppearsTransparent = true") &&
            chrome.contains("window.titleVisibility = .hidden") &&
            chrome.contains("window.styleMask.insert(.fullSizeContentView)") &&
            chrome.contains("window.titlebarSeparatorStyle = .none") &&
            chrome.contains("unhideRecursively(button)") &&
            chrome.contains("sibling !== titlebarView") &&
            !chrome.contains("clearTitlebarBackdrops") &&
            overview.contains(".scrollEdgeEffectHidden(for: .top)") &&
            settings.contains(".scrollEdgeEffectHidden(for: .top)") &&
            !contentView.contains("NavigationSplitView") &&
            !contentView.contains(".toolbar {") &&
            contentView.contains("isSidebarExpanded") &&
            contentView.contains("Theme.sidebarDivider") &&
            contentView.contains("if !isSidebarExpanded") &&
            contentView.contains("systemName: \"magnifyingglass\"") &&
            !expandedSidebarBody.contains("systemName: \"magnifyingglass\"") &&
            expandedSidebarBody.contains("systemName: \"sidebar.left\"") &&
            contentView.contains("Theme.sidebarNeutralSelection") &&
            !contentView.contains("Theme.sidebarHighlight") &&
            contentView.contains("foregroundStyle(isSelected ? Color.primary : Theme.secondaryText)"),
            "Main window must use .hiddenTitleBar with a 0.06 sidebar divider, hide the duplicate top magnifyingglass when expanded, and show it only when collapsed"
        )

        // 2. No bottom status bar; floating top-right status & refresh capsule
        require(
            !FileManager.default.fileExists(atPath: "Sources/Bandwagon/Views/Shell/ShellStatusBar.swift") &&
            !contentView.contains("ShellStatusBar") &&
            contentView.contains("CanvasStatusCapsule") &&
            canvasCapsule.contains("\"正常\\(suffix)\"") &&
            canvasCapsule.contains("arrow.clockwise") &&
            contentView.contains("FloatingToastCapsule(message: toast)"),
            "Full-width bottom status bar must stay removed in favour of the top-right floating status capsule"
        )

        // 3. Symmetrical 600pt centered Settings page, 48pt top padding, 11pt version footnote, 12pt subtitles, 7pt micro-fill buttons, hidden duplicate dropdown arrow, and .small Toggles
        require(
            !settings.contains("bwhOpen") &&
            !settings.contains("xuiOpen") &&
            !settings.contains("advancedOpen") &&
            !settings.contains("IconChip(") &&
            !settings.contains("高级") &&
            !settings.contains(".popover(") &&
            !settings.contains("ConnectionFields.") &&
            !settings.contains("Capsule().strokeBorder") &&
            settings.contains(".sheet(item: $activeModal)") &&
            settings.contains("title: \"Bandwagon\"") &&
            settings.contains("disconnectedSubtitle: \"未绑定 KiwiVM 账号\"") &&
            settings.contains("title: \"3X-UI\"") &&
            settings.contains("disconnectedSubtitle: \"未连接 3X-UI 节点面板\"") &&
            settings.contains("Text(\"登录\")") &&
            settings.contains("Text(\"管理\")") &&
            settings.contains("chevron.right") &&
            settings.contains("sectionHeading(\"连接\")") &&
            settings.contains("sectionHeading(\"偏好\")") &&
            settings.contains("PageHeader(title: \"设置\")") &&
            settings.contains(".frame(maxWidth: Theme.settingsColumnWidth, alignment: .leading)") &&
            settings.contains(".padding(.top, 48)") &&
            settings.contains(".frame(maxWidth: .infinity, alignment: .center)") &&
            settings.contains("versionFootnote") &&
            settings.contains(".font(Theme.ui(11))") &&
            settings.contains("SubtleMicroFillButton(") &&
            settings.contains(".menuIndicator(.hidden)") &&
            occurrences(of: ".controlSize(.small)", in: settings) >= 3 &&
            theme.contains("static let settingsColumnWidth: CGFloat = 600") &&
            theme.contains("static let controlRadius: CGFloat = 7"),
            "Settings must center a single 600pt column with 48pt top inset, centered 11pt version footnote, 12pt row subtitles, borderless 7pt micro-fill controls, single-arrow dropdown, and .small switches"
        )

        // 4. Centered Modal Sheets + Ephemeral WKWebView Bandwagon account login (/services + CSV API export + KiwiVM fallback)
        require(
            bwhWebAuth.contains("WKWebsiteDataStore.nonPersistent()") &&
            bwhWebAuth.contains("func prewarm()") &&
            bwhWebAuth.contains("func destroySession()") &&
            bwhWebAuth.contains("wipeTransientSecrets()") &&
            bwhWebAuth.contains("case verificationRequired") &&
            bwhWebAuth.contains("struct BandwagonInlineVerificationWebView") &&
            bwhWebAuth.contains("parseCsvCredentials") &&
            bwhWebAuth.contains("'/services'") &&
            bwhWebAuth.contains("'/clientarea.php?action=products'") &&
            !bwhWebAuth.contains("clientarea.php?action=services") &&
            bwhSheet.contains("label: \"邮箱\"") &&
            bwhSheet.contains("label: \"密码\"") &&
            bwhSheet.contains("手动输入 API") &&
            bwhSheet.contains("label: \"VEID\"") &&
            bwhSheet.contains("label: \"API Key\"") &&
            bwhSheet.contains("label: \"API 地址\"") &&
            bwhSheet.contains("Button(\"取消\"") &&
            bwhSheet.contains("重连测试") &&
            bwhSheet.contains("断开") &&
            !bwhSheet.contains("maxWidth: .infinity") &&
            xuiSheet.contains("label: \"面板地址\"") &&
            xuiSheet.contains("label: \"用户名\"") &&
            xuiSheet.contains("label: \"密码\"") &&
            xuiSheet.contains("Button(\"取消\"") &&
            xuiSheet.contains("Button(\"验证并连接\"") &&
            !xuiSheet.contains("maxWidth: .infinity") &&
            !allSettingsSources.contains("$draft.xuiApiToken") &&
            !allSettingsSources.contains("$draft.xuiTwoFactor"),
            "Connection Modal Sheets must use flat fields, right-aligned compact Cancel/Action buttons, and real /services + CSV API export extraction in BandwagonWebAuthCoordinator"
        )

        require(
            sharedComponents.contains("VStack(alignment: .leading, spacing: 0) {\n            content"),
            "Panel must wrap multi-view content in one stack so a section renders as one surface"
        )
        require(
            statusViews.contains("let action: (() -> Void)?") &&
            statusViews.contains("let actionTitle: String?") &&
            statusViews.contains("if let action, let actionTitle"),
            "StatusCard must omit its action button when no action is available"
        )
        require(
            !overview.contains("action: {},") && !clients.contains("action: {},"),
            "Loading states must not create empty action buttons"
        )
        require(
            overview.contains("@Binding var selectedTab: ContentView.Tab") &&
            overview.contains("selectedTab = .settings") &&
            contentView.contains("OverviewView(selectedTab: $tab)"),
            "Overview authentication errors must navigate to Settings"
        )
        require(
            overview.contains("model.xuiNeedsSettings") &&
            clients.contains("model.xuiNeedsSettings"),
            "Overview and Clients must route typed XUI authentication failures to Settings"
        )

        let vps = try source("Sources/Bandwagon/Views/Pages/VPSView.swift")
        require(
            vps.contains("@Binding var selectedTab: ContentView.Tab") &&
            contentView.contains("VPSView(selectedTab: $tab)") &&
            overview.contains("model.bwhNeedsSettings") &&
            vps.contains("model.bwhNeedsSettings") &&
            overview.contains("!model.settings.bwhReady") &&
            vps.contains("!model.settings.bwhReady"),
            "Bandwagon authentication and unconfigured states must navigate to Settings instead of showing empty quota data"
        )
        require(
            sharedComponents.contains("struct UsageHero: View") &&
            sharedComponents.contains("var today: String? = nil") &&
            sharedComponents.contains("var dailyAverage: String? = nil") &&
            overview.contains("QuotaConclusion(") &&
            overview.contains("accessibilityLabel(\"套餐结论") &&
            !overview.contains("UsageHero(") &&
            vps.contains("UsageHero(") &&
            vps.contains("today: heroToday") &&
            vps.contains("dailyAverage: heroDailyAverage"),
            "Overview states the conclusion (what is left) and does not repeat the ring; the server page keeps the full hero, including 今日 and 日均"
        )
        let loadedStart = vps.range(of: "private var loadedSections")?.lowerBound ?? vps.endIndex
        let loaded = vps[loadedStart...]
        let loadedEnd = loaded.range(of: "private var heroCard")?.lowerBound ?? loaded.endIndex
        let loadedBody = loaded[..<loadedEnd]
        require(
            (loadedBody.range(of: "heroCard")?.lowerBound ?? loadedBody.endIndex) <
            (loadedBody.range(of: "historyCard")?.lowerBound ?? loadedBody.startIndex) &&
            (loadedBody.range(of: "historyCard")?.upperBound ?? loadedBody.startIndex) <
            (loadedBody.range(of: "systemCard")?.lowerBound ?? loadedBody.startIndex),
            "VPS must show the usage hero, then the traffic trend, then system specs"
        )
        require(
            vps.contains("stride(from: 0, to: specItems.count, by: 3)"),
            "System specs must use three columns so the card reads dense instead of half-empty"
        )
        let skeleton = try source("Sources/Bandwagon/Views/DesignSystem/LoadingSkeleton.swift")
        let skeletonStart = skeleton.range(of: "struct VPSLoadingSkeleton")?.lowerBound ?? skeleton.endIndex
        let vpsSkeleton = skeleton[skeletonStart...]
        let skeletonEnd = vpsSkeleton.range(of: "private var systemSkeleton")?.lowerBound ?? vpsSkeleton.endIndex
        let skeletonBody = vpsSkeleton[..<skeletonEnd]
        require(
            (skeletonBody.range(of: "UsageHeroSkeleton()")?.lowerBound ?? skeletonBody.endIndex) <
            (skeletonBody.range(of: "SkeletonBlock(height: 200")?.lowerBound ?? skeletonBody.startIndex) &&
            (skeletonBody.range(of: "SkeletonBlock(height: 200")?.upperBound ?? skeletonBody.startIndex) <
            (skeletonBody.range(of: "systemSkeleton")?.lowerBound ?? skeletonBody.startIndex),
            "VPS loading skeleton must follow the page: usage hero, traffic trend, then system specs"
        )
        require(
            contentView.contains("case .vps: \"服务器\"") &&
            app.contains("pageButton(.vps, shortcut: \"2\")") &&
            !contentView.contains("\"VPS\"") &&
            vps.contains("PageHeader(title: \"服务器\"") &&
            vps.contains(".navigationTitle(\"服务器\")") &&
            !vps.contains("subtitle:") &&
            overview.contains("PageHeader(title: \"总览\"") &&
            !overview.contains("subtitle:") &&
            overview.contains("PanelLink(title: \"服务器详情\")") &&
            !overview.contains("VPS") &&
            skeleton.contains("正在加载服务器信息") &&
            !skeleton.contains("VPS 信息"),
            "Server navigation and page titles say 服务器, and 总览 and 服务器 have no host subtitle"
        )
        let primaryNav = contentView.range(of: "ForEach(Tab.primary)")
        let sidebarSpacer = contentView.range(of: "Spacer()\n\n            ForEach(serviceNotices")
        let pinnedSettings = contentView.range(of: "sidebarItem(.settings)")
        require(
            contentView.contains("static var primary: [Tab]") &&
            contentView.contains("allCases.filter { $0 != .settings }") &&
            primaryNav != nil && sidebarSpacer != nil && pinnedSettings != nil &&
            primaryNav!.upperBound < sidebarSpacer!.lowerBound &&
            sidebarSpacer!.upperBound < pinnedSettings!.lowerBound &&
            contentView.contains(".frame(height: 34)"),
            "Settings must stay pinned at the bottom of the full-height sidebar"
        )

        let trafficChart = try source("Sources/Bandwagon/Views/Components/TrafficHistoryChart.swift")
        require(
            trafficChart.contains("ForEach(visibleBuckets)") &&
            !trafficChart.contains("ForEach(Array(visibleBuckets.enumerated()), id: \\.offset)"),
            "Traffic chart marks must use stable bucket identity instead of array offsets"
        )
        require(
            trafficChart.contains("AreaMark(") &&
            trafficChart.contains("xAxisLabels(proxy: proxy, geometry: geometry)") &&
            trafficChart.contains("frame.origin.x + x") &&
            trafficChart.contains(".padding(.trailing, 10)"),
            "Traffic chart must retain shaded data and precisely positioned x-axis labels"
        )
        require(
            trafficChart.contains(".foregroundStyle(Theme.downloadArea)") &&
            trafficChart.contains(".foregroundStyle(Theme.uploadArea)") &&
            !trafficChart.contains("Theme.altitudeArea") &&
            theme.contains("static let downloadArea") &&
            theme.contains("static let uploadArea"),
            "Each chart direction fills with its own series colour"
        )

        let components = try source("Sources/Bandwagon/Views/Components/Components.swift")
        let forecastViews = try source("Sources/Bandwagon/Views/Components/ForecastViews.swift")
        let usageColor = try source("Sources/Bandwagon/Views/DesignSystem/UsageColor.swift")
        require(
            components.contains("struct UsageBar: View") &&
            components.contains("struct StatusPill: View") &&
            components.contains("struct InfoCell: View") &&
            components.contains("struct HeroChip: View") &&
            components.contains("struct SummaryTile: View"),
            "Shared monitoring components must exist for tiles, utilization bars, pills, and chips"
        )
        require(
            usageColor.contains("fraction >= UsageThreshold.critical") &&
            usageColor.contains("fraction >= UsageThreshold.warn") &&
            !usageColor.contains("fraction >= 0.9") &&
            !usageColor.contains("fraction >= 0.7"),
            "Utilisation colour must read the shared thresholds instead of its own literals"
        )
        require(
            clients.contains(".accessibilityLabel(copied ? \"已复制 \\(client.name) 的邮箱\"") &&
            overview.contains(".accessibilityLabel(copied ? \"已复制 \\(client.name) 的邮箱\"") &&
            clients.contains(".focused($copyFocused)") &&
            overview.contains(".focused($copyFocused)"),
            "Copy buttons must name their client and remain visible while keyboard-focused"
        )

        let miniTraffic = try source("Sources/Bandwagon/Views/Components/MiniTrafficCard.swift")
        let chartData = try source("Sources/Bandwagon/Models/TrafficChartData.swift")
        require(
            miniTraffic.contains("sampleCache.buckets(for: points, range: .week)") &&
            trafficChart.contains("sampleCache.buckets(for: points, range: range)") &&
            chartData.contains("TrafficChartData.trimmed(") &&
            miniTraffic.contains("@State private var sampleCache = TrafficSampleCache()") &&
            trafficChart.contains("@State private var sampleCache = TrafficSampleCache()"),
            "Mini card and trend chart must share one memoised range derivation"
        )
        require(
            modelPresentation.contains("var healthTone: PillTone") &&
            overview.contains("StatusPill(title: bwh.healthLabel, tone: bwh.healthTone)") &&
            vps.contains("bwh.healthTone"),
            "Server health must come from the panel status on both pages"
        )
        require(
            app.contains("model.startAutoRefresh()") &&
            app.contains("model.refreshIfStale()") &&
            app.contains("model.stopAutoRefresh()") &&
            app.contains("keyboardShortcut(\"r\", modifiers: .command)") &&
            appRoot.contains(".task { await model.start() }"),
            "The app must poll on a timer, top up on activation, expose a refresh shortcut, and start from the shell"
        )
        require(
            settings.contains("refreshRow") &&
            settings.contains("$draft.refreshSeconds") &&
            settings.contains("onChange(of: draft.refreshSeconds)") &&
            settings.contains("private var isDirty: Bool { draft != model.settings }") &&
            settings.contains("performSave"),
            "Preference changes persist through performSave without a global save bar"
        )
        require(
            app.contains("AppRootView()") &&
            appRoot.contains("ConnectionOnboardingView") &&
            appRoot.contains("LaunchOnboarding.shouldShowWizard") &&
            onboarding.contains("跳过") &&
            launchOnboarding.contains("BandwagonHasLaunchedBefore") &&
            clients.contains("title: \"未配置\""),
            "First launch must use a one-time full-screen wizard; Clients must nudge unconfigured panel to Settings"
        )

        let appearanceModel = try source("Sources/Bandwagon/Services/AppModel.swift")
        let sun = settings.range(of: "icon: \"sun.max\"")?.lowerBound ?? settings.endIndex
        let moon = settings.range(of: "icon: \"moon\"")?.lowerBound ?? settings.endIndex
        let monitor = settings.range(of: "icon: \"display\"")?.lowerBound ?? settings.startIndex
        require(
            sun < moon && moon < monitor &&
            settings.contains("NeutralAppearancePicker(") &&
            !settings.contains(".pickerStyle(.segmented)") &&
            settings.contains("model.setAppearance") &&
            settingsStore.contains("var appearance = AppearanceMode.system") &&
            appearanceModel.contains("func setAppearance(_ mode: AppearanceMode)") &&
            appRoot.contains("SystemAppearance.shared.generation") &&
            appRoot.contains(".preferredColorScheme(windowColorScheme)") &&
            appRoot.contains("WindowAppearance(mode: model.settings.appearance)") &&
            chrome.contains("func colorScheme(systemGeneration: Int)") &&
            chrome.contains("NSApp.appearance = appearance") &&
            chrome.contains("AppleInterfaceThemeChangedNotification"),
            "Appearance switches immediately across Light, Dark, and live OS System modes with a soft neutral slider"
        )

        require(
            forecastViews.contains("struct ForecastStrip: View") &&
            !forecastViews.contains("ForecastTimeline") &&
            !forecastViews.contains("RoundedRectangle(") &&
            overview.contains("ForecastStrip(forecast: forecast)") &&
            vps.contains("ForecastStrip(forecast: forecast)") &&
            statusViews.contains("struct StatusBanner: View") &&
            failureBanner.contains("failure.staleTitle") &&
            overview.contains("BandwagonFailureBanner(") &&
            vps.contains("BandwagonFailureBanner(") &&
            miniTraffic.contains("Theme.chartDownload") &&
            miniTraffic.contains("Theme.chartUpload") &&
            miniTraffic.contains("Circle()\n                .fill(color)") &&
            !miniTraffic.contains("dashed: true") &&
            overview.contains("case .warn:\n            StatusPill(") &&
            !overview.contains("72 * share"),
            "Single-line de-nested ForecastStrip, slate-blue solid-dot 7-day chart, and 60-30-10 TopClientRow must hold"
        )
        require(
            contentView.contains("accessibilityReduceMotion") &&
            settings.contains("accessibilityReduceMotion") &&
            bwhSheet.contains("accessibilityReduceMotion") &&
            xuiSheet.contains("accessibilityReduceMotion") &&
            canvasCapsule.contains("accessibilityReduceMotion") &&
            trafficChart.contains("accessibilityReduceMotion"),
            "Reduce Motion must be honoured wherever the app animates"
        )

        let detail = try source("Sources/Bandwagon/Views/Pages/ClientDetailSheet.swift")
        require(
            clients.contains(".focusable()\n        .focusEffectDisabled()") &&
            !clients.contains(".padding(-3)") &&
            !connectionFields.contains(".padding(-3)") &&
            !detail.contains(".padding(-3)") &&
            clients.contains("Capsule()\n                    .fill(Theme.accent)") &&
            overview.contains("Capsule()\n                    .fill(Theme.accent)"),
            "Focusable scroll containers and controls suppress system blue focus boxes"
        )
        require(
            appRoot.contains("AppUpdateCenter.shared.startAutomaticUpdates(enabled: model.settings.autoUpdate)") &&
            settings.contains("Toggle(\"自动检查并安装更新\", isOn: $draft.autoUpdate)") &&
            settings.contains("onChange(of: draft.autoUpdate)") &&
            settings.contains("if let version = foundUpdateVersion") &&
            settings.contains("return updateCenter.fallbackUpdate?.version") &&
            updateCenter.contains("func startAutomaticUpdates(enabled: Bool)"),
            "Automatic and manual in-app updates remain wired inside Preferences without an isolated Advanced block"
        )
        require(
            !clients.contains("Theme.number(1") &&
            !overview.contains("Theme.number(1") &&
            !miniTraffic.contains("Theme.number(1") &&
            !trafficChart.contains("Theme.number(1") &&
            !detail.contains("Theme.number(1") &&
            !components.contains("Theme.number(1") &&
            !allSettingsSources.contains("Theme.number(1") &&
            !canvasCapsule.contains("Theme.number(1") &&
            sharedComponents.contains("labelSize >= 20 ? Theme.number(labelSize) : Theme.figure(labelSize)"),
            "Theme.number is Clash Display for hero figures (20pt and up) only"
        )
        let systemFontText = try systemFontTextUsages()
        require(
            systemFontText.isEmpty,
            "UI text must use Theme tokens, not .font(.system(: \(systemFontText.joined(separator: ", "))"
        )
        require(
            !overview.contains("glassEffect") &&
            !overview.contains("Theme.altitudeHero") &&
            !sharedComponents.contains("panelShadowAmbient") &&
            !contentView.contains("glassEffect") &&
            !clients.contains("glassEffect") &&
            !vps.contains("glassEffect") &&
            !trafficChart.contains("glassEffect") &&
            !allSettingsSources.contains("glassEffect") &&
            !detail.contains("glassEffect"),
            "All cards share one unified flat surface with 1px neutral border and zero icy-blue hero gradient or heavy outer shadows"
        )
        require(
            packageApp.contains("fetch-fonts.sh") &&
            packageApp.contains("Contents/Resources/Fonts") &&
            fetchFonts.contains("api.fontshare.com/v2/fonts/download/satoshi") &&
            fetchFonts.contains("api.fontshare.com/v2/fonts/download/clash-display"),
            "Packaging must bundle Fontshare variable fonts"
        )

        let romanField = try source("Sources/Bandwagon/Views/Components/RomanCredentialField.swift")
        require(
            !connectionFields.contains(".roundedBorder") &&
            connectionFields.contains("Theme.fieldRadius") &&
            connectionFields.contains("Theme.controlSurface") &&
            connectionFields.contains("Theme.focusRing") &&
            romanField.contains("field.isBezeled = false") &&
            romanField.contains("field.placeholderString = \"\"") &&
            romanField.contains("RomanInputPolicy.apply(to: field)"),
            "Credential fields keep Roman input policy and M-tier chrome"
        )
        require(
            onboarding.contains("Button(\"返回\")") &&
            onboarding.contains("step = .bandwagon") &&
            onboarding.contains("StatusBanner(") &&
            occurrences(of: "StatusBanner(", in: settings) == 4 &&
            settings.contains("deadline: .now() + 4.0") &&
            settings.contains("savedToken == token"),
            "Onboarding back navigation and Settings StatusBanner dwell rules hold"
        )

        print("PASS centered 600pt Settings column, three-tier Dark/Light hierarchy, collapsed-only top search, 7pt micro-fill controls, and /services CSV extraction")
    }

    private static func source(_ path: String) throws -> String {
        try String(contentsOfFile: path, encoding: .utf8)
    }

    private static func systemFontTextUsages() throws -> [String] {
        let views = URL(fileURLWithPath: "Sources/Bandwagon/Views")
        guard let enumerator = FileManager.default.enumerator(at: views, includingPropertiesForKeys: nil) else {
            return ["could not enumerate Sources/Bandwagon/Views"]
        }
        var hits: [String] = []
        for case let url as URL in enumerator where url.pathExtension == "swift" {
            let marker = "Sources/Bandwagon/Views/"
            let relative = url.path.components(separatedBy: marker).last ?? url.lastPathComponent
            if relative == "Shell/MenuBarPanel.swift" { continue }
            let lines = try String(contentsOf: url, encoding: .utf8).components(separatedBy: "\n")
            for (index, line) in lines.enumerated() where line.contains(".font(.system(") {
                let previous = lines[..<index].last { !$0.trimmingCharacters(in: .whitespaces).isEmpty } ?? ""
                if previous.contains("Image(systemName:") { continue }
                if line.contains("design: .monospaced") { continue }
                hits.append("\(relative):\(index + 1)")
            }
        }
        return hits
    }

    private static func occurrences(of needle: String, in haystack: String) -> Int {
        haystack.components(separatedBy: needle).count - 1
    }

    private static func require(_ condition: @autoclosure () -> Bool, _ message: String) {
        guard condition() else {
            print("FAIL \(message)")
            exit(1)
        }
    }
}
