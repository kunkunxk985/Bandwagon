import AppKit
import Foundation
import Observation

@MainActor
@Observable
final class AppModel {
    var settings = AppSettings()
    var overview = OverviewResponse()
    /// Whether this cycle's quota is projected to hold. Computed once per refresh
    /// rather than per render, because it walks the whole history.
    var forecast: TrafficForecast?
    var xuiLoading = false
    var bwhLoading = false
    var xuiNeedsSettings = false
    var bwhNeedsSettings = false
    var loading: Bool { xuiLoading || bwhLoading }
    var error: String? { overview.xui?.error ?? overview.bwh?.error }
    /// Shown when settings.json restored but the credential bridge could not read secrets.
    var credentialAccessWarning: String?
    /// Three missed polls. With polling switched off the bar is much higher, so a
    /// deliberate manual-only setup does not read as broken.
    var isStale: Bool {
        guard let fetchedAt = overview.fetchedAt else { return false }
        let interval = settings.refreshSeconds
        let limit = interval > 0 ? Double(interval) * 3 : 6 * 3600
        return Date().timeIntervalSince1970 - fetchedAt > limit
    }
    /// The client open in the trailing inspector. Lives here, not in a view, so the
    /// overview, the clients page and the menu bar can all open the same person.
    var inspectedClientID: String?
    /// Cross-surface navigation target (`ContentView.Tab.rawValue`), consumed by
    /// `ContentView` so the menu bar, status bar and ⌘F can jump straight to a page.
    var requestedTabRawValue: String?
    /// Spotlight-style ⌘K quick switcher state.
    var showQuickSwitcher = false
    var quickSwitcherFocused = false
    /// Monotonic counter incremented when ⌘F asks `ClientsView` to focus its search field.
    var focusClientSearchCount = 0
    /// Monotonic counter incremented whenever the inspected client's link is copied via ⌘C.
    var subscriptionCopyCount = 0
    /// Transient feedback shown in the status bar after clipboard or quick actions.
    var toastMessage: String?
    /// Clients page filter, search and sort. Stored on the model so leaving the
    /// page and coming back does not throw away what the user just narrowed.
    var clientListFilter = "全部"
    var clientListQuery = ""
    var clientListSort = "用量"
    var clientListSortAscending = false
    /// True while a text field owns the keyboard, so ⌘C keeps copying the
    /// selection instead of the inspected client's subscription link.
    var searchFieldFocused = false
    var quotaFieldFocused = false
    var suppressesSubscriptionCopy: Bool {
        searchFieldFocused || quotaFieldFocused || quickSwitcherFocused
    }
    /// The panel's subscription addresses; nil until asked once this session.
    private(set) var subscriptionBases: SubscriptionBases?
    private var refreshTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?
    /// Manual refreshes that arrived while one was already running. The in-flight
    /// refresh is left alone; this many extra rounds run after it finishes.
    private var pendingLoads = 0
    private var started = false
    private var autoRefreshTask: Task<Void, Never>?
    private var restoreTask: Task<SettingsLoadResult, Never>?
    private var settingsRestored = false

    func restoreSettings() async {
        guard !settingsRestored else { return }
        if restoreTask == nil {
            restoreTask = Task.detached(priority: .userInitiated) { SettingsStore.load() }
        }
        guard let restoreTask else { return }
        let loaded = await restoreTask.value
        settings = loaded.settings
        credentialAccessWarning = loaded.credentialAccessWarning
        settingsRestored = true
        self.restoreTask = nil
    }

    /// Launch sequence, safe to call from every scene that may appear first (the
    /// window or the menu bar item).
    func start() async {
        guard !started else { return }
        started = true
        await restoreSettings()
        let cachedTask = Task.detached(priority: .utility) { OverviewCacheStore.load() }
        if let cached = await cachedTask.value {
            overview = cached
            await recomputeForecastFromOverview()
        }
        await load()
        startAutoRefresh()
    }

    /// Polls on the configured interval. Idempotent on purpose: calling it while a
    /// poller is already running leaves the existing countdown alone, so window
    /// activation does not keep resetting the timer and starving it of a tick.
    func startAutoRefresh() {
        guard settingsRestored, autoRefreshTask == nil else { return }
        autoRefreshTask = Task { [weak self] in
            var consecutiveFailures = 0
            while !Task.isCancelled {
                guard let self else { return }
                // Nothing configured, or polling switched off: stop rather than spin.
                guard self.settings.bwhReady || self.settings.xuiReady else { return }
                let seconds = self.settings.refreshSeconds
                guard seconds > 0 else { return }
                let delay: Double
                if consecutiveFailures > 0 {
                    let backoff = Double(seconds) * pow(1.5, Double(min(consecutiveFailures, 4)))
                    delay = min(max(Double(seconds), backoff), 300)
                } else {
                    delay = Double(seconds)
                }
                do {
                    try await Task.sleep(for: .seconds(delay))
                } catch {
                    return
                }
                guard !Task.isCancelled else { return }
                // A refresh already in flight covers this tick.
                if self.loading { continue }
                await self.load()
                if self.error != nil {
                    consecutiveFailures += 1
                } else {
                    consecutiveFailures = 0
                }
            }
        }
    }

    func stopAutoRefresh() {
        autoRefreshTask?.cancel()
        autoRefreshTask = nil
    }

    /// Refresh on activation, but only once the snapshot is genuinely stale, so
    /// switching between windows does not hammer the panel.
    func refreshIfStale(olderThan seconds: Double = 60) async {
        guard settingsRestored else { return }
        guard let fetchedAt = overview.fetchedAt else {
            await load()
            return
        }
        guard Date().timeIntervalSince1970 - fetchedAt >= seconds else { return }
        await load()
    }

    func load() async {
        pendingLoads += 1
        if let current = refreshTask {
            await current.value
        }
        await drainPendingLoads()
    }

    /// Runs one refresh per queued request. A second ⌘R during a refresh does not
    /// start a parallel fetch and does not get dropped: it becomes the next round.
    private func drainPendingLoads() async {
        guard refreshTask == nil else { return }
        while pendingLoads > 0 {
            pendingLoads = 0
            let snapshot = settings
            xuiLoading = snapshot.xuiReady
            bwhLoading = snapshot.bwhReady
            let task = Task { await self.refresh(snapshot) }
            refreshTask = task
            await task.value
            if refreshTask == task {
                refreshTask = nil
            }
        }
    }

    /// Displays a transient confirmation message in the bottom status bar.
    func showToast(_ message: String) {
        toastTask?.cancel()
        toastMessage = message
        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.0))
            guard !Task.isCancelled else { return }
            self?.toastMessage = nil
        }
    }

    /// Copies a client's subscription link in the requested format (falling back to
    /// whichever format the panel offers) and triggers visual toast feedback.
    @discardableResult
    func copyClientSubscription(_ client: Client, format: SubscriptionLink.Format = .standard) async -> Bool {
        do {
            let links = try await subscriptionLinks(for: client)
            guard let matched = links.first(where: { $0.format == format }) ?? links.first else {
                showToast("该客户端暂无可用订阅链接")
                return false
            }
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(matched.url, forType: .string)
            if inspectedClientID == client.id {
                subscriptionCopyCount += 1
            }
            let formatLabel = matched.format == .clash ? "Clash " : ""
            showToast("已复制「\(client.name)」的 \(formatLabel)订阅链接")
            return true
        } catch {
            showToast("读取订阅链接失败")
            return false
        }
    }

    /// Copies the inspected client's standard subscription link, or the only
    /// link the panel offers. Returns false when there is nothing to copy.
    @discardableResult
    func copyInspectedSubscriptionLink() async -> Bool {
        guard !suppressesSubscriptionCopy else { return false }
        guard let id = inspectedClientID,
              let client = overview.xui?.clients?.first(where: { $0.id == id }) else { return false }
        return await copyClientSubscription(client, format: .standard)
    }

    private func refresh(_ snapshot: AppSettings) async {
        if !snapshot.xuiReady { overview.xui = nil }
        if !snapshot.bwhReady { overview.bwh = nil; overview.bwhHistory = nil; forecast = nil }
        async let xui: Void = refreshXUI(snapshot)
        async let bwh: Void = refreshBWH(snapshot)
        _ = await (xui, bwh)
        // A 2FA code is single-use: never reuse or persist it past one refresh attempt.
        if !settings.xuiTwoFactor.isEmpty {
            settings.xuiTwoFactor = ""
        }
        // Advance the clock only when every configured source actually answered.
        // Setting it unconditionally made "更新于" advertise fresh data right after
        // a failed refresh, which is worse than showing nothing.
        let bwhFresh = !snapshot.bwhReady || overview.bwh?.error == nil
        let xuiFresh = !snapshot.xuiReady || overview.xui?.error == nil
        if (snapshot.bwhReady || snapshot.xuiReady), bwhFresh, xuiFresh {
            overview.fetchedAt = Date().timeIntervalSince1970
            let toCache = overview
            Task.detached(priority: .utility) {
                _ = OverviewCacheStore.save(toCache)
            }
        }
    }

    private func refreshXUI(_ snapshot: AppSettings) async {
        xuiNeedsSettings = false
        guard snapshot.xuiReady else { return }
        defer { xuiLoading = false }
        // Leave the previous error up until this attempt finishes. Clearing it
        // here made a failing refresh blink the banner away and back.
        do {
            overview.xui = try await XUIClient.fetch(snapshot)
        } catch {
            // Retain the last successful data, but never manufacture an empty list.
            if overview.xui == nil { overview.xui = XUIOverview(configured: true) }
            overview.xui?.error = XUIError.safeMessage(error)
            xuiNeedsSettings = XUIError.needsSettings(error)
        }
    }

    private func recomputeForecastFromOverview() async {
        guard let bwh = overview.bwh, let history = overview.bwhHistory else {
            forecast = nil
            return
        }
        forecast = await Task.detached(priority: .utility) {
            TrafficForecast.make(
                points: history,
                usedBytes: bwh.usedBytes,
                quotaBytes: bwh.quotaBytes,
                resetAt: bwh.resetAt
            )
        }.value
    }

    private func refreshBWH(_ snapshot: AppSettings) async {
        bwhNeedsSettings = false
        guard snapshot.bwhReady else { return }
        defer { bwhLoading = false }
        do {
            let (bwh, history) = try await BWHClient.fetch(snapshot)
            overview.bwh = bwh
            overview.bwhHistory = history
            let forecast = await Task.detached(priority: .utility) {
                TrafficForecast.make(
                    points: history,
                    usedBytes: bwh.usedBytes,
                    quotaBytes: bwh.quotaBytes,
                    resetAt: bwh.resetAt
                )
            }.value
            self.forecast = forecast
        } catch {
            if overview.bwh == nil { overview.bwh = BWHOverview(configured: true) }
            var message = BWHError.safeMessage(error)
            // A connection that never got through may be a dead local proxy node
            // rather than a dead server; resolving the host tells them apart.
            if ProxyDiagnosis.isConnectivityFailure(error) {
                let apiBase = snapshot.bwhApiBase
                let hint = await Task.detached(priority: .utility) {
                    ProxyDiagnosis.explain(error: error, apiBase: apiBase)
                }.value
                if let hint { message = hint }
            }
            overview.bwh?.error = message
            bwhNeedsSettings = BWHError.needsSettings(error)
        }
    }

    // MARK: - Client actions

    /// Edits one client on the panel, then refreshes so every page shows the
    /// panel's own view of the result rather than an optimistic guess.
    func updateClient(_ client: Client, changes: ClientChanges) async throws {
        if let refreshTask { await refreshTask.value }
        try await XUIClient.updateClient(settings, client: client, changes: changes)
        await load()
    }

    func resetTraffic(_ client: Client) async throws {
        if let refreshTask { await refreshTask.value }
        try await XUIClient.resetTraffic(settings, client: client)
        await load()
    }

    /// Every subscription link the panel serves for `client`, standard first,
    /// asking the panel for its addresses once per session. Empty when the client
    /// has no subId or every format is switched off.
    func subscriptionLinks(for client: Client) async throws -> [SubscriptionLink] {
        guard let subId = client.subId, !subId.isEmpty else { return [] }
        if subscriptionBases == nil {
            subscriptionBases = try await XUIClient.subscriptionBases(settings)
        }
        guard let bases = subscriptionBases else { return [] }
        return [
            bases.standard.map { SubscriptionLink(format: .standard, url: $0 + subId) },
            bases.clash.map { SubscriptionLink(format: .clash, url: $0 + subId) },
        ].compactMap { $0 }
    }

    func saveSettings(_ newValue: AppSettings) async -> Bool {
        // Join any old refresh before applying new credentials; no stale result can win.
        if let refreshTask { await refreshTask.value }
        let previous = settings
        settings = newValue
        let persistence = Task.detached(priority: .userInitiated) { SettingsStore.save(newValue) }
        guard await persistence.value else {
            settings = previous
            return false
        }
        overview = OverviewResponse()
        subscriptionBases = nil
        // Restart so a changed interval takes effect now rather than after the
        // old countdown finishes.
        stopAutoRefresh()
        await load()
        startAutoRefresh()
        // Persistence succeeded; a failed refresh should surface as error banners,
        // not roll back the saved credentials in the UI.
        return true
    }

    /// Applies the window appearance immediately and writes only that key.
    /// A full save would reload the panels for a choice that does not affect them.
    func setAppearance(_ mode: AppearanceMode) {
        guard settings.appearance != mode else { return }
        settings.appearance = mode
        guard settingsRestored else { return }
        Task.detached(priority: .utility) {
            _ = SettingsStore.saveAppearance(mode)
        }
    }
}
