import SwiftUI

/// Centered native macOS Modal Sheet for Bandwagon connection & account management.
///
/// - When unconnected (or switching accounts): defaults to official account
///   email + password direct login via pre-warmed ephemeral `WKWebView`, with
///   inline 2FA/CAPTCHA expansion and bottom-left `"手动输入 API"` fallback.
/// - When already connected: presents a clean connected management state
///   (live connectivity test, switch account, or disconnect) without dumping
///   an empty disabled login form in front of the user.
struct BandwagonConnectionSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss

    @StateObject private var webAuth = BandwagonWebAuthCoordinator()

    @State private var switchingAccount = false
    @State private var email = ""
    @State private var password = ""
    @State private var manualExpanded = false
    @State private var apiBaseExpanded = false

    @State private var manualVeid = ""
    @State private var manualApiKey = ""
    @State private var manualApiBase = "https://api.64clouds.com/v1"

    @State private var feedback: SheetVerificationFeedback = .idle
    @State private var working = false

    private var isConnected: Bool { model.settings.bwhReady }
    private var showsCredentialForm: Bool { !isConnected || switchingAccount }

    private var primaryButtonTitle: String {
        manualExpanded ? "验证并连接" : "登录"
    }

    private var primaryEnabled: Bool {
        guard !working else { return false }
        if manualExpanded {
            return !manualVeid.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && !manualApiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        return !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !password.isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            ModalSheetHeader(
                title: showsCredentialForm ? "连接 Bandwagon" : "管理 Bandwagon",
                disabled: working,
                onClose: closeSheet
            )

            if !showsCredentialForm {
                connectedManagementSection
            } else {
                if !manualExpanded {
                    directLoginSection
                } else {
                    manualApiSection
                }

                if feedback != .idle {
                    SheetInlineFeedbackView(feedback: feedback)
                        .transition(.opacity)
                }

                credentialFooterActions
            }
        }
        .padding(24)
        .frame(width: Theme.connectionSheetWidth)
        .presentationBackground(Theme.surface)
        .animation(
            reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.88),
            value: manualExpanded
        )
        .animation(
            reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.88),
            value: switchingAccount
        )
        .animation(
            reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.88),
            value: isShowingVerification
        )
        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: feedback)
        .onAppear {
            manualVeid = model.settings.bwhVeid
            manualApiKey = model.settings.bwhApiKey
            manualApiBase = model.settings.bwhApiBase.isEmpty
                ? "https://api.64clouds.com/v1"
                : model.settings.bwhApiBase
            if !isConnected {
                webAuth.prewarm()
            }
        }
        .onDisappear {
            password = ""
            webAuth.destroySession()
        }
        .onChange(of: webAuth.phase) { _, newPhase in
            handleWebAuthPhase(newPhase)
        }
    }

    private var isShowingVerification: Bool {
        if case .verificationRequired = webAuth.phase { return true }
        return false
    }

    // MARK: - Connected Overview

    private var connectedManagementSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Circle()
                    .fill(model.overview.bwh?.error == nil ? Theme.success : Theme.danger)
                    .frame(width: 8, height: 8)
                VStack(alignment: .leading, spacing: 2) {
                    Text(SettingsMasking.bandwagonSummary(settings: model.settings, bwh: model.overview.bwh))
                        .font(Theme.ui(14, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text(model.overview.bwh?.error ?? "已通过本机钥匙串加密连接")
                        .font(Theme.ui(12))
                        .foregroundStyle(model.overview.bwh?.error == nil ? Theme.secondaryText : Theme.pillDangerText)
                        .lineLimit(2)
                }
                Spacer(minLength: 8)
            }
            .padding(14)
            .background(Theme.sheetFieldFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Theme.border, lineWidth: 1)
            )

            if feedback != .idle {
                SheetInlineFeedbackView(feedback: feedback)
                    .transition(.opacity)
            }

            HStack(spacing: 12) {
                Button("切换账号") {
                    feedback = .idle
                    manualExpanded = false
                    switchingAccount = true
                    webAuth.prewarm()
                }
                .buttonStyle(TextActionButtonStyle(color: Theme.secondaryText))
                .focusEffectDisabled()
                .disabled(working)

                Button("断开") {
                    Task { await disconnectService() }
                }
                .buttonStyle(TextActionButtonStyle(color: Theme.pillDangerText))
                .focusEffectDisabled()
                .disabled(working)

                Spacer()

                Button("重连测试") {
                    Task {
                        await verifyAndPersist(
                            veid: model.settings.bwhVeid,
                            apiKey: model.settings.bwhApiKey,
                            apiBase: model.settings.bwhApiBase,
                            closeOnPass: false
                        )
                    }
                }
                .buttonStyle(SecondaryButtonStyle(size: .medium))
                .focusEffectDisabled()
                .disabled(working)

                Button("完成", action: closeSheet)
                    .buttonStyle(PrimaryButtonStyle(size: .medium))
                    .focusEffectDisabled()
                    .keyboardShortcut(.defaultAction)
                    .disabled(working)
            }
        }
    }

    // MARK: - Credential Forms

    private var directLoginSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            FlatSheetField(
                label: "邮箱",
                placeholder: "请输入邮箱",
                text: $email
            )

            FlatSheetField(
                label: "密码",
                placeholder: "请输入密码",
                text: $password,
                isSecure: true
            )

            if case .verificationRequired(let hint) = webAuth.phase {
                VStack(alignment: .leading, spacing: 8) {
                    Text(hint)
                        .font(Theme.ui(12))
                        .foregroundStyle(Theme.pillWarningText)
                        .fixedSize(horizontal: false, vertical: true)

                    BandwagonInlineVerificationWebView(webView: webAuth.webView)
                        .frame(height: 248)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(Theme.border, lineWidth: 1)
                        )
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private var manualApiSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            FlatSheetField(
                label: "VEID",
                placeholder: "请输入 KiwiVM VEID",
                text: $manualVeid
            )

            FlatSheetField(
                label: "API Key",
                placeholder: "请输入 private_ 开头密钥",
                text: $manualApiKey,
                isSecure: true
            )

            VStack(alignment: .leading, spacing: 8) {
                Button {
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) {
                        apiBaseExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text("API 地址与镜像参数")
                            .font(Theme.ui(12))
                        Image(systemName: apiBaseExpanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 9.5, weight: .semibold))
                    }
                    .foregroundStyle(Theme.tertiaryText)
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()

                if apiBaseExpanded {
                    FlatSheetField(
                        label: "API 地址",
                        placeholder: "https://api.64clouds.com/v1",
                        text: $manualApiBase
                    )
                    .transition(.opacity)
                }
            }
        }
    }

    private var credentialFooterActions: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button {
                feedback = .idle
                manualExpanded.toggle()
            } label: {
                HStack(spacing: 5) {
                    Text(manualExpanded ? "改用账号邮箱直连" : "手动输入 API")
                        .font(Theme.ui(12.5, weight: .medium))
                    Image(systemName: manualExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                }
                .foregroundStyle(Theme.secondaryText)
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .disabled(working)

            HStack(spacing: 10) {
                Spacer()

                Button("取消") {
                    if isConnected && switchingAccount {
                        password = ""
                        feedback = .idle
                        switchingAccount = false
                    } else {
                        closeSheet()
                    }
                }
                .buttonStyle(SecondaryButtonStyle(size: .medium))
                .focusEffectDisabled()
                .keyboardShortcut(.cancelAction)
                .disabled(working)

                Button(primaryButtonTitle, action: submitPrimary)
                    .buttonStyle(PrimaryButtonStyle(size: .medium))
                    .focusEffectDisabled()
                    .keyboardShortcut(.defaultAction)
                    .disabled(!primaryEnabled)
            }
        }
        .padding(.top, 2)
    }

    // MARK: - Actions

    private func submitPrimary() {
        guard !working else { return }
        if manualExpanded {
            let cleanVeid = manualVeid.trimmingCharacters(in: .whitespacesAndNewlines)
            let cleanKey = manualApiKey.trimmingCharacters(in: .whitespacesAndNewlines)
            let cleanBase = manualApiBase.trimmingCharacters(in: .whitespacesAndNewlines)
            Task {
                await verifyAndPersist(
                    veid: cleanVeid,
                    apiKey: cleanKey,
                    apiBase: cleanBase.isEmpty ? "https://api.64clouds.com/v1" : cleanBase,
                    closeOnPass: true
                )
            }
        } else {
            working = true
            feedback = .running("正在登录搬瓦工官网…")
            webAuth.startLogin(email: email, password: &password)
        }
    }

    private func handleWebAuthPhase(_ phase: BandwagonWebAuthCoordinator.Phase) {
        switch phase {
        case .idle:
            break
        case .authenticating(let step):
            working = true
            feedback = .running(step)
        case .verificationRequired:
            working = false
            feedback = .idle
        case .extracted(let veid, let apiKey):
            password = ""
            Task {
                await verifyAndPersist(
                    veid: veid,
                    apiKey: apiKey,
                    apiBase: manualApiBase.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ? "https://api.64clouds.com/v1"
                        : manualApiBase.trimmingCharacters(in: .whitespacesAndNewlines),
                    closeOnPass: true
                )
            }
        case .failed(let reason):
            password = ""
            working = false
            feedback = .failed(reason)
        }
    }

    private func verifyAndPersist(
        veid: String,
        apiKey: String,
        apiBase: String,
        closeOnPass: Bool
    ) async {
        working = true
        feedback = .running("正在验证 API 连通性…")
        var candidate = model.settings
        candidate.bwhVeid = veid
        candidate.bwhApiKey = apiKey
        candidate.bwhApiBase = apiBase
        candidate.xuiApiToken = ""
        candidate.xuiTwoFactor = ""

        let started = ContinuousClock.now
        do {
            _ = try await BWHClient.fetch(candidate)
            let elapsed = ContinuousClock.now - started
            let ms = max(1, Int(elapsed.components.seconds * 1000 + elapsed.components.attoseconds / 1_000_000_000_000_000))
            let didSave = await model.saveSettings(candidate)
            working = false
            guard didSave else {
                feedback = .failed("凭证无法写入本机钥匙串或配置文件，请检查目录权限。")
                return
            }
            password = ""
            webAuth.destroySession()
            feedback = .passed(milliseconds: ms)
            if closeOnPass {
                try? await Task.sleep(for: .milliseconds(420))
                dismiss()
            }
        } catch {
            working = false
            feedback = .failed(BWHError.safeMessage(error))
        }
    }

    private func disconnectService() async {
        guard !working else { return }
        working = true
        feedback = .running("正在清除本机凭证…")
        var cleared = model.settings
        cleared.bwhVeid = ""
        cleared.bwhApiKey = ""
        cleared.xuiApiToken = ""
        cleared.xuiTwoFactor = ""
        let didSave = await model.saveSettings(cleared)
        working = false
        if didSave {
            password = ""
            manualVeid = ""
            manualApiKey = ""
            webAuth.destroySession()
            dismiss()
        } else {
            feedback = .failed("断开失败，无法更新本机设置文件。")
        }
    }

    private func closeSheet() {
        password = ""
        webAuth.destroySession()
        dismiss()
    }
}
