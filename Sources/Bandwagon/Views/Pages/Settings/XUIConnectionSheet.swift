import SwiftUI

/// Centered native macOS Modal Sheet for 3X-UI panel connection & management.
///
/// Flat un-nested fields (`面板地址`, `用户名`, `密码`), inline live connectivity
/// verification with latency readout, in-sheet reconnect/disconnect controls,
/// and right-aligned compact macOS action buttons.
struct XUIConnectionSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss

    @State private var baseUrl = ""
    @State private var username = ""
    @State private var password = ""
    @State private var feedback: SheetVerificationFeedback = .idle
    @State private var working = false

    private var isConnected: Bool { model.settings.xuiReady }

    private var primaryEnabled: Bool {
        !working
            && !baseUrl.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !password.isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            ModalSheetHeader(
                title: isConnected ? "管理 3X-UI" : "连接 3X-UI",
                disabled: working,
                onClose: { dismiss() }
            )

            if isConnected {
                connectedStatusBar
            }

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
                    placeholder: "••••••••",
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

                Button("取消") { dismiss() }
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
        .padding(24)
        .frame(width: Theme.connectionSheetWidth)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: feedback)
        .onAppear {
            baseUrl = model.settings.xuiBaseUrl
            username = model.settings.xuiUsername
            password = model.settings.xuiPassword
        }
    }

    private var connectedStatusBar: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(model.overview.xui?.error == nil ? Theme.success : Theme.danger)
                .frame(width: 7, height: 7)
            Text(SettingsMasking.xuiSummary(settings: model.settings))
                .font(Theme.ui(12.5, weight: .medium))
                .foregroundStyle(.primary)
                .lineLimit(1)

            Spacer(minLength: 8)

            Button("重连测试") {
                Task { await runVerification(closeOnPass: false) }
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
        }
        .padding(.horizontal, 12)
        .frame(height: 36)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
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
