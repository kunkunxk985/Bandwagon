import AppKit
import SwiftUI

/// Refined symmetrical Settings page:
/// - Wraps `"设置"` heading, section headers, and grouped cards in one fixed `600pt`
///   (`Theme.settingsColumnWidth`) container centered horizontally in the main canvas
///   with `48pt` top breathing space and a centered `11pt` version footnote at the bottom.
/// - Every row includes a restrained `12pt` secondary grey subtitle (including
///   `"未绑定 KiwiVM 账号"` when Bandwagon is unconnected).
/// - Trailing controls share one clean macOS native micro-fill aesthetic: borderless `7pt`
///   rounded-rectangle buttons (`white.opacity(0.08)` / hover `0.13`), single-chevron
///   dropdown with `.menuIndicator(.hidden)` flush-aligned on the right, and `.controlSize(.small)` switches.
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
                    .padding(.bottom, 20)

                if hasTopBanner {
                    bannersSection
                        .padding(.bottom, Theme.groupedSectionSpacing)
                }

                sectionHeading("连接")
                connectionGroup

                sectionHeading("偏好")
                    .padding(.top, Theme.groupedSectionSpacing)
                preferenceGroup

                versionFootnote
                    .padding(.top, 28)
            }
            .frame(maxWidth: Theme.settingsColumnWidth, alignment: .leading)
            .padding(.horizontal, Theme.pagePadding)
            .padding(.top, 48)
            .padding(.bottom, 36)
            .frame(maxWidth: .infinity, alignment: .center)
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
                connectedSummary: SettingsMasking.bandwagonSummary(
                    settings: model.settings,
                    bwh: model.overview.bwh
                ),
                disconnectedSubtitle: "未绑定 KiwiVM 账号"
            ) {
                activeModal = .bandwagon
            }

            rowDivider

            ConnectionSummaryRow(
                title: "3X-UI",
                icon: "link",
                isConnected: model.settings.xuiReady,
                hasError: model.overview.xui?.error != nil,
                connectedSummary: SettingsMasking.xuiSummary(settings: model.settings),
                disconnectedSubtitle: "未连接 3X-UI 节点面板"
            ) {
                activeModal = .xui
            }
        }
    }

    // MARK: - Preference Group (12pt Subtitles + Strictly 1 Aligned Control Per Row)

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
        monochromeSubtitleRow(
            title: "自动刷新",
            subtitle: "定时同步套餐流量与客户端在线状态",
            icon: "arrow.clockwise"
        ) {
            RefreshIntervalPicker(selection: $draft.refreshSeconds, labelForSeconds: refreshLabel)
        }
    }

    private var appearanceRow: some View {
        monochromeSubtitleRow(
            title: "外观",
            subtitle: "切换浅色、深色或跟随系统外观",
            icon: "circle.lefthalf.filled"
        ) {
            NeutralAppearancePicker(selection: appearanceSelection)
        }
    }

    private var menuBarRow: some View {
        HStack(spacing: 14) {
            monochromeGlyph("menubar.rectangle")
            rowTitleStack(
                title: "菜单栏",
                subtitle: "在系统顶部菜单栏常驻显示实时余量"
            )
            Spacer(minLength: 12)
            Toggle("在菜单栏显示", isOn: $showMenuBar)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .focusEffectDisabled()
        }
        .padding(.horizontal, Theme.groupedRowHorizontalPadding)
        .frame(minHeight: Theme.groupedRowHeight)
        .contentShape(Rectangle())
        .onTapGesture { showMenuBar.toggle() }
    }

    private var autoUpdateRow: some View {
        HStack(spacing: 14) {
            monochromeGlyph("arrow.triangle.2.circlepath")
            rowTitleStack(
                title: "自动检查并安装更新",
                subtitle: "后台静默检测并准备新版本安装包"
            )
            Spacer(minLength: 12)
            Toggle("自动检查并安装更新", isOn: $draft.autoUpdate)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .focusEffectDisabled()
        }
        .padding(.horizontal, Theme.groupedRowHorizontalPadding)
        .frame(minHeight: Theme.groupedRowHeight)
        .contentShape(Rectangle())
        .onTapGesture { draft.autoUpdate.toggle() }
    }

    private var softwareUpdateRow: some View {
        HStack(spacing: 14) {
            monochromeGlyph("arrow.down.circle")
            rowTitleStack(
                title: "软件更新",
                subtitle: updateStatusLine,
                subtitleColor: updateSubtitleColor
            )
            Spacer(minLength: 12)

            if updateCenter.isBusy {
                ProgressView()
                    .controlSize(.small)
                    .frame(width: 72, height: 28)
            } else if case .available = updateCenter.phase {
                Button(updateButtonTitle) { updateCenter.checkOrInstall() }
                    .buttonStyle(PrimaryButtonStyle(size: .small))
                    .focusEffectDisabled()
            } else {
                SubtleMicroFillButton(title: updateButtonTitle) {
                    updateCenter.checkOrInstall()
                }
            }
        }
        .padding(.horizontal, Theme.groupedRowHorizontalPadding)
        .frame(minHeight: Theme.groupedSubtitleRowHeight)
    }

    private var versionFootnote: some View {
        Text(versionFootnoteText)
            .font(Theme.ui(11))
            .foregroundStyle(Theme.tertiaryText)
            .monospacedDigit()
            .frame(maxWidth: .infinity, alignment: .center)
    }

    private var versionFootnoteText: String {
        if let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String, !build.isEmpty {
            return "Bandwagon \(currentVersionString) (\(build))"
        }
        return "Bandwagon \(currentVersionString)"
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
            .frame(width: 18)
            .accessibilityHidden(true)
    }

    private func rowTitleStack(
        title: String,
        subtitle: String,
        subtitleColor: Color = Theme.secondaryText
    ) -> some View {
        VStack(alignment: .leading, spacing: 2.5) {
            Text(title)
                .font(Theme.ui(13.5, weight: .medium))
                .foregroundStyle(.primary)
            Text(subtitle)
                .font(Theme.ui(12))
                .foregroundStyle(subtitleColor)
                .lineLimit(1)
        }
    }

    private func monochromeSubtitleRow<Trailing: View>(
        title: String,
        subtitle: String,
        icon: String,
        @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        HStack(spacing: 14) {
            monochromeGlyph(icon)
            rowTitleStack(title: title, subtitle: subtitle)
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

/// Borderless 7pt rounded-rectangle micro-fill button (`white.opacity(0.08)`, hover `0.13`,
/// zero harsh white capsule outline). Shared by `"登录"` and `"检查更新"`.
private struct SubtleMicroFillButton: View {
    let title: String
    let action: () -> Void

    @State private var hovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Theme.ui(12.5, weight: .medium))
                .foregroundStyle(.primary)
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(
                    hovered ? Theme.subtleButtonHover : Theme.subtleButtonFill,
                    in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
                )
                .contentShape(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .onHover { hovered = $0 }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hovered)
    }
}

/// Soft neutral 7pt segmented appearance picker aligned flush with trailing controls.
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
                let thumbShape = RoundedRectangle(cornerRadius: 5.5, style: .continuous)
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
                    .frame(height: 22)
                    .background {
                        if active {
                            thumbShape
                                .fill(Theme.segmentedSelected)
                                .shadow(color: Theme.controlShadow, radius: 1, y: 0.5)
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
            Theme.subtleButtonFill,
            in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
        )
    }
}

/// Borderless 7pt micro-fill dropdown for automatic refresh cadence.
/// Uses `.menuIndicator(.hidden)` to eliminate AppKit's duplicate trailing arrow
/// and keep the right edge strictly flush with the controls below.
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
                    .foregroundStyle(Theme.secondaryText)
            }
            .padding(.horizontal, 11)
            .frame(height: 28)
            .background(
                hovered ? Theme.subtleButtonHover : Theme.subtleButtonFill,
                in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
            )
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .focusEffectDisabled()
        .onHover { hovered = $0 }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hovered)
        .accessibilityLabel("自动刷新频率")
    }
}

/// Connection row in Settings with 12pt subtitle (`"未绑定 KiwiVM 账号"` when unconnected)
/// and borderless 7pt micro-fill `"登录"` action.
private struct ConnectionSummaryRow: View {
    let title: String
    let icon: String
    let isConnected: Bool
    let hasError: Bool
    let connectedSummary: String
    let disconnectedSubtitle: String
    let action: () -> Void

    @State private var hovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(Theme.secondaryText)
                    .frame(width: 18)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2.5) {
                    Text(title)
                        .font(Theme.ui(13.5, weight: .medium))
                        .foregroundStyle(.primary)

                    if isConnected {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(hasError ? Theme.danger : Theme.success)
                                .frame(width: 6, height: 6)
                            Text(connectedSummary)
                                .font(Theme.ui(12))
                                .foregroundStyle(Theme.secondaryText)
                                .lineLimit(1)
                        }
                    } else {
                        Text(disconnectedSubtitle)
                            .font(Theme.ui(12))
                            .foregroundStyle(Theme.secondaryText)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 12)

                if isConnected {
                    HStack(spacing: 5) {
                        Text("管理")
                            .font(Theme.ui(12.5, weight: .medium))
                            .foregroundStyle(Theme.secondaryText)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.tertiaryText)
                    }
                } else {
                    Text("登录")
                        .font(Theme.ui(12.5, weight: .medium))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 12)
                        .frame(height: 28)
                        .background(
                            hovered ? Theme.subtleButtonHover : Theme.subtleButtonFill,
                            in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
                        )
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
        .accessibilityValue(isConnected ? "已连接，\(connectedSummary)" : disconnectedSubtitle)
    }
}
