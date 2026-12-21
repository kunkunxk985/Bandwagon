import AppKit
import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var bwhOpen = false
    @State private var xuiOpen = false
    @State private var advancedOpen = false
    @State private var disclosureReady = false
    @State private var draft = AppSettings()
    @State private var saved = false
    @State private var savedToken = UUID()
    @State private var saveFailed = false
    @State private var saving = false
    @AppStorage(MenuBarPreference.key) private var showMenuBar = true
    @ObservedObject private var updateCenter = AppUpdateCenter.shared

    private var isDirty: Bool { draft != model.settings }

    private var bandwagonSectionDirty: Bool {
        draft.bwhVeid != model.settings.bwhVeid
            || draft.bwhApiKey != model.settings.bwhApiKey
            || draft.bwhApiBase != model.settings.bwhApiBase
    }

    private var xuiSectionDirty: Bool {
        draft.xuiBaseUrl != model.settings.xuiBaseUrl
            || draft.xuiUsername != model.settings.xuiUsername
            || draft.xuiPassword != model.settings.xuiPassword
    }

    private var bandwagonInlineSaveEnabled: Bool {
        bandwagonSectionDirty
            || (!model.settings.bwhReady && (!draft.bwhVeid.isEmpty || !draft.bwhApiKey.isEmpty))
    }

    private var xuiInlineSaveEnabled: Bool {
        xuiSectionDirty
            || (!model.settings.xuiReady
                && (!draft.xuiBaseUrl.isEmpty || !draft.xuiUsername.isEmpty || !draft.xuiPassword.isEmpty))
    }

    private var hasTopBanner: Bool {
        model.error != nil
            || model.credentialAccessWarning != nil
            || saveFailed
            || saved
            || isDirty
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                PageHeader(title: "设置")

                if hasTopBanner {
                    VStack(alignment: .leading, spacing: 12) {
                        if let message = model.overview.bwh?.error {
                            inlineError(message)
                        }
                        if let message = model.overview.xui?.error {
                            inlineError(message)
                        }

                        if let warning = model.credentialAccessWarning {
                            inlineError(warning)
                        }

                        if saveFailed {
                            settingsSaveFailedBanner
                        } else if isDirty {
                            unsavedChangesBanner
                        } else if saved {
                            settingsSavedBanner
                        }
                    }
                    .padding(.top, 18)
                }

                blockHeading("连接")
                    .padding(.top, hasTopBanner ? Theme.groupedSectionSpacing : 18)
                connectionGroup

                blockHeading("偏好")
                    .padding(.top, Theme.groupedSectionSpacing)
                preferenceGroup

                advancedGroup
                    .padding(.top, Theme.groupedSectionSpacing)
            }
            .padding(.top, 4)
            .padding(.bottom, Theme.pagePadding)
            // Settings is a single reading column, centred in the detail
            // area like macOS System Settings instead of hugging the
            // leading edge with a void on the right. The column caps at
            // 640pt so rows stay scannable; on a narrow window the 28pt
            // page padding wins and the column shrinks to fit.
            .frame(maxWidth: Theme.settingsColumnWidth, alignment: .leading)
            .padding(.horizontal, Theme.pagePadding)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("设置")
        // ⌘S lives in the File menu now (Batch H); publish the save
        // action and its enabled state while this page is on screen.
        .focusedSceneValue(
            \.settingsSave,
            SettingsSaveCommand(isEnabled: isDirty && !saving, save: performSave)
        )
        .onAppear {
            draft = model.settings
            if !disclosureReady {
                bwhOpen = !model.settings.bwhReady
                xuiOpen = !model.settings.xuiReady
                disclosureReady = true
            }
        }
        .onChange(of: model.settings) { _, latest in
            guard !isDirty else { return }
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

    // MARK: - Grouped surfaces

    private var connectionGroup: some View {
        groupedSurface {
            settingsSection("Bandwagon",
                    icon: "server.rack",
                    tone: .connection,
                    isOpen: $bwhOpen,
                    configured: draft.bwhReady,
                    hint: bandwagonHint
            ) {
                ConnectionFields.bandwagon(
                    draft: $draft,
                    showApiKeyHint: false,
                    inlineSave: performSave,
                    saving: saving,
                    saveButtonTitle: "确认并连接",
                    inlineSaveEnabled: bandwagonInlineSaveEnabled
                )
            }

            groupedDivider

            settingsSection("3X-UI",
                icon: "rectangle.connected.to.line.below",
                tone: .clients,
                isOpen: $xuiOpen,
                configured: draft.xuiReady,
                hint: xuiHint
            ) {
                ConnectionFields.xui(
                    draft: $draft,
                    showCredentialHint: false,
                    inlineSave: performSave,
                    saving: saving,
                    saveButtonTitle: "确认并连接",
                    inlineSaveEnabled: xuiInlineSaveEnabled
                )
            }
        }
    }

    private var preferenceGroup: some View {
        groupedSurface {
            refreshRow
            groupedDivider
            appearanceRow
            groupedDivider
            menuBarRow
        }
    }

    private var advancedGroup: some View {
        groupedSurface {
            settingsSection("高级",
                icon: "slider.horizontal.3",
                tone: .advanced,
                isOpen: $advancedOpen,
                configured: true,
                hideStatusPill: true,
                insetExpandedContent: false
            ) {
                VStack(alignment: .leading, spacing: 0) {
                    groupedDivider
                    softwareUpdateRow
                    groupedDivider
                    autoUpdateRow
                }
            }
        }
    }

    private func groupedSurface<Content: View>(
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .compositingGroup()
        .clipShape(RoundedRectangle(cornerRadius: Theme.panelRadius, style: .continuous))
        // Material last: the clip above must not eat the panel shadow.
        .panelSurface()
    }

    private var groupedDivider: some View {
        CardDivider()
            .padding(.leading, Theme.groupedDividerLeading)
    }

    private func blockHeading(_ title: String) -> some View {
        Text(title)
            .font(Theme.ui(12, weight: .semibold))
            .foregroundStyle(Theme.secondaryText)
            .textCase(.none)
            // Align with the grouped rows' content edge (the icon chips),
            // not the group surface's outer edge.
            .padding(.leading, Theme.groupedRowHorizontalPadding)
            .padding(.bottom, Theme.groupedHeadingSpacing)
    }

    // MARK: - Banners

    // All four settings notices are the shared StatusBanner (Batch G):
    // one wash, one border rule, no hand-rolled variants left here.
    private var unsavedChangesBanner: some View {
        StatusBanner(
            title: "有未保存的更改",
            icon: "pencil.circle.fill",
            tint: Theme.accent,
            trailingText: "⌘S"
        )
        .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
    }

    private var settingsSaveFailedBanner: some View {
        StatusBanner(
            title: "设置未能写入 settings.json",
            message: "请检查 ~/Library/Application Support/Bandwagon/ 权限后重试",
            icon: "exclamationmark.triangle.fill",
            tint: Theme.pillWarningText
        )
        .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
    }

    private var settingsSavedBanner: some View {
        StatusBanner(
            title: "已保存",
            icon: "checkmark.circle.fill",
            tint: Theme.pillSuccessText
        )
        .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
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
                // Four seconds, not 1.8: a confirmation the user has to
                // catch in under two seconds is a time-boxed element
                // (Batch G, L13). The token stops an earlier save's
                // timer from hiding a later save's banner early.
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

    // MARK: - Disclosure sections

    private func settingsSection<Content: View>(
        _ title: String,
        icon: String,
        tone: Theme.IconTone,
        isOpen: Binding<Bool>,
        configured: Bool,
        hint: String? = nil,
        hideStatusPill: Bool = false,
        insetExpandedContent: Bool = true,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsSectionHeader(
                title: title,
                icon: icon,
                tone: tone,
                isOpen: isOpen,
                configured: configured,
                hint: hint,
                hideStatusPill: hideStatusPill
            )

            VStack(alignment: .leading, spacing: 0) {
                if insetExpandedContent {
                    content()
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .insetSurface()
                        .padding(.horizontal, 12)
                        .padding(.top, 12)
                        .padding(.bottom, 12)
                } else {
                    content()
                }
            }
            .frame(maxHeight: isOpen.wrappedValue ? .infinity : 0, alignment: .top)
            .clipped()
            .opacity(isOpen.wrappedValue ? 1 : 0)
            .allowsHitTesting(isOpen.wrappedValue)
            .accessibilityHidden(!isOpen.wrappedValue)
        }
    }

    // MARK: - Preference rows

    private var refreshRow: some View {
        settingsRow(
            title: "自动刷新",
            icon: "arrow.triangle.2.circlepath",
            tone: .automation
        ) {
            Picker("自动刷新", selection: $draft.refreshSeconds) {
                ForEach(AppSettings.refreshChoices, id: \.self) { seconds in
                    Text(refreshLabel(seconds)).tag(seconds)
                }
            }
            .labelsHidden()
            .frame(width: 148, height: Theme.controlHeight)
        }
    }

    private var appearanceRow: some View {
        settingsRow(
            title: "外观",
            icon: "circle.lefthalf.filled",
            tone: .appearance
        ) {
            Picker("模式", selection: appearanceSelection) {
                Image(systemName: "sun.max")
                    .accessibilityLabel("浅色")
                    .tag(AppearanceMode.light)
                Image(systemName: "moon")
                    .accessibilityLabel("深色")
                    .tag(AppearanceMode.dark)
                Image(systemName: "display")
                    .accessibilityLabel("跟随系统")
                    .tag(AppearanceMode.system)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 148, height: Theme.controlHeight)
        }
    }

    /// The segmented control writes through to the live settings so the window
    /// updates before the file write finishes, without marking credentials dirty.
    private var appearanceSelection: Binding<AppearanceMode> {
        Binding(
            get: { draft.appearance },
            set: { newValue in
                draft.appearance = newValue
                model.setAppearance(newValue)
            }
        )
    }

    private var menuBarRow: some View {
        toggleRow(
            title: "菜单栏",
            icon: "menubar.rectangle",
            tone: .menuBar,
            accessibilityTitle: "在菜单栏显示",
            isOn: $showMenuBar
        )
    }

    private var softwareUpdateRow: some View {
        HStack(spacing: 12) {
            IconChip(systemName: "arrow.down.circle", tone: .update)

            VStack(alignment: .leading, spacing: 2) {
                Text("软件更新")
                    .font(Theme.ui(14, weight: .medium))
                if let updateSubtitle {
                    Text(updateSubtitle)
                        .font(Theme.ui(12))
                        .foregroundStyle(updateSubtitleColor)
                        .lineLimit(2)
                }
            }

            Spacer(minLength: 12)

            if updateCenter.isBusy {
                ProgressView()
                    .controlSize(.small)
                    .frame(width: Theme.ButtonSize.medium.minWidth, height: Theme.controlHeight)
            } else if case .available = updateCenter.phase {
                Button(updatePrimaryTitle, action: { updateCenter.checkOrInstall() })
                    .buttonStyle(PrimaryButtonStyle())
            } else {
                Button(updatePrimaryTitle, action: { updateCenter.checkOrInstall() })
                    .buttonStyle(SecondaryButtonStyle())
            }
        }
        .padding(.horizontal, Theme.groupedRowHorizontalPadding)
        .frame(
            minHeight: updateSubtitle == nil
                ? Theme.groupedRowHeight
                : Theme.groupedSubtitleRowHeight
        )
    }

    private var autoUpdateRow: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("自动检查并安装更新")
                    .font(Theme.ui(14, weight: .medium))
                Text("启动后自动检查，发现新版本直接下载安装并重启。")
                    .font(Theme.ui(12))
                    .foregroundStyle(Theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 12)

            Toggle("自动检查并安装更新", isOn: $draft.autoUpdate)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.regular)
                .frame(height: Theme.controlHeight)
        }
        .padding(.leading, Theme.groupedDividerLeading)
        .padding(.trailing, Theme.groupedRowHorizontalPadding)
        .frame(minHeight: Theme.groupedSubtitleRowHeight)
        .contentShape(Rectangle())
        .onTapGesture { draft.autoUpdate.toggle() }
    }

    private func settingsRow<Trailing: View>(
        title: String,
        icon: String,
        tone: Theme.IconTone,
        @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        HStack(spacing: 12) {
            IconChip(systemName: icon, tone: tone)

            Text(title)
                .font(Theme.ui(14, weight: .medium))

            Spacer(minLength: 12)

            trailing()
        }
        .padding(.horizontal, Theme.groupedRowHorizontalPadding)
        .frame(minHeight: Theme.groupedRowHeight)
    }

    private func toggleRow(
        title: String,
        icon: String,
        tone: Theme.IconTone,
        accessibilityTitle: String,
        isOn: Binding<Bool>
    ) -> some View {
        HStack(spacing: 12) {
            IconChip(systemName: icon, tone: tone)

            Text(title)
                .font(Theme.ui(14, weight: .medium))

            Spacer(minLength: 12)

            Toggle(accessibilityTitle, isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.regular)
                .frame(height: Theme.controlHeight)
        }
        .padding(.horizontal, Theme.groupedRowHorizontalPadding)
        .frame(minHeight: Theme.groupedRowHeight)
        .contentShape(Rectangle())
        .onTapGesture { isOn.wrappedValue.toggle() }
    }

    /// The newest version found, shown while it waits to install and while
    /// it downloads and installs, so an automatic install never happens
    /// without naming the version first.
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

    private var updatePrimaryTitle: String {
        switch updateCenter.phase {
        case .available:
            return "安装更新并重启"
        case .checking:
            return "正在检查…"
        case .downloading:
            return "正在下载…"
        case .installing:
            return "正在安装…"
        case .idle, .upToDate, .failed:
            return "检查更新"
        }
    }

    /// Result copy that is not already on the button. Idle stays title + 检查更新.
    private var updateStatusText: String? {
        switch updateCenter.phase {
        case .idle, .checking, .downloading, .installing, .available:
            return nil
        case .upToDate:
            return "已是最新版本。"
        case .failed(let message):
            return message
        }
    }

    private var updateSubtitle: String? {
        if let version = foundUpdateVersion {
            return "新版本 \(version)"
        }
        return updateStatusText
    }

    private var updateSubtitleColor: Color {
        if foundUpdateVersion != nil {
            return Theme.pillAccentText
        }
        switch updateCenter.phase {
        case .upToDate:
            return Theme.pillSuccessText
        case .available, .downloading, .installing:
            return Theme.pillAccentText
        case .failed:
            return Theme.pillWarningText
        default:
            return Theme.secondaryText
        }
    }

    /// Last four characters of the VEID, so a configured account is recognisable
    /// while the section stays collapsed.
    private var bandwagonHint: String? {
        let veid = draft.bwhVeid.trimmingCharacters(in: .whitespacesAndNewlines)
        guard draft.bwhReady, veid.count >= 4 else { return nil }
        return "VEID ···\(veid.suffix(4))"
    }

    private var xuiHint: String? {
        let user = draft.xuiUsername.trimmingCharacters(in: .whitespacesAndNewlines)
        guard draft.xuiReady, user.count >= 4 else { return nil }
        return "···\(user.suffix(4))"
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

    private func inlineError(_ message: String) -> some View {
        StatusBanner(
            title: message,
            icon: "exclamationmark.triangle.fill",
            tint: Theme.pillWarningText
        )
    }
}

/// Collapsible grouped row. The whole 52pt row answers the pointer with
/// the shared hover/pressed wash; the icon is a family-coloured chip.
private struct SettingsSectionHeader: View {
    var title: String
    var icon: String
    var tone: Theme.IconTone
    @Binding var isOpen: Bool
    var configured: Bool
    var hint: String? = nil
    var hideStatusPill: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button {
            withAnimation(
                reduceMotion
                    ? nil
                    : .interactiveSpring(response: 0.32, dampingFraction: 0.92)
            ) {
                isOpen.toggle()
            }
        } label: {
            HStack(spacing: 12) {
                IconChip(systemName: icon, tone: tone)

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(Theme.ui(14, weight: .medium))
                        .foregroundStyle(.primary)
                    if !isOpen, let hint {
                        Text(hint)
                            .font(Theme.ui(11.5))
                            .foregroundStyle(Theme.secondaryText)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 12)

                if !hideStatusPill {
                    StatusPill(
                        title: configured ? "已配置" : "未配置",
                        tone: configured ? .success : .neutral
                    )
                }

                Image(systemName: "chevron.down")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.tertiaryText)
                    .rotationEffect(.degrees(isOpen ? 180 : 0))
                    .animation(
                        reduceMotion ? nil : .easeInOut(duration: 0.2),
                        value: isOpen
                    )
            }
            .padding(.horizontal, Theme.groupedRowHorizontalPadding)
            .frame(minHeight: Theme.groupedRowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(
            HoverWashButtonStyle(
                horizontalInset: 0,
                verticalInset: 0,
                cornerRadius: 0
            )
        )
        // SwiftUI has no expanded-state trait for a hand-rolled
        // disclosure row, so the open state rides in the value:
        // VoiceOver reads the title, then 已展开 / 已折叠.
        .accessibilityValue(isOpen ? "已展开" : "已折叠")
    }
}
