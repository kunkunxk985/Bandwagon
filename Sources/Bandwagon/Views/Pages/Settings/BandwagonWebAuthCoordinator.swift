import Combine
import Foundation
import SwiftUI
import WebKit

/// Ephemeral, non-persistent background `WKWebView` coordinator that signs into
/// BandwagonHost's official Client Area, steps into KiwiVM `?mode=api`, and
/// extracts `(VEID, api_key)` without ever persisting account passwords or cookies.
///
/// If 2FA or human verification (Turnstile / reCAPTCHA / image captcha) appears,
/// publishes `.verificationRequired` so the Modal Sheet smoothly expands the live
/// web verification area in-place.
@MainActor
final class BandwagonWebAuthCoordinator: NSObject, ObservableObject, WKNavigationDelegate {
    enum Phase: Equatable {
        case idle
        case authenticating(String)
        case verificationRequired(String)
        case extracted(veid: String, apiKey: String)
        case failed(String)
    }

    @Published private(set) var phase: Phase = .idle

    let webView: WKWebView
    private let dataStore: WKWebsiteDataStore

    private let loginMirrors: [URL] = [
        URL(string: "https://bwh81.net/clientarea.php")!,
        URL(string: "https://bwh89.net/clientarea.php")!,
        URL(string: "https://bandwagonhost.com/clientarea.php")!,
    ]

    private var mirrorIndex = 0
    private var prewarmed = false
    private var activeAttempt = false
    private var submittedCredentials = false
    private var clickedShowKey = false
    private var pendingEmail: String?
    private var pendingPassword: String?
    private var timeoutTask: Task<Void, Never>?

    override init() {
        let store = WKWebsiteDataStore.nonPersistent()
        let config = WKWebViewConfiguration()
        config.websiteDataStore = store
        config.preferences.javaScriptCanOpenWindowsAutomatically = true
        self.dataStore = store
        self.webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 420, height: 280), configuration: config)
        super.init()
        self.webView.navigationDelegate = self
    }

    /// Pre-warms the hidden non-persistent `WKWebView` against the official login
    /// page when the sheet opens so TLS + Cloudflare handshake finish ahead of time.
    func prewarm() {
        guard !prewarmed else { return }
        prewarmed = true
        mirrorIndex = 0
        webView.load(URLRequest(url: loginMirrors[0], timeoutInterval: 20))
    }

    /// Starts automated sign-in and credential extraction, wiping `password`
    /// from the caller's state as soon as it is staged for form submission.
    func startLogin(email: String, password: inout String) {
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let secret = password
        // Wipe caller buffer immediately so plain password does not linger in view state.
        password = ""

        guard !trimmedEmail.isEmpty, !secret.isEmpty else {
            phase = .failed("请输入搬瓦工注册邮箱与密码。")
            return
        }

        timeoutTask?.cancel()
        activeAttempt = true
        submittedCredentials = false
        clickedShowKey = false
        pendingEmail = trimmedEmail
        pendingPassword = secret
        phase = .authenticating("正在连接搬瓦工安全登录页…")

        timeoutTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(45))
            guard !Task.isCancelled, let self, self.activeAttempt else { return }
            if case .verificationRequired = self.phase { return }
            self.wipeTransientSecrets()
            self.activeAttempt = false
            self.phase = .failed("官网登录响应超时，请检查网络或展开左下角「手动输入 API」。")
        }

        if webView.url == nil || webView.isLoading {
            if webView.url == nil {
                prewarmed = true
                webView.load(URLRequest(url: loginMirrors[mirrorIndex], timeoutInterval: 20))
            }
        } else {
            Task { await advanceAutomation() }
        }
    }

    /// Immediately zeroes any in-memory password and wipes all non-persistent
    /// WebKit cookies, storage, and DOM contents.
    func destroySession() {
        timeoutTask?.cancel()
        timeoutTask = nil
        wipeTransientSecrets()
        activeAttempt = false
        submittedCredentials = false
        clickedShowKey = false
        prewarmed = false
        webView.stopLoading()
        webView.loadHTMLString("", baseURL: nil)
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        dataStore.removeData(ofTypes: types, modifiedSince: .distantPast) {}
    }

    private func wipeTransientSecrets() {
        if var secret = pendingPassword {
            secret.removeAll(keepingCapacity: false)
        }
        pendingPassword = nil
        pendingEmail = nil
    }

    // MARK: - WKNavigationDelegate

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void
    ) {
        // Intercept `target="_blank"` KiwiVM SSO links so they open inside this same ephemeral view.
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
            webView.load(URLRequest(url: url))
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard activeAttempt else { return }
        Task { await advanceAutomation() }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        handleNavigationFailure(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        handleNavigationFailure(error)
    }

    private func handleNavigationFailure(_ error: Error) {
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain, nsError.code == NSURLErrorCancelled {
            return
        }
        if mirrorIndex + 1 < loginMirrors.count, !submittedCredentials {
            mirrorIndex += 1
            webView.load(URLRequest(url: loginMirrors[mirrorIndex], timeoutInterval: 20))
            return
        }
        guard activeAttempt else { return }
        wipeTransientSecrets()
        activeAttempt = false
        timeoutTask?.cancel()
        phase = .failed("无法连接搬瓦工官网，请检查网络代理或改用左下角「手动输入 API」。")
    }

    // MARK: - DOM State Machine

    private func advanceAutomation() async {
        guard activeAttempt else { return }
        let currentURL = webView.url?.absoluteString ?? ""
        let host = webView.url?.host?.lowercased() ?? ""

        // Branch 1: Inside KiwiVM panel (`kiwivm.64clouds.com` or `/kiwi`)
        if host.contains("64clouds.com") || currentURL.contains("kiwivm") {
            await extractFromKiwiVM(currentURL: currentURL)
            return
        }

        // Branch 2: BandwagonHost WHMCS Client Area
        await advanceClientArea(currentURL: currentURL)
    }

    private func advanceClientArea(currentURL: String) async {
        let inspectScript = """
        const text = (document.body ? document.body.innerText : '') || '';
        const html = (document.documentElement ? document.documentElement.innerHTML : '') || '';
        const hasTurnstile = !!document.querySelector('.cf-turnstile, iframe[src*="challenges.cloudflare.com"], #challenge-running');
        const hasRecaptcha = !!document.querySelector('.g-recaptcha, iframe[src*="recaptcha"], iframe[src*="hcaptcha"]');
        const hasImageCaptcha = !!document.querySelector('img[src*="verifyimage"], input[name="code"]');
        const hasTwoFactor = !!document.querySelector('input[name="key"], input[name="twofa"], input[name="totp"]')
            || /Two-Factor|Second Factor|两步验证/i.test(text);
        const hasLoginForm = !!document.querySelector('input[name="username"], input[type="email"]')
            && !!document.querySelector('input[name="password"]');
        const hasLoginError = !!document.querySelector('.alert-danger, .errorbox')
            && /incorrect|invalid|failed|错误|不正确/i.test(text);
        const isLoggedIn = !!document.querySelector('a[href*="logout.php"]')
            || /My Services|Active Products/i.test(text);

        let kiwiHref = '';
        const kiwiLink = document.querySelector('a[href*="kiwivm"], form[action*="kiwivm"]');
        if (kiwiLink) {
            if (kiwiLink.tagName === 'FORM') {
                kiwiLink.submit();
                kiwiHref = '__SUBMITTED__';
            } else {
                kiwiHref = kiwiLink.href || '';
            }
        }
        let detailsHref = '';
        if (!kiwiHref) {
            const detail = document.querySelector('a[href*="clientarea.php?action=productdetails&id="]');
            if (detail) detailsHref = detail.href || '';
        }
        return {
            hasTurnstile, hasRecaptcha, hasImageCaptcha, hasTwoFactor,
            hasLoginForm, hasLoginError, isLoggedIn, kiwiHref, detailsHref
        };
        """

        guard let raw = try? await webView.callAsyncJavaScript(
            inspectScript,
            arguments: [:],
            in: nil,
            contentWorld: .page
        ) as? [String: Any] else {
            return
        }

        let isLoggedIn = (raw["isLoggedIn"] as? Bool) == true
        let hasLoginError = (raw["hasLoginError"] as? Bool) == true
        let hasLoginForm = (raw["hasLoginForm"] as? Bool) == true
        let hasTwoFactor = (raw["hasTwoFactor"] as? Bool) == true
        let hasCaptcha = (raw["hasTurnstile"] as? Bool) == true
            || (raw["hasRecaptcha"] as? Bool) == true
            || (raw["hasImageCaptcha"] as? Bool) == true

        if isLoggedIn {
            // Destroy password in memory immediately once session is authenticated.
            wipeTransientSecrets()
            phase = .authenticating("已登录账号，正在进入 KiwiVM 提取 API 凭证…")

            let kiwiHref = (raw["kiwiHref"] as? String) ?? ""
            if kiwiHref == "__SUBMITTED__" {
                return
            }
            if !kiwiHref.isEmpty, let url = URL(string: kiwiHref) {
                webView.load(URLRequest(url: url))
                return
            }
            let detailsHref = (raw["detailsHref"] as? String) ?? ""
            if !detailsHref.isEmpty, !currentURL.contains("action=productdetails"), let url = URL(string: detailsHref) {
                webView.load(URLRequest(url: url))
                return
            }
            if !currentURL.contains("action=services"),
               let origin = webView.url.flatMap({ URL(string: "/", relativeTo: $0)?.absoluteURL }),
               let servicesURL = URL(string: "clientarea.php?action=services", relativeTo: origin)?.absoluteURL {
                webView.load(URLRequest(url: servicesURL))
                return
            }
            activeAttempt = false
            timeoutTask?.cancel()
            phase = .failed("该账号下未找到可用的 KiwiVM 主机服务，可改用左下角「手动输入 API」。")
            return
        }

        if submittedCredentials && hasLoginError && !hasCaptcha && !hasTwoFactor {
            wipeTransientSecrets()
            activeAttempt = false
            timeoutTask?.cancel()
            phase = .failed("邮箱或密码不正确，请核对后重试。")
            return
        }

        if hasTwoFactor {
            wipeTransientSecrets()
            phase = .verificationRequired("检测到账号开启了两步验证，请在下方验证区输入验证码完成登录。")
            return
        }

        if hasLoginForm, let email = pendingEmail, let password = pendingPassword {
            // Fill credentials once; if a human captcha is also present, prefill and open the inline verification area.
            let fillScript = """
            const userField = document.querySelector('input[name="username"], input[type="email"]');
            const passField = document.querySelector('input[name="password"]');
            if (!userField || !passField) return false;
            userField.value = email;
            userField.dispatchEvent(new Event('input', { bubbles: true }));
            passField.value = pwd;
            passField.dispatchEvent(new Event('input', { bubbles: true }));
            if (!holdSubmit) {
                const form = passField.closest('form') || document.querySelector('form[action*="dologin"]');
                if (form) { form.submit(); return true; }
            }
            return true;
            """
            _ = try? await webView.callAsyncJavaScript(
                fillScript,
                arguments: [
                    "email": email,
                    "pwd": password,
                    "holdSubmit": hasCaptcha,
                ],
                in: nil,
                contentWorld: .page
            )
            // Wipe password from Swift memory immediately after injecting into the ephemeral login DOM.
            wipeTransientSecrets()
            submittedCredentials = true

            if hasCaptcha {
                phase = .verificationRequired("需要完成人机验证，完成后点击验证区内的登录即可自动提取密钥。")
            } else {
                phase = .authenticating("正在校验账号凭证…")
            }
            return
        }

        if hasCaptcha {
            wipeTransientSecrets()
            phase = .verificationRequired("检测到安全人机验证，请在下方验证区内点击通过。")
        }
    }

    private func extractFromKiwiVM(currentURL: String) async {
        wipeTransientSecrets()
        phase = .authenticating("正在读取 KiwiVM VEID 与 API Key…")

        if !currentURL.contains("mode=api"),
           let base = webView.url,
           let apiURL = URL(string: "kiwi-main.php?mode=api", relativeTo: base)?.absoluteURL {
            // KiwiVM uses either `main.php?mode=api` or `kiwi-main.php?mode=api`; query `?mode=api` on current path works on both.
            var comps = URLComponents(url: base, resolvingAgainstBaseURL: true)
            comps?.query = "mode=api"
            webView.load(URLRequest(url: comps?.url ?? apiURL))
            return
        }

        let extractScript = """
        const bodyText = (document.body ? document.body.innerText : '') || '';
        const html = (document.documentElement ? document.documentElement.innerHTML : '') || '';
        const keyMatch = html.match(/private_[A-Za-z0-9]{16,64}/) || bodyText.match(/private_[A-Za-z0-9]{16,64}/);
        let jsVeid = '';
        const veidPatterns = [
            /VEID[^0-9]{0,24}([0-9]{5,10})/i,
            /veid\\s*[=:]\\s*["']?([0-9]{5,10})/i
        ];
        for (const re of veidPatterns) {
            const m = bodyText.match(re) || html.match(re);
            if (m && m[1]) { jsVeid = m[1]; break; }
        }
        let jsClickedShow = false;
        if (!keyMatch) {
            const candidates = Array.from(document.querySelectorAll('input[type="submit"], button, a'));
            for (const el of candidates) {
                const label = (el.value || el.innerText || '').trim();
                if (/Show API Key|Generate new API key/i.test(label)) {
                    el.click();
                    jsClickedShow = true;
                    break;
                }
            }
        }
        return {
            veid: jsVeid,
            apiKey: keyMatch ? keyMatch[0] : '',
            triggeredShow: jsClickedShow
        };
        """

        guard let result = try? await webView.callAsyncJavaScript(
            extractScript,
            arguments: [:],
            in: nil,
            contentWorld: .page
        ) as? [String: Any] else {
            return
        }

        let veid = (result["veid"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let apiKey = (result["apiKey"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let triggeredShow = (result["triggeredShow"] as? Bool) == true

        if !veid.isEmpty, !apiKey.isEmpty {
            timeoutTask?.cancel()
            activeAttempt = false
            // Purge ephemeral session immediately once credentials are extracted.
            webView.stopLoading()
            webView.loadHTMLString("", baseURL: nil)
            let types = WKWebsiteDataStore.allWebsiteDataTypes()
            await dataStore.removeData(ofTypes: types, modifiedSince: .distantPast)
            phase = .extracted(veid: veid, apiKey: apiKey)
            return
        }

        if triggeredShow && !clickedShowKey {
            clickedShowKey = true
            return
        }

        timeoutTask?.cancel()
        activeAttempt = false
        phase = .failed("未能从 KiwiVM 自动读取到 API Key，请展开左下角「手动输入 API」绑定。")
    }
}

/// Hosts the pre-warmed `WKWebView` inline ONLY when 2FA or CAPTCHA verification is needed.
struct BandwagonInlineVerificationWebView: NSViewRepresentable {
    let webView: WKWebView

    func makeNSView(context: Context) -> NSView {
        let container = NSView(frame: .zero)
        webView.translatesAutoresizingMaskIntoConstraints = false
        if webView.superview !== container {
            webView.removeFromSuperview()
            container.addSubview(webView)
            NSLayoutConstraint.activate([
                webView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                webView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                webView.topAnchor.constraint(equalTo: container.topAnchor),
                webView.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            ])
        }
        return container
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}
