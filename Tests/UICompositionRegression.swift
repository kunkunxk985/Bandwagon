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
        let overview = try source("Sources/Bandwagon/Views/Pages/OverviewView.swift")
        let clients = try source("Sources/Bandwagon/Views/Pages/ClientsView.swift")
        let settingsStore = try source("Sources/Bandwagon/Services/SettingsStore.swift")
        let app = try source("Sources/Bandwagon/BandwagonApp.swift")
        let appRoot = try source("Sources/Bandwagon/Views/Shell/AppRootView.swift")
        let onboarding = try source("Sources/Bandwagon/Views/Pages/ConnectionOnboardingView.swift")
        let launchOnboarding = try source("Sources/Bandwagon/Services/LaunchOnboarding.swift")
        let updateCenter = try source("Sources/Bandwagon/Services/AppUpdateInstaller.swift")
        let shellStatusBar = try source("Sources/Bandwagon/Views/Shell/ShellStatusBar.swift")
        let appFonts = try source("Sources/Bandwagon/Views/DesignSystem/AppFonts.swift")
        let packageApp = try source("scripts/package-app.sh")
        let fetchFonts = try source("scripts/fetch-fonts.sh")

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
            !settings.contains("bwhConnectionOpen") &&
            !settings.contains("bwhCredentialsOpen") &&
            !settings.contains("xuiConnectionOpen") &&
            !settings.contains("xuiCredentialsOpen") &&
            !settings.contains("xuiAdvancedOpen"),
            "Settings must not use nested accordion state"
        )
        let connectionFields = try source("Sources/Bandwagon/Views/Components/ConnectionFields.swift")
        require(
            occurrences(of: "settingsSection(\"", in: settings) == 3 &&
            settings.contains("settingsSection(\"Bandwagon\"") &&
            settings.contains("settingsSection(\"3X-UI\"") &&
            settings.contains("settingsSection(\"高级\"") &&
            settings.contains("blockHeading(\"连接\")") &&
            settings.contains("blockHeading(\"偏好\")") &&
            connectionFields.contains("labeledField(\"面板地址\"") &&
            connectionFields.contains("labeledCredential(\"用户名\"") &&
            connectionFields.contains("labeledSecret(\"密码\"") &&
            settings.contains("ConnectionFields.bandwagon") &&
            settings.contains("ConnectionFields.xui") &&
            !settings.contains("$draft.xuiApiToken") &&
            !settings.contains("$draft.xuiTwoFactor") &&
            !connectionFields.contains("不在此填写 API Token"),
            "Settings must group connection, preferences, and advanced sections with shared connection fields"
        )
        require(
            settings.contains("PageHeader(title: \"设置\")") &&
            !settings.contains("日常维护连接与偏好") &&
            !settings.contains("当前版本") &&
            !settings.contains("尚未检查") &&
            !settings.contains("refreshHint") &&
            !settings.contains("在系统菜单栏显示套餐用量与预测") &&
            !settings.contains("在搬瓦工流量周期重置时") &&
            !connectionFields.contains("使用面板 Web 登录") &&
            settings.contains("showApiKeyHint: false") &&
            settings.contains("showCredentialHint: false") &&
            settings.contains("title: \"自动刷新\"") &&
            settings.contains("title: \"外观\"") &&
            settings.contains("title: \"菜单栏\"") &&
            settings.contains("title: \"流量重置与服务器同步\"") &&
            settings.contains("Text(\"软件更新\")") &&
            settings.contains("检查更新") &&
            settings.contains("StatusPill(") &&
            connectionFields.contains("labeledField(\"面板地址\"") &&
            connectionFields.contains("labeledField(\"VEID\""),
            "Settings cards keep titles, field labels, pills, and actions, without gray helper captions"
        )
        require(
            settings.contains(".frame(maxWidth: Theme.settingsColumnWidth, alignment: .leading)") &&
            settings.contains(".frame(maxWidth: .infinity, alignment: .leading)") &&
            theme.contains("static let settingsColumnWidth: CGFloat = 760") &&
            !settings.contains(".frame(maxWidth: .infinity, alignment: .center)"),
            "Settings must sit on the page grid, leading-aligned in its 760pt column, not centred in a void"
        )
        require(
            !overview.contains("action: {},") && !clients.contains("action: {},"),
            "Loading states must not create empty action buttons"
        )

        let contentView = try source("Sources/Bandwagon/Views/Shell/ContentView.swift")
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
            overview.contains("UsageHero(") &&
            overview.contains("today: heroToday") &&
            overview.contains("dailyAverage: heroDailyAverage") &&
            vps.contains("UsageHero(") &&
            vps.contains("today: heroToday") &&
            vps.contains("dailyAverage: heroDailyAverage"),
            "Overview and VPS must share a full-width quota composition without dead space: the middle carries 今日 and 日均 stats between the used block and the remaining/reset metrics"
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
            !contentView.contains("Bandwagon v3.0"),
            "Sidebar must not spend space on decorative version microcopy"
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
        let sidebarSpacer = contentView.range(of: "Spacer()")
        let pinnedSettings = contentView.range(of: "sidebarItem(.settings)")
        require(
            contentView.contains("static var primary: [Tab]") &&
            contentView.contains("allCases.filter { $0 != .settings }") &&
            primaryNav != nil && sidebarSpacer != nil && pinnedSettings != nil &&
            primaryNav!.upperBound < sidebarSpacer!.lowerBound &&
            sidebarSpacer!.upperBound < pinnedSettings!.lowerBound &&
            contentView.contains("Theme.ui(13, weight: tab == item ? .semibold : .medium)") &&
            contentView.contains(".frame(height: 34)") &&
            contentView.contains("VStack(spacing: 2)") &&
            contentView.contains(".padding(.bottom, 20)") &&
            contentView.contains("Theme.sidebarSelection"),
            "Settings must stay pinned under a spacer; sidebar rows are the tightened 34pt Batch I size with a findable selected fill"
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
            "Each chart direction fills with its own series colour; the shared altitude fill is gone"
        )
        require(
            !trafficChart.contains("Theme.hairline") &&
            trafficChart.contains("Color.primary.opacity(0.14)"),
            "Chart gridlines read as guides, not ghosts: Y lines use the border token, X ticks use primary 14%"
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
            components.contains("var height: CGFloat = 6"),
            "Utilization bars share one 6pt weight; the 4pt default vanished beside figures"
        )
        require(
            !clients.contains("UsageBar(") &&
            clients.contains("StatusPill(") &&
            clients.contains("SummaryTile("),
            "Clients table shows usage figures only; overview keeps utilization bars"
        )
        require(
            usageColor.contains("fraction >= UsageThreshold.critical") &&
            usageColor.contains("fraction >= UsageThreshold.warn") &&
            !usageColor.contains("fraction >= 0.9") &&
            !usageColor.contains("fraction >= 0.7"),
            "Utilisation colour must read the shared thresholds instead of its own literals"
        )
        require(
            clients.contains("ClientRow(client: client)") &&
            !clients.contains("busiestUsage") &&
            !clients.contains("usageFraction") &&
            !overview.contains("UsageBar(") &&
            overview.contains("Text(ByteFormat.string(client.used))"),
            "Client rows and overview top clients list usage figures only; the relative bar is gone — with unlimited quotas it measured nothing"
        )
        require(
            !clients.contains(".ultraThinMaterial") &&
            !clients.contains(".background(.regularMaterial"),
            "Repeated client rows must not use per-row real-time blur"
        )
        require(
            clients.contains("Text(client.name)") &&
            clients.contains("Text(email)") &&
            !clients.contains("prefix(1)") &&
            !clients.contains("ClientColumnShare.usageBarMin") &&
            !clients.contains("nameMax"),
            "Client rows lead with name and email; usage stays in fixed figure slots"
        )
        require(
            clients.contains(".accessibilityLabel(copied ? \"已复制 \\(client.name) 的邮箱\"") &&
            overview.contains(".accessibilityLabel(copied ? \"已复制 \\(client.name) 的邮箱\""),
            "Copy buttons must name their client instead of repeating one identical VoiceOver label"
        )
        require(
            clients.contains(".focused($copyFocused)") &&
            clients.contains(".opacity(hovered || copied || copyFocused ? 1 : 0)") &&
            overview.contains(".focused($copyFocused)") &&
            overview.contains(".opacity(hovered || copied || copyFocused ? 1 : 0)"),
            "Copy buttons must stay visible while keyboard-focused, not only on hover or after copying"
        )
        let miniTraffic = try source("Sources/Bandwagon/Views/Components/MiniTrafficCard.swift")
        let chartData = try source("Sources/Bandwagon/Models/TrafficChartData.swift")
        require(
            miniTraffic.contains("legend(\"下载\"") &&
            miniTraffic.contains("legend(\"上传\"") &&
            miniTraffic.contains("VStack(alignment: .leading, spacing: 9)") &&
            miniTraffic.contains("dashed: true") &&
            miniTraffic.contains("RoundedRectangle(cornerRadius: 2.5"),
            "Mini traffic legends must stay on a separate row at the minimum window size, and use bar swatches in the chart's own language (Batch J); the upload swatch stays hollow so its dashed identity survives"
        )
        require(
            miniTraffic.contains("yScale") &&
            miniTraffic.contains("TrafficChartData.axisLabel(Double(maxValue))") &&
            miniTraffic.contains("TrafficChartData.axisLabel(Double(maxValue) / 2)"),
            "The mini chart carries a readable Y scale (max, half, zero) so bar heights mean something"
        )
        require(
            miniTraffic.contains("highlighted ? 1.5 : 0"),
            "The partial today bars keep full series colour with a ring (Batch J); dimming read as a rendering fault"
        )
        require(
            miniTraffic.contains("sampleCache.buckets(for: points, range: .week)") &&
            trafficChart.contains("sampleCache.buckets(for: points, range: range)") &&
            chartData.contains("TrafficChartData.trimmed(") &&
            !miniTraffic.contains(".suffix(7)") &&
            !trafficChart.contains(".suffix(7)") &&
            trafficChart.contains("TrafficChartData.summary(for: visibleBuckets)"),
            "Mini card and trend chart must share one range definition instead of trimming independently"
        )
        require(
            miniTraffic.contains("@State private var sampleCache = TrafficSampleCache()") &&
            trafficChart.contains("@State private var sampleCache = TrafficSampleCache()"),
            "Both traffic views must memoise their sample derivation; re-reading it per access is the stutter"
        )
        require(
            modelPresentation.contains("var healthTint: Color") &&
            overview.contains("StatusPill(title: bwh.healthLabel, tone: bwh.healthTone)") &&
            vps.contains("bwh.healthTone") &&
            !overview.contains("dotColor: ClientState.online.swiftColor"),
            "Server health must come from the panel status on both pages, never a hardcoded green"
        )
        require(
            modelPresentation.contains("var healthTone: PillTone") &&
            modelPresentation.contains("if status.contains(\"run\") { return .success }") &&
            modelPresentation.contains("if status.contains(\"stop\") || status.contains(\"suspend\") { return .danger }"),
            "healthTone must be derived from the panel status string, never hardcoded"
        )
        require(
            overview.contains("InfoCell(") && vps.contains("InfoCell("),
            "Overview and VPS must render spec info cells"
        )
        require(
            (overview.contains("ByteFormat.resetDate(") && vps.contains("ByteFormat.resetDate(")),
            "Quota heroes must show the concrete reset date, not only a relative countdown"
        )

        // A monitoring panel that never re-reads the panel is the whole bug: the
        // window must poll on a timer, top up when it comes back, and stop when hidden.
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
            !settings.contains("settingsSection(\"刷新\"") &&
            !settings.contains("saveBar") &&
            !settings.contains("保存并连接") &&
            settings.contains("确认并连接") &&
            !settings.contains("保存并刷新") &&
            !settings.contains("openConfigFolderRow") &&
            settings.contains("trafficResetSyncRow") &&
            settings.contains("onChange(of: draft.refreshSeconds)") &&
            settings.contains("onChange(of: draft.syncClientResetWithServer)"),
            "Refresh and advanced prefs must persist without the global save bar; connections use inline 确认并连接"
        )
        require(
            app.contains("AppRootView()") &&
            appRoot.contains("ConnectionOnboardingView") &&
            appRoot.contains("LaunchOnboarding.shouldShowWizard") &&
            onboarding.contains("跳过") &&
            launchOnboarding.contains("BandwagonHasLaunchedBefore") &&
            clients.contains("title: \"未配置\""),
            "First launch must use a one-time full-screen wizard; Clients must nudge unconfigured 3X-UI to Settings"
        )
        require(
            settings.contains("private var isDirty: Bool { draft != model.settings }") &&
            settings.contains("有未保存的更改") &&
            settings.contains("performSave"),
            "Settings must surface unsaved draft changes and route every save action through one handler"
        )
        require(
            settings.contains("inlineSave: performSave") &&
            settings.contains("saveButtonTitle: \"确认并连接\"") &&
            !settings.contains("inlineSave: nil") &&
            connectionFields.contains("saveButtonTitle: String = \"保存并连接\""),
            "Settings connection cards must expose inline confirm wired to performSave with Settings-specific copy"
        )
        require(
            settingsStore.contains("if let stored = object[\"REFRESH_SECONDS\"]") &&
            settingsStore.contains("object[\"REFRESH_SECONDS\"] = settings.refreshSeconds"),
            "Polling off must survive a round trip, so the read must key off key presence"
        )
        let chrome = try source("Sources/Bandwagon/Views/Shell/WindowChrome.swift")
        let appearanceModel = try source("Sources/Bandwagon/Services/AppModel.swift")
        let sun = settings.range(of: "systemName: \"sun.max\"")?.lowerBound ?? settings.endIndex
        let moon = settings.range(of: "systemName: \"moon\"")?.lowerBound ?? settings.endIndex
        let monitor = settings.range(of: "systemName: \"display\"")?.lowerBound ?? settings.endIndex
        let refreshRow = settings.range(of: "private var refreshRow")?.lowerBound ?? settings.endIndex
        let appearanceRow = settings.range(of: "private var appearanceRow")?.lowerBound ?? settings.endIndex
        let menuRow = settings.range(of: "private var menuBarRow")?.lowerBound ?? settings.startIndex
        require(
            refreshRow < appearanceRow && appearanceRow < menuRow &&
            settings.contains("title: \"外观\"") &&
            settings.contains("Picker(\"模式\"") &&
            settings.contains(".pickerStyle(.segmented)") &&
            settings.contains(".tag(AppearanceMode.light)") &&
            settings.contains(".tag(AppearanceMode.dark)") &&
            settings.contains(".tag(AppearanceMode.system)") &&
            sun < moon && moon < monitor &&
            settings.contains("model.setAppearance") &&
            !settings.contains("选择外观") &&
            !settings.contains("跟随系统时") &&
            settingsStore.contains("var appearance = AppearanceMode.system") &&
            settingsStore.contains("object[\"APPEARANCE\"] = settings.appearance.rawValue") &&
            settingsStore.contains("object[\"APPEARANCE\"] = mode.rawValue") &&
            settingsStore.contains("static let retiredKeys = [\"REFRESH_INTERVAL\", \"THEME\"]") &&
            !settingsStore.contains("object[\"THEME\"]") &&
            appearanceModel.contains("func setAppearance(_ mode: AppearanceMode)") &&
            appRoot.contains("SystemAppearance.shared.generation") &&
            appRoot.contains(".preferredColorScheme(windowColorScheme)") &&
            appRoot.contains("WindowAppearance(mode: model.settings.appearance)") &&
            appRoot.contains(".toolbarColorScheme(windowColorScheme, for: .windowToolbar)") &&
            !appRoot.contains("toolbarBackground(") &&
            contentView.contains("ToolbarItemAppearance(mode: model.settings.appearance)") &&
            !contentView.contains(".toolbarBackground(") &&
            settingsStore.contains("static func interfaceStyleIsDark(_ style: String?)") &&
            chrome.contains("func colorScheme(systemGeneration: Int)") &&
            chrome.contains("case .system: return SystemInterfaceStyle.nsAppearance") &&
            chrome.contains("case .system:") &&
            chrome.contains("return SystemInterfaceStyle.colorScheme") &&
            !chrome.contains("case .system: return nil") &&
            chrome.contains("NSApp.appearance = appearance") &&
            chrome.contains("window.appearance = appearance") &&
            chrome.contains("AppleInterfaceThemeChangedNotification") &&
            chrome.contains("noteSystemChange()") &&
            chrome.contains("func syncChrome") &&
            chrome.contains("AppleInterfaceStyle") &&
            chrome.contains("struct ToolbarItemAppearance") &&
            !chrome.contains("effectiveAppearance") &&
            !chrome.contains("toolbarBackground("),
            "Appearance is an icon segment beside refresh and the menu bar; 系统 installs the live OS appearance and re-reads it when the Mac changes, and toolbar capsules follow it without a painted titlebar"
        )

        require(
            forecastViews.contains("struct ForecastStrip: View") &&
            overview.contains("ForecastStrip(forecast: forecast, onGradient: true)") &&
            vps.contains("ForecastStrip(forecast: forecast)") &&
            !overview.contains("model.overview.budget"),
            "Both quota heroes must state whether the cycle will overrun, from the forecast rather than a dead Budget"
        )
        require(
            forecastViews.contains("forecast.verdict.tint.opacity(0.10)") &&
            forecastViews.contains("Theme.altitudeHeroWash"),
            "The forecast strip on the hero gradient must carry a real wash band, measurably separated from the gradient beneath it — tint wash on the dark gradient, white wash on the light one, where the tint cannot separate at any opacity (Batch F) — the old band-less strip was invisible against the hero fill"
        )

        // A monitoring panel that blanks itself on a transient failure is worse than
        // one that shows stale numbers and says so.
        require(
            statusViews.contains("struct StatusBanner: View") &&
            modelPresentation.contains("var staleTitle: String") &&
            modelPresentation.contains("数据可能已过期") &&
            failureBanner.contains("failure.staleTitle") &&
            overview.contains("BandwagonFailureBanner(") &&
            vps.contains("BandwagonFailureBanner(") &&
            !overview.contains("private func bwhBanner") &&
            !vps.contains("private func bwhBanner"),
            "A failed refresh must degrade to a banner, worded as stale, instead of replacing the dashboard"
        )
        require(
            sharedComponents.contains("var tint: Color = Theme.accent") &&
            !sharedComponents.contains("AngularGradient(") &&
            usageColor.contains("forecast == .over") &&
            usageColor.contains("forecast == .tight") &&
            overview.contains("tint: UsageRing.color(for: progress, forecast: model.forecast?.verdict)") &&
            vps.contains("tint: UsageRing.color(for: progress, forecast: model.forecast?.verdict)"),
            "The hero ring must take its colour from usage and the forecast instead of a fixed gradient"
        )
        require(
            forecastViews.contains("struct ForecastTimeline: View") &&
            forecastViews.contains("ForecastTimeline(forecast: forecast, onGradient: onGradient)") &&
            overview.contains("ForecastStrip(forecast: forecast, onGradient: true)") &&
            vps.contains("ForecastStrip(forecast: forecast)"),
            "The forecast must be drawn as a today-to-reset timeline under its sentence on both quota heroes"
        )
        require(
            clients.contains("ClientTableHeader(sort: $sort, ascending: $ascending)") &&
            clients.contains("private func sortable(") &&
            clients.contains("ascending.toggle()") &&
            !clients.contains("private var sortMenu"),
            "Client columns must sort by clicking their headers, with a second click flipping the direction"
        )
        require(
            clients.contains("AnyShapeStyle(Theme.secondaryText)") &&
            clients.contains("AnyShapeStyle(Theme.tertiaryText)") &&
            !clients.contains("AnyShapeStyle(.secondary)"),
            "Client table body text must use the contrast-safe tokens, not system .secondary"
        )
        // Three pages each carrying their own copy of the same four decisions is how
        // they drift apart; they must share one rule instead.
        require(
            modelPresentation.contains("struct ServiceFailure") &&
            !overview.contains("private func errorTitle") &&
            !clients.contains("private func errorTitle") &&
            !overview.contains("NeedsSettings ?") &&
            !vps.contains("NeedsSettings ?"),
            "Service failures must be presented from one shared rule, not per page"
        )
        // The traffic card used to be capped at 430pt while its chart was a fixed
        // height, so it sat narrower and shorter than the clients card beside it.
        require(
            !overview.contains("maxWidth: 430") &&
            overview.contains("Panel(padding: 0, fillsHeight: true)") &&
            miniTraffic.contains("fillsHeight: true") &&
            miniTraffic.contains("onGeometryChange") &&
            miniTraffic.contains(".frame(minHeight: 116, maxHeight: .infinity"),
            "The overview row must be two equal columns whose cards share one height"
        )
        // The y-axis must cover the single-direction series it plots, while the peak
        // tile sits beside a combined average and has to match it. One figure cannot
        // serve both: it made the peak read as smaller than the average.
        require(
            trafficChart.contains("Double(summary.peak) * 1.18") &&
            trafficChart.contains("TrafficChartData.valueLabel(summary.combinedPeak)"),
            "The peak tile must report the combined figure while the y-axis keeps the per-direction one"
        )
        require(
            overview.contains("usageLabel(total: bwh?.ramBytes") &&
            vps.contains("usageLabel(total: bwh?.ramBytes") &&
            !overview.contains("diskUsageLabel"),
            "Memory and disk cells must share one usage formatter"
        )
        require(
            contentView.contains("accessibilityReduceMotion") &&
            (clients.contains("accessibilityReduceMotion") || !clients.contains(".animation(")) &&
            settings.contains("accessibilityReduceMotion") &&
            trafficChart.contains("accessibilityReduceMotion"),
            "Reduce Motion must be honoured wherever the app animates"
        )
        require(
            settings.contains("frame(maxHeight: isOpen.wrappedValue ? .infinity : 0") &&
            settings.contains(".compositingGroup()") &&
            settings.contains(".clipShape(RoundedRectangle(cornerRadius: Theme.panelRadius"),
            "Settings disclosure sections must keep expand/collapse inside the panel bounds"
        )
        let detail = try source("Sources/Bandwagon/Views/Pages/ClientDetailSheet.swift")
        require(
            miniTraffic.contains("return \"今日\"") &&
            trafficChart.contains("return \"今日\"") &&
            detail.contains("client.expiryWarning"),
            "Partial-day bars and expiry-driven warnings must be named, not left to guesswork"
        )
        require(
            detail.contains("if let detail {") &&
            !detail.contains("Text(detail ?? \" \")"),
            "Detail stats with no detail line collapse it instead of holding an empty row"
        )
        require(
            detail.contains("StatusBanner(") &&
            detail.contains("title: \"操作已完成\"") &&
            !detail.contains("Label(notice"),
            "Detail sheet success feedback must use the same StatusBanner as failure, not a bare label"
        )
        require(
            detail.contains("StatusCard(") &&
            detail.contains("\"person.2.slash\"") &&
            detail.contains("这个客户端已不在面板的列表中。"),
            "The missing-client state must reuse StatusCard with its icon and title, not bare text"
        )
        require(
            detail.contains("Image(systemName: \"arrow.up\")") &&
            detail.contains("Image(systemName: \"arrow.down\")") &&
            !detail.contains("\"↑") &&
            !detail.contains("\"↓"),
            "Usage detail must use SF Symbol arrows, not Unicode arrows in the figure string"
        )
        require(
            occurrences(of: "var subtitle: String? = nil", in: sharedComponents) == 1 &&
            !clients.contains("headerSubtitle") &&
            !clients.contains("subtitle:"),
            "PageHeader must not carry a subtitle parameter no page uses; the dead Clients headerSubtitle goes with it"
        )
        let models = try source("Sources/Bandwagon/Models/APIModels.swift")
        require(
            models.contains("yyyy/MM/dd HH:mm:ss") &&
            models.contains("return \"现在\"") &&
            !models.contains("小时前") &&
            !models.contains("分钟前") &&
            !modelPresentation.contains("小时前") &&
            !clients.contains("小时前") &&
            !clients.contains("Spacer(minLength: 0)") &&
            clients.contains("ClientColumnLayout") &&
            clients.contains("ClientColumnShare.widths(available:"),
            "Last online is an absolute timestamp, and spare width is shared across the client columns"
        )
        require(
            clients.contains("case .online: hit = client.isConnected") &&
            clients.contains("case .warn: hit = client.isWarned") &&
            clients.contains("case .off: hit = client.isDeactivated") &&
            clients.contains("clients.filter(\\.isConnected)") &&
            clients.contains("filter(\\.isWarned)") &&
            !clients.contains("state == .online"),
            "在线 includes every connected client, including those who are also warned"
        )
        require(
            !clients.contains("directionMark(\"↑\"") &&
            !clients.contains("directionMark(\"↓\"") &&
            !clients.contains("上行") &&
            !clients.contains("下行") &&
            !clients.contains("trafficCell") &&
            !clients.contains("VStack(alignment: .trailing") &&
            clients.contains("client.quotaLabel") &&
            clients.contains("struct QuotaCell: View") &&
            clients.contains("\"不限\"") &&
            !clients.contains("expiryLabel") &&
            !clients.contains("到期") &&
            clients.contains("ByteFormat.string(client.used)") &&
            !clients.contains("ByteFormat.compact(bytes)") &&
            clients.contains("ClientColumnShare.usageQuotaPadding") &&
            clients.contains("ClientColumnShare.quotaFigureWidth") &&
            clients.contains("alignment: .leading") &&
            skeleton.contains("ClientColumnShare.usageQuotaPadding") &&
            skeleton.contains("ClientColumnShare.usedFigureWidth") &&
            skeleton.contains("ClientColumnShare.quotaFigureWidth") &&
            models.contains("return \"∞\"") &&
            occurrences(of: "ClientColumnLayout {", in: clients) == 2 &&
            occurrences(of: "ClientColumnLayout {", in: skeleton) == 2,
            "The usage column shows total used traffic; quota stays in its own column — a capped client shows a cap-relative mini bar with its cap figure, an unlimited client reads as quiet 不限 text instead of a column of ∞"
        )
        require(
            clients.contains("enum ClientRowTypography") &&
            clients.contains("static let size: CGFloat = 13") &&
            clients.contains("size: ClientRowTypography.size") &&
            clients.contains("Theme.ui(ClientRowTypography.size, weight: .medium)") &&
            clients.contains("Theme.figure(ClientRowTypography.size, weight: .medium)") &&
            !clients.contains("Theme.number(1") &&
            !clients.contains(".font(.system(size: 11, weight: .semibold))") &&
            !clients.contains(".font(.system(size: 12, weight: .medium))"),
            "Status, name, last online, usage figures, and quota share one 13pt row size"
        )
        require(
            !clients.contains("DateFormatter()") &&
            !miniTraffic.contains("DateFormatter()") &&
            !trafficChart.contains("DateFormatter()") &&
            !contentView.contains("DateFormatter()"),
            "Formatters must be cached, not rebuilt per row per frame"
        )

        let xuiClient = try source("Sources/Bandwagon/Services/XUIClient.swift")
        let appModel = try source("Sources/Bandwagon/Services/AppModel.swift")
        require(
            !clients.contains("serverResetSyncBar") &&
            !clients.contains("流量重置与服务器同步") &&
            !clients.contains("在设置中管理") &&
            !clients.contains("setSyncClientResetWithServer") &&
            settings.contains("$draft.syncClientResetWithServer") &&
            settings.contains("trafficResetSyncRow") &&
            xuiClient.contains("func resetAllClientsTraffic(") &&
            xuiClient.contains("func normalizeBuiltInTrafficResetToNever(") &&
            appModel.contains("func coordinateServerResetSync()"),
            "Traffic reset sync is configured only in Settings; Clients shows no sync UI"
        )
        require(
            appRoot.contains("AppUpdateCenter.shared.startAutomaticUpdates(enabled: model.settings.autoUpdate)") &&
            settings.contains("Toggle(\"自动检查并安装更新\", isOn: $draft.autoUpdate)") &&
            settings.contains("onChange(of: draft.autoUpdate)") &&
            settingsStore.contains("object[\"AUTO_UPDATE\"]") &&
            settingsStore.contains("settings.autoUpdate") &&
            updateCenter.contains("func startAutomaticUpdates(enabled: Bool)") &&
            updateCenter.contains("performCheck(autoInstall: true)") &&
            updateCenter.contains("Task.sleep(for: .seconds(6 * 60 * 60))"),
            "Updates must check themselves after launch and install when one is found; the toggle, its setting, and the loop must stay wired"
        )
        require(
            settings.contains("if let version = foundUpdateVersion") &&
            settings.contains("private var foundUpdateVersion: String?") &&
            settings.contains("case .downloading, .installing:") &&
            settings.contains("return updateCenter.fallbackUpdate?.version"),
            "The newest version must stay visible while it downloads and installs, not only while it waits"
        )
        require(
            !overview.contains("3X-UI 已连接") &&
            !overview.contains("面板运行正常") &&
            !overview.contains("查看客户端") &&
            overview.contains("xuiSection") &&
            overview.contains("if let xui = model.overview.xui, let error = xui.error") &&
            !overview.contains("else { return }"),
            "Overview must omit the healthy 3X-UI status strip and still handle XUI failures"
        )

        // Batch 1: tinted status pills, pill buttons, bundled fonts, bottom status bar.
        require(
            components.contains("tone.color.opacity(0.13)") &&
            components.contains("in: Capsule()") &&
            components.contains("Theme.ui(size, weight: .medium)"),
            "Status pills must be tinted capsules: a wash of the state colour, dot and word together"
        )
        require(
            sharedComponents.contains("struct PrimaryButtonStyle: ButtonStyle") &&
            sharedComponents.contains("struct SecondaryButtonStyle: ButtonStyle") &&
            sharedComponents.contains("struct DestructiveButtonStyle: ButtonStyle") &&
            sharedComponents.contains("struct TextActionButtonStyle: ButtonStyle") &&
            theme.contains("enum ButtonSize") &&
            sharedComponents.contains("size: Theme.ButtonSize = .medium") &&
            !sharedComponents.contains("compact ? Theme.controlHeight : 40") &&
            !statusViews.contains(".borderedProminent") &&
            !connectionFields.contains(".borderedProminent") &&
            !onboarding.contains(".borderedProminent") &&
            !onboarding.contains(".buttonStyle(.bordered)") &&
            !settings.contains(".borderedProminent") &&
            !settings.contains(".buttonStyle(.bordered)") &&
            !detail.contains(".borderedProminent"),
            "Buttons are the L/M/S size system: one gradient primary per screen, filled control-surface secondary, danger-wash destructive, S text actions; no system prominent/bordered button may remain"
        )
        require(
            theme.contains(".custom(AppFonts.ui, size: 11.5)") &&
            theme.contains(".custom(AppFonts.ui, size: 13)") &&
            theme.contains("static func ui(") &&
            theme.contains("static func figure(") &&
            theme.contains("static func number(") &&
            theme.contains(".custom(AppFonts.display, size: size)") &&
            theme.contains(".monospacedDigit()") &&
            app.contains("AppFonts.register()") &&
            appFonts.contains("\"Satoshi Variable\"") &&
            appFonts.contains("\"Clash Display Variable\"") &&
            appFonts.contains("CTFontManagerRegisterFontsForURL"),
            "UI text must render in Satoshi through Theme tokens and hero numbers (20pt and up) in Clash Display, with inline figures in tabular Satoshi, registered at launch"
        )
        // Batch A (font system): Clash Display is the hero face only — no
        // Theme.number call may pass a teen size anywhere in the app. The
        // ring meter is the one indirection: it branches on labelSize.
        require(
            !clients.contains("Theme.number(1") &&
            !overview.contains("Theme.number(1") &&
            !miniTraffic.contains("Theme.number(1") &&
            !trafficChart.contains("Theme.number(1") &&
            !detail.contains("Theme.number(1") &&
            !components.contains("Theme.number(1") &&
            sharedComponents.contains("labelSize >= 20 ? Theme.number(labelSize) : Theme.figure(labelSize)"),
            "Theme.number is Clash Display for hero figures (20pt and up) only; smaller figures use Theme.figure"
        )
        let systemFontText = try systemFontTextUsages()
        require(
            systemFontText.isEmpty,
            "UI text must use Theme tokens, not .font(.system(: \(systemFontText.joined(separator: ", "))"
        )
        require(
            contentView.contains("ShellStatusBar()") &&
            shellStatusBar.contains("所有服务正常") &&
            shellStatusBar.contains("\"Bandwagon\"") &&
            shellStatusBar.contains("\"3X-UI\"") &&
            shellStatusBar.contains("个服务异常") &&
            shellStatusBar.contains("正在同步") &&
            shellStatusBar.contains("尚未配置服务") &&
            shellStatusBar.contains("model.overview.bwh?.error") &&
            shellStatusBar.contains("model.overview.xui?.error"),
            "The shell must end in a status bar driven by the real model state, naming the services actually configured"
        )
        require(
            !contentView.contains("VStack(spacing: 0) {\n            splitView\n            ShellStatusBar()"),
            "The status bar lives under the content only; the sidebar runs full height so no seam sits beneath it"
        )
        require(
            !overview.contains(".frame(width: 52"),
            "The top-client pill must not be squeezed into the old 52pt slot once it carries a tinted background"
        )
        require(
            overview.contains(".glassEffect(.regular") &&
            overview.contains("Theme.altitudeHero") &&
            !overview.contains(".glassEffect(.clear") &&
            shellStatusBar.contains(".glassEffect(.regular") &&
            shellStatusBar.contains("Theme.statusBarUnderlay") &&
            shellStatusBar.contains(".overlay(alignment: .top)") &&
            !shellStatusBar.contains(".glassEffect(.clear") &&
            !shellStatusBar.contains("Theme.canvas") &&
            !clients.contains("glassEffect") &&
            !vps.contains("glassEffect") &&
            !trafficChart.contains("glassEffect"),
            "Liquid Glass lives on the floating layer only: the overview hero and the shell status bar, regular variant; the status bar carries the underlay token under the glass plus a top edge, so the glass reads in both modes instead of vanishing into the canvas (Batch F: the light underlay is a solid deeper grey, the white elevated fill separated by only 1.7 L*); client rows, the VPS page and charts stay flat"
        )
        require(
            !detail.contains(".background(Theme.surface)") &&
            !detail.contains("glassEffect"),
            "The client detail sheet paints no opaque fill of its own, so the macOS 26 system sheet material shows through; it adds no glassEffect on top of that material"
        )
        require(
            packageApp.contains("fetch-fonts.sh") &&
            packageApp.contains("Contents/Resources/Fonts") &&
            packageApp.contains("Satoshi-Variable.ttf missing") &&
            fetchFonts.contains("api.fontshare.com/v2/fonts/download/satoshi") &&
            fetchFonts.contains("api.fontshare.com/v2/fonts/download/clash-display"),
            "Packaging must fetch the Fontshare kits at build time and copy them into the app bundle, failing loudly if a font is missing"
        )

        // Batch H (detail polish): dedup, skeleton alignment, hover, menus.
        require(
            app.contains("CommandMenu(\"显示\")") &&
            app.contains("pageButton(.overview, shortcut: \"1\")") &&
            app.contains("pageButton(.clients, shortcut: \"3\")") &&
            app.contains("pageButton(.settings, shortcut: \",\")") &&
            app.contains("Button(\"保存设置\")") &&
            contentView.contains("focusedSceneValue(\\.selectedTab, $tab)") &&
            settings.contains("\\.settingsSave") &&
            !contentView.contains("keyboardShortcut(\"1\"") &&
            !settings.contains("keyboardShortcut(\"s\""),
            "Page switching and settings save live in real menus via focused values, not zero-size hidden buttons"
        )
        require(
            !forecastViews.contains("forecast.detail") &&
            miniTraffic.contains("峰值日") &&
            !miniTraffic.contains("stat(title: \"日均\"") &&
            !overview.contains("updatedLabel"),
            "今日/日均 appear once (the hero), 更新于 once (the toolbar); the mini card footer reports peak day and week total instead"
        )
        require(
            occurrences(of: "metricColumn", in: skeleton) == 5 &&
            occurrences(of: "ForEach(0..<3", in: skeleton) == 2,
            "Skeletons mirror the real layout: four hero metric columns, three-column system specs"
        )
        require(
            sharedComponents.contains("struct PanelLink: View") &&
            sharedComponents.contains("TextActionButtonStyle()") &&
            sharedComponents.contains("FilledButtonBody") &&
            settings.contains("SettingsSectionHeader") &&
            clients.contains("HoverWashButtonStyle(horizontalInset: 6, verticalInset: 4)") &&
            sharedComponents.contains("struct HoverWashButtonStyle: ButtonStyle") &&
            settings.contains("PrimaryButtonStyle()") &&
            settings.contains("SecondaryButtonStyle()") &&
            !settings.contains("compact: true"),
            "Buttons, panel links, settings section headers and sort headers answer the pointer with hover feedback; settings row buttons are the M tier"
        )
        require(
            clients.contains("actionTitle: \"清除筛选\"") &&
            clients.contains(".frame(height: 6)") &&
            trafficChart.contains("dashed: true") &&
            !trafficChart.contains("RoundedRectangle(cornerRadius: 2") &&
            detail.contains("keyboardShortcut(.cancelAction)") &&
            !settings.contains(".padding(18)") &&
            !clients.contains("Panel(padding: 18)"),
            "Filtered empty state offers 清除筛选, quota bar matches UsageBar at 6pt, chart legend is one line-sample vocabulary, the detail sheet closes on Esc, panel padding is one value"
        )

        // Batch I-1 (texture foundation): material tokens, icon chips,
        // control tiers. The base ladder hexes are pinned in
        // ContrastRegression; here the structure is pinned.
        require(
            theme.contains("static let panelGradient") &&
            theme.contains("static let panelHighlight") &&
            theme.contains("static let controlSurface") &&
            theme.contains("static let insetSurface") &&
            theme.contains("static let focusRing") &&
            theme.contains("enum IconTone") &&
            sharedComponents.contains("struct IconChip: View") &&
            sharedComponents.contains("Theme.panelGradient") &&
            sharedComponents.contains("Theme.panelShadowAmbient") &&
            !sharedComponents.contains("glassEffect"),
            "Panels carry the derived material layer (gradient, highlight, two shadows) over the unchanged base ladder; glass stays on the floating layer"
        )
        require(
            settings.contains("tone: .connection") &&
            settings.contains("tone: .clients") &&
            settings.contains("tone: .advanced") &&
            settings.contains("tone: .automation") &&
            settings.contains("tone: .appearance") &&
            settings.contains("tone: .menuBar") &&
            settings.contains("tone: .sync") &&
            settings.contains("tone: .update") &&
            !settings.contains("SettingsIcon"),
            "Settings rows carry family-coloured icon chips; the grey SettingsIcon tile is gone"
        )
        require(
            settings.contains(".frame(width: 148, height: Theme.controlHeight)") &&
            clients.contains(".frame(width: 288, height: Theme.controlHeight)") &&
            clients.contains(".frame(width: 232, height: Theme.controlHeight)") &&
            clients.contains("Theme.focusRing") &&
            detail.contains("DestructiveButtonStyle(size: .small)") &&
            detail.contains(".frame(width: 208, height: Theme.controlHeight)") &&
            occurrences(of: ".controlSize(.small)", in: detail) == 1 &&
            detail.contains("SecondaryButtonStyle(size: .small)"),
            "Pickers, segmented controls and the search field sit in the M control height; detail actions use the size tiers and only progress spinners stay small"
        )

        // Batch I-2 (grouped rhythm): settings groups, one field chrome,
        // and row heights shared by the three pages, sheet, wizard and
        // skeletons.
        let romanField = try source("Sources/Bandwagon/Views/Components/RomanCredentialField.swift")
        require(
            theme.contains("static let groupedRowHeight: CGFloat = 52") &&
            theme.contains("static let groupedSubtitleRowHeight: CGFloat = 62") &&
            theme.contains("static let groupedDividerLeading: CGFloat = 60") &&
            theme.contains("static let groupedSectionSpacing: CGFloat = 22") &&
            theme.contains("static let clientTableHeaderHeight: CGFloat = 38") &&
            theme.contains("static let clientTableRowHeight: CGFloat = 54") &&
            settings.contains(".panelSurface()") &&
            settings.contains("cornerRadius: Theme.panelRadius") &&
            settings.contains("Theme.groupedDividerLeading") &&
            settings.contains("Theme.groupedSectionSpacing") &&
            settings.contains(".insetSurface()") &&
            settings.contains("cornerRadius: 0"),
            "Settings is three inset groups on the 52/62 row rhythm with 60pt divider inset and 22pt group spacing"
        )
        require(
            !connectionFields.contains(".roundedBorder") &&
            !connectionFields.contains("minHeight: 34") &&
            connectionFields.contains("Theme.fieldRadius") &&
            connectionFields.contains("Theme.controlSurface") &&
            connectionFields.contains("Theme.focusRing") &&
            connectionFields.contains("spacing: 7") &&
            romanField.contains("field.isBezeled = false") &&
            romanField.contains("field.placeholderString = \"\"") &&
            romanField.contains("RomanInputPolicy.apply(to: field)"),
            "Connection and credential fields share the M-tier control chrome; the Roman input policy stays"
        )
        require(
            onboarding.contains("Theme.onboardingColumnWidth") &&
            theme.contains("static let onboardingColumnWidth: CGFloat = 560") &&
            onboarding.contains("Theme.border") &&
            detail.contains("Theme.detailSheetWidth") &&
            theme.contains("static let detailSheetWidth: CGFloat = 560") &&
            detail.contains(".insetSurface()") &&
            detail.contains("Theme.groupedSubtitleRowHeight"),
            "Wizard and detail sheet share the 560pt column; the sheet editor is an inset surface"
        )
        require(
            overview.contains("Theme.overviewClientRowHeight") &&
            overview.contains(".padding(.leading, 48)") &&
            overview.contains("Theme.rowHover") &&
            clients.contains("Theme.clientTableHeaderHeight") &&
            clients.contains("Theme.clientTableRowHeight") &&
            clients.contains("Theme.rowHover") &&
            vps.contains(".padding(.top, 20)") &&
            skeleton.contains("Theme.insetSurface") &&
            skeleton.contains("dimmed ? 0.55 : 0.88") &&
            skeleton.contains("width: 288, height: Theme.controlHeight") &&
            skeleton.contains("width: 232, height: Theme.controlHeight") &&
            skeleton.contains("Theme.clientTableHeaderHeight") &&
            skeleton.contains("Theme.clientTableRowHeight"),
            "Overview, server, clients and their skeletons share the grouped row rhythm"
        )

        // Batch G (settings guidance cleanup): wizard back button,
        // disclosure state for VoiceOver, one banner surface, saved
        // banner dwell, icon/heading alignment. L8's field chrome was
        // already unified by I-2 and is locked above.
        require(
            onboarding.contains("Button(\"返回\")") &&
            onboarding.contains("step = .bandwagon") &&
            onboarding.contains("StatusBanner(") &&
            !onboarding.contains("Label(\"未能保存设置"),
            "Wizard step 2 must offer 返回 keeping the draft, and its save failure is a StatusBanner, not a bare label"
        )
        require(
            settings.contains(".accessibilityValue(isOpen ? \"已展开\" : \"已折叠\")") &&
            settings.contains("icon: \"rectangle.connected.to.line.below\"") &&
            !settings.contains("person.2.fill") &&
            settings.contains(".padding(.leading, Theme.groupedRowHorizontalPadding)"),
            "Disclosure headers announce expanded state, the 3X-UI icon no longer means clients, and block headings align with grouped row content"
        )
        require(
            occurrences(of: "StatusBanner(", in: settings) == 4 &&
            statusViews.contains("strokeBorder(tint.opacity(0.28)") &&
            !settings.contains("Theme.accent.opacity(0.08)") &&
            !settings.contains("Theme.warning.opacity(0.09)") &&
            !settings.contains("Theme.success.opacity(0.08)"),
            "Every settings notice is the shared StatusBanner with the one wash-plus-stroke border rule; no hand-rolled banner surfaces remain"
        )
        require(
            settings.contains("deadline: .now() + 4.0") &&
            !settings.contains("+ 1.8") &&
            settings.contains("savedToken == token"),
            "The saved confirmation dwells four seconds and an earlier save's timer cannot hide a later one"
        )

        print("PASS unified cards, optional actions, flat settings, error navigation, quota composition, stable chart marks, shared monitoring components, refresh cadence, overrun verdicts, stale-data banners, ring tint, reduce motion, cached formatters, automatic updates, tinted status pills, pill buttons, bundled fonts, font system, hero glass, the shell status bar, dark surface ladder, hero middle stats, quota bars, detail polish, texture foundation, grouped rhythm, light mode, and settings guidance")
    }

    private static func source(_ path: String) throws -> String {
        try String(contentsOfFile: path, encoding: .utf8)
    }

    /// Every `.font(.system(` still standing under Sources/Bandwagon/Views,
    /// minus the three documented exceptions: the menu-bar panel (a
    /// system-level popover where SF is the native face), SF Symbol glyph
    /// sizing (the `.font` on an `Image(systemName:)` sizes the symbol, not
    /// text), and the subscription URL, which is data set in the system
    /// monospace design because the app bundles no mono face.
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
