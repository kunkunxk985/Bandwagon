import SwiftUI

/// Centered native macOS Modal Sheet for 3X-UI panel connection & management.
struct XUIConnectionSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss

    @State private var editingCredentials = false
    @State private var baseUrl = ""
    @State private var username = ""
    @State private var password = ""
    @State private var feedback: SheetVerificationFeedback = .idle
    @State private var working = false

    private var isConnected: Bool { model.settings.xuiReady }
    private var showsCredentialForm: Bool { !isConnected || editingCredentials }

    private var primaryEnabled: Bool {
        !working
            && !baseUrl.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !password.isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            ModalSheetHeader(
                title: showsCredentialForm ? "连接 3X-UI" : "管理 3X-UI",
                disabled: working,
                onClose: { dismiss() }
            )

            if !showsCredentialForm {
                connectedManagementSection
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    FlatSheetField(
                        label: "面板地址",
                        placeholder: "https://panel.example.com:2053",
                        text: $baseUrl
                    )

                    FlatSheetField(
                        label: "用户名",
                        placeholder: "请输入面板用户名",
                        text: $username
                    )

                    FlatSheetField(
                        label: "密码",
                        placeholder: "请输入面板密码",
                        text: $password,
                        isSecure: true
                    )
                }

                if feedback != .idle {
                    SheetInlineFeedbackView(feedback: feedback)
                        .transition(.opacity)
                }

                HStack(spacing: 10) {
                    Spacer()

                    Button("取消") {
                        if isConnected && editingCredentials {
                            feedback = .idle
                            editingCredentials = false
                        } else {
                            dismiss()
                        }
                    }
                    .buttonStyle(SecondaryButtonStyle(size: .medium))
                    .focusEffectDisabled()
                    .keyboardShortcut(.cancelAction)
                    .disabled(working)

                    Button("验证并连接", action: verifyAndConnect)
                        .buttonStyle(PrimaryButtonStyle(size: .medium))
                        .focusEffectDisabled()
                        .keyboardShortcut(.defaultAction)
                        .disabled(!primaryEnabled)
                }
                .padding(.top, 2)
            }
        }
        .padding(24)
        .frame(width: Theme.connectionSheetWidth)
        .presentationBackground(Theme.surface)
        .animation(
            reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.88),
            value: editingCredentials
        )
        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: feedback)
        .onAppear {
            baseUrl = model.settings.xuiBaseUrl
            username = model.settings.xuiUsername
            password = model.settings.xuiPassword
        }
    }

    private var connectedManagementSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Circle()
                    .fill(model.overview.xui?.error == nil ? Theme.success : Theme.danger)
                    .frame(width: 8, height: 8)
                VStack(alignment: .leading, spacing: 2) {
                    Text(SettingsMasking.xuiSummary(settings: model.settings))
                        .font(Theme.ui(14, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text(model.overview.xui?.error ?? "HTTPS 安全传输 · 凭证加密存储")
                        .font(Theme.ui(12))
                        .foregroundStyle(model.overview.xui?.error == nil ? Theme.secondaryText : Theme.pillDangerText)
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
                Button("修改地址或账号") {
                    feedback = .idle
                    editingCredentials = true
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
                    Task { await runVerification(closeOnPass: false) }
                }
                .buttonStyle(SecondaryButtonStyle(size: .medium))
                .focusEffectDisabled()
                .disabled(working)

                Button("完成") { dismiss() }
                    .buttonStyle(PrimaryButtonStyle(size: .medium))
                    .focusEffectDisabled()
                    .keyboardShortcut(.defaultAction)
                    .disabled(working)
            }
        }
    }

    private func verifyAndConnect() {
        Task { await runVerification(closeOnPass: true) }
    }

    private func runVerification(closeOnPass: Bool) async {
        guard !working else { return }
        working = true
        feedback = .running("正在验证面板连通性…")

        var candidate = model.settings
        candidate.xuiBaseUrl = baseUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        candidate.xuiUsername = username.trimmingCharacters(in: .whitespacesAndNewlines)
        candidate.xuiPassword = password
        candidate.xuiApiToken = ""
        candidate.xuiTwoFactor = ""

        let started = ContinuousClock.now
        do {
            _ = try await XUIClient.fetch(candidate)
            let elapsed = ContinuousClock.now - started
            let ms = max(1, Int(elapsed.components.seconds * 1000 + elapsed.components.attoseconds / 1_000_000_000_000_000))
            let didSave = await model.saveSettings(candidate)
            working = false
            guard didSave else {
                feedback = .failed("无法写入本机设置文件，请检查目录权限。")
                return
            }
            feedback = .passed(milliseconds: ms)
            if closeOnPass {
                try? await Task.sleep(for: .milliseconds(420))
                dismiss()
            }
        } catch {
            working = false
            feedback = .failed(XUIError.safeMessage(error))
        }
    }

    private func disconnectService() async {
        guard !working else { return }
        working = true
        feedback = .running("正在清除本机连接…")
        var cleared = model.settings
        cleared.xuiBaseUrl = ""
        cleared.xuiUsername = ""
        cleared.xuiPassword = ""
        cleared.xuiApiToken = ""
        cleared.xuiTwoFactor = ""
        let didSave = await model.saveSettings(cleared)
        working = false
        if didSave {
            baseUrl = ""
            username = ""
            password = ""
            dismiss()
        } else {
            feedback = .failed("断开失败，无法更新本机设置文件。")
        }
    }
}
