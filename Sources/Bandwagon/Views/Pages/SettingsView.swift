import AppKit
import SwiftUI

/// Minimalist macOS-native Settings page:
/// - `PageHeader(title: "设置").pageHeaderInsets()` shares the exact same top-left
///   coordinate baseline (`leading = 28pt`, `top = 52pt`, `24pt semibold`) as Overview,
///   Server, and Clients so switching tabs never jumps.
/// - Form sections below are capped at `640pt` (`Theme.settingsColumnWidth`) and
///   left-aligned along the exact same `28pt` axis as the page title.
/// - Pure white cards (`#FFFFFF` on `#F5F5F7` in Light mode, `#1E2025` on `#0B0C0E`
///   in Dark mode) with `1px` `Theme.border` (`opacity 0.08`) and zero outer shadows.
/// - Strictly one standard macOS control per row (standard native `.switch` toggles
///   for Menu Bar and Automatic Updates, soft neutral appearance segmented control).
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum ActiveModal: String, Identifiable {
        case bandwagon
        case xui
        var id: String { rawValue }
    }

    @State private var activeModal: ActiveModal?
    @State private var draft = AppSettings()
    @State private var saved = false
    @State private var savedToken = UUID()
    @State private var saveFailed = false
    @State private var saving = false

    @AppStorage(MenuBarPreference.key) private var showMenuBar = true
    @ObservedObject private var updateCenter = AppUpdateCenter.shared

    private var isDirty: Bool { draft != model.settings }

    private var hasTopBanner: Bool {
        model.credentialAccessWarning != nil || saveFailed || saved || isDirty
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                PageHeader(title: "设置")
                    .pageHeaderInsets()

                VStack(alignment: .leading, spacing: 0) {
                    if hasTopBanner {
                        bannersSection
                            .padding(.bottom, Theme.groupedSectionSpacing)
                    }

                    sectionHeading("连接")
                    connectionGroup

                    sectionHeading("偏好")
                        .padding(.top, Theme.groupedSectionSpacing)
                    preferenceGroup
                }
                .frame(maxWidth: Theme.settingsColumnWidth, alignment: .leading)
                .padding(.horizontal, Theme.pagePadding)
                .padding(.bottom, Theme.pagePadding)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollEdgeEffectHidden(for: .top)
        .ignoresSafeArea(.container, edges: .top)
        .navigationTitle("设置")
        .focusedSceneValue(
            \.settingsSave,
            SettingsSaveCommand(isEnabled: isDirty && !saving, save: performSave)
        )
        .sheet(item: $activeModal) { modal in
            switch modal {
            case .bandwagon:
                BandwagonConnectionSheet()
                    .environment(model)
            case .xui:
                XUIConnectionSheet()
                    .environment(model)
            }
        }
        .onAppear {
            draft = model.settings
        }
        .onChange(of: model.settings) { _, latest in
            draft = latest
        }
        .onChange(of: draft.refreshSeconds) { _, newValue in
            guard newValue != model.settings.refreshSeconds else { return }
            performSave()
        }
        .onChange(of: draft.autoUpdate) { _, newValue in
            guard newValue != model.settings.autoUpdate else { return }
            performSave()
            AppUpdateCenter.shared.startAutomaticUpdates(enabled: newValue)
        }
    }

    // MARK: - Connection Group

    private var connectionGroup: some View {
        flatGroupedCard {
            ConnectionSummaryRow(
                title: "Bandwagon",
                icon: "globe",
                isConnected: model.settings.bwhReady,
                hasError: model.overview.bwh?.error != nil,
                summary: SettingsMasking.bandwagonSummary(
                    settings: model.settings,
                    bwh: model.overview.bwh
                )
            ) {
                activeModal = .bandwagon
            }

            rowDivider

            ConnectionSummaryRow(
                title: "3X-UI",
                icon: "link",
                isConnected: model.settings.xuiReady,
                hasError: model.overview.xui?.error != nil,
                summary: SettingsMasking.xuiSummary(settings: model.settings)
            ) {
                activeModal = .xui
            }
        }
    }

    // MARK: - Preference Group (Strictly 1 Native Control Per Row)

    private var preferenceGroup: some View {
        flatGroupedCard {
            refreshRow
            rowDivider
            appearanceRow
            rowDivider
            menuBarRow
            rowDivider
            autoUpdateRow
            rowDivider
            softwareUpdateRow
        }
    }

    private var refreshRow: some View {
        monochromeRow(title: "自动刷新", icon: "arrow.clockwise") {
            RefreshIntervalPicker(selection: $draft.refreshSeconds, labelForSeconds: refreshLabel)
        }
    }

    private var appearanceRow: some View {
        monochromeRow(title: "外观", icon: "circle.lefthalf.filled") {
            NeutralAppearancePicker(selection: appearanceSelection)
        }
    }

    private var menuBarRow: some View {
        HStack(spacing: 12) {
            monochromeGlyph("menubar.rectangle")
            Text("菜单栏")
                .font(Theme.ui(14, weight: .medium))
            Spacer(minLength: 12)
            Toggle("在菜单栏显示", isOn: $showMenuBar)
                .labelsHidden()
                .toggleStyle(.switch)
                .focusEffectDisabled()
        }
        .padding(.horizontal, Theme.groupedRowHorizontalPadding)
        .frame(minHeight: Theme.groupedRowHeight)
        .contentShape(Rectangle())
        .onTapGesture { showMenuBar.toggle() }
    }

    private var autoUpdateRow: some View {
        HStack(spacing: 12) {
            monochromeGlyph("arrow.triangle.2.circlepath")
            Text("自动检查并安装更新")
                .font(Theme.ui(14, weight: .medium))
            Spacer(minLength: 12)
            Toggle("自动检查并安装更新", isOn: $draft.autoUpdate)
                .labelsHidden()
                .toggleStyle(.switch)
                .focusEffectDisabled()
        }
        .padding(.horizontal, Theme.groupedRowHorizontalPadding)
        .frame(minHeight: Theme.groupedRowHeight)
        .contentShape(Rectangle())
        .onTapGesture { draft.autoUpdate.toggle() }
    }

    private var softwareUpdateRow: some View {
        HStack(spacing: 12) {
            monochromeGlyph("arrow.down.circle")

            VStack(alignment: .leading, spacing: 2) {
                Text("软件更新")
                    .font(Theme.ui(14, weight: .medium))
                Text(updateStatusLine)
                    .font(Theme.ui(11.5))
                    .foregroundStyle(updateSubtitleColor)
                    .lineLimit(1)
            }

            Spacer(minLength: 12)

            if updateCenter.isBusy {
                ProgressView()
                    .controlSize(.small)
                    .frame(width: 72, height: Theme.ButtonSize.small.height)
            } else if case .available = updateCenter.phase {
                Button(updateButtonTitle) { updateCenter.checkOrInstall() }
                    .buttonStyle(PrimaryButtonStyle(size: .small))
                    .focusEffectDisabled()
            } else {
                Button(updateButtonTitle) { updateCenter.checkOrInstall() }
                    .buttonStyle(SecondaryButtonStyle(size: .small))
                    .focusEffectDisabled()
            }
        }
        .padding(.horizontal, Theme.groupedRowHorizontalPadding)
        .frame(minHeight: Theme.groupedSubtitleRowHeight)
    }

    // MARK: - Helpers & Persistence

    private func flatGroupedCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.panelRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .background(Theme.surface, in: shape)
        .overlay(shape.strokeBorder(Theme.border, lineWidth: 1))
        .clipShape(shape)
    }

    private var rowDivider: some View {
        CardDivider()
            .padding(.leading, Theme.groupedDividerLeading)
    }

    private func sectionHeading(_ title: String) -> some View {
        Text(title)
            .font(Theme.ui(12, weight: .semibold))
            .foregroundStyle(Theme.secondaryText)
            .padding(.leading, 4)
            .padding(.bottom, Theme.groupedHeadingSpacing)
    }

    private func monochromeGlyph(_ systemName: String) -> some View {
        Image(systemName: systemName)
            .font(.system(size: 15, weight: .regular))
            .foregroundStyle(Theme.secondaryText)
            .frame(width: 20)
            .accessibilityHidden(true)
    }

    private func monochromeRow<Trailing: View>(
        title: String,
        icon: String,
        @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        HStack(spacing: 12) {
            monochromeGlyph(icon)
            Text(title)
                .font(Theme.ui(14, weight: .medium))
            Spacer(minLength: 12)
            trailing()
        }
        .padding(.horizontal, Theme.groupedRowHorizontalPadding)
        .frame(minHeight: Theme.groupedRowHeight)
    }

    private var appearanceSelection: Binding<AppearanceMode> {
        Binding(
            get: { draft.appearance },
            set: { newValue in
                draft.appearance = newValue
                model.setAppearance(newValue)
            }
        )
    }

    private var bannersSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let warning = model.credentialAccessWarning {
                StatusBanner(
                    title: warning,
                    icon: "exclamationmark.triangle.fill",
                    tint: Theme.pillWarningText
                )
            }
            if saveFailed {
                StatusBanner(
                    title: "设置未能写入 settings.json",
                    message: "请检查 ~/Library/Application Support/Bandwagon/ 权限后重试",
                    icon: "exclamationmark.triangle.fill",
                    tint: Theme.pillWarningText
                )
            } else if isDirty {
                StatusBanner(
                    title: "有未保存的更改",
                    icon: "pencil.circle.fill",
                    tint: Theme.accent,
                    trailingText: "⌘S"
                )
            } else if saved {
                StatusBanner(
                    title: "已保存",
                    icon: "checkmark.circle.fill",
                    tint: Theme.pillSuccessText
                )
            }
        }
    }

    private var foundUpdateVersion: String? {
        switch updateCenter.phase {
        case .available(let version, _):
            return version
        case .downloading, .installing:
            return updateCenter.fallbackUpdate?.version
        case .idle, .checking, .upToDate, .failed:
            return nil
        }
    }

    private var updateButtonTitle: String {
        switch updateCenter.phase {
        case .available:
            return "安装并重启"
        case .checking:
            return "检查中…"
        case .downloading:
            return "下载中…"
        case .installing:
            return "安装中…"
        case .idle, .upToDate, .failed:
            return "检查更新"
        }
    }

    private var updateStatusLine: String {
        if let version = foundUpdateVersion {
            return "发现新版本 \(version)"
        }
        switch updateCenter.phase {
        case .upToDate:
            return "已是最新版本（\(currentVersionString)）"
        case .failed(let message):
            return message
        case .idle, .checking, .downloading, .installing, .available:
            return "当前版本 \(currentVersionString)"
        }
    }

    private var currentVersionString: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "5.3"
        return "v\(short)"
    }

    private var updateSubtitleColor: Color {
        if foundUpdateVersion != nil {
            return Theme.pillAccentText
        }
        switch updateCenter.phase {
        case .upToDate:
            return Theme.pillSuccessText
        case .failed:
            return Theme.pillWarningText
        default:
            return Theme.secondaryText
        }
    }

    private func refreshLabel(_ seconds: Int) -> String {
        switch seconds {
        case 0: return "仅手动"
        case 60: return "1 分钟"
        case 300: return "5 分钟"
        case 900: return "15 分钟"
        case 1800: return "30 分钟"
        default: return "\(max(1, seconds / 60)) 分钟"
        }
    }

    private func performSave() {
        guard !saving else { return }
        saving = true
        Task {
            draft.xuiApiToken = ""
            draft.xuiTwoFactor = ""
            let didSave = await model.saveSettings(draft)
            saving = false
            saveFailed = !didSave
            if didSave {
                draft = model.settings
                draft.xuiTwoFactor = ""
                let token = UUID()
                savedToken = token
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { saved = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
                    guard savedToken == token else { return }
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { saved = false }
                }
            }
        }
    }
}

/// Soft neutral white/light-grey sliding appearance segmented control.
private struct NeutralAppearancePicker: View {
    @Binding var selection: AppearanceMode
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Segment: Identifiable {
        let mode: AppearanceMode
        let title: String
        let icon: String
        var id: AppearanceMode { mode }
    }

    private let segments: [Segment] = [
        Segment(mode: .light, title: "浅色", icon: "sun.max"),
        Segment(mode: .dark, title: "深色", icon: "moon"),
        Segment(mode: .system, title: "系统", icon: "display"),
    ]

    var body: some View {
        HStack(spacing: 2) {
            ForEach(segments) { segment in
                let active = selection == segment.mode
                let thumbShape = RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                Button {
                    withAnimation(reduceMotion ? nil : .spring(response: 0.24, dampingFraction: 0.88)) {
                        selection = segment.mode
                    }
                } label: {
                    HStack(spacing: 4.5) {
                        Image(systemName: segment.icon)
                            .font(.system(size: 11, weight: active ? .semibold : .regular))
                        Text(segment.title)
                            .font(Theme.ui(12, weight: active ? .semibold : .medium))
                    }
                    .foregroundStyle(active ? Color.primary : Theme.secondaryText)
                    .padding(.horizontal, 9)
                    .frame(height: 24)
                    .background {
                        if active {
                            thumbShape
                                .fill(Theme.segmentedSelected)
                                .shadow(color: Theme.controlShadow, radius: 1.5, y: 0.5)
                        }
                    }
                    .overlay {
                        if active {
                            thumbShape.strokeBorder(Theme.border, lineWidth: 0.8)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()
                .accessibilityLabel("外观：\(segment.title)")
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }
        .padding(3)
        .background(
            Theme.segmentedTrack,
            in: RoundedRectangle(cornerRadius: 8.5, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 1)
        )
    }
}

/// Clean neutral dropdown pill for automatic refresh cadence.
private struct RefreshIntervalPicker: View {
    @Binding var selection: Int
    let labelForSeconds: (Int) -> String

    @State private var hovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Menu {
            ForEach(AppSettings.refreshChoices, id: \.self) { seconds in
                Button {
                    selection = seconds
                } label: {
                    if selection == seconds {
                        Label(labelForSeconds(seconds), systemImage: "checkmark")
                    } else {
                        Text(labelForSeconds(seconds))
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(labelForSeconds(selection))
                    .font(Theme.ui(12.5, weight: .medium))
                    .foregroundStyle(.primary)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(Theme.tertiaryText)
            }
            .padding(.horizontal, 11)
            .frame(height: 28)
            .background(
                hovered ? Theme.controlSurfaceHover : Theme.controlSurface,
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Theme.controlBorder, lineWidth: 1)
            )
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .focusEffectDisabled()
        .onHover { hovered = $0 }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hovered)
        .accessibilityLabel("自动刷新频率")
    }
}

/// Single-line connection summary row in Settings.
private struct ConnectionSummaryRow: View {
    let title: String
    let icon: String
    let isConnected: Bool
    let hasError: Bool
    let summary: String
    let action: () -> Void

    @State private var hovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(Theme.secondaryText)
                    .frame(width: 20)
                    .accessibilityHidden(true)

                Text(title)
                    .font(Theme.ui(14, weight: .medium))
                    .foregroundStyle(.primary)

                Spacer(minLength: 12)

                if isConnected {
                    HStack(spacing: 7) {
                        Circle()
                            .fill(hasError ? Theme.danger : Theme.success)
                            .frame(width: 6.5, height: 6.5)
                        Text(summary)
                            .font(Theme.ui(12.5))
                            .foregroundStyle(Theme.secondaryText)
                            .lineLimit(1)
                        Text("管理")
                            .font(Theme.ui(12.5, weight: .medium))
                            .foregroundStyle(Theme.tertiaryText)
                            .padding(.leading, 4)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.tertiaryText)
                    }
                } else {
                    Text("登录")
                        .font(Theme.ui(12.5, weight: .medium))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 12)
                        .frame(height: 26)
                        .background(Theme.controlSurface, in: Capsule())
                        .overlay(Capsule().strokeBorder(Theme.controlBorder, lineWidth: 1))
                }
            }
            .padding(.horizontal, Theme.groupedRowHorizontalPadding)
            .frame(minHeight: Theme.groupedRowHeight)
            .background(hovered ? Theme.rowHover : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .onHover { hovered = $0 }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hovered)
        .accessibilityValue(isConnected ? "已连接，\(summary)" : "未连接")
    }
}
