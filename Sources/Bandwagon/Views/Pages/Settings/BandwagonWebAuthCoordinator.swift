import Combine
import Foundation
import SwiftUI
import WebKit

/// Ephemeral, non-persistent background `WKWebView` coordinator that signs into
/// BandwagonHost's official Client Area, inspects `/services` (and legacy
/// `clientarea.php?action=products`), extracts `(VEID, api_key)` directly from
/// BandwagonHost's official `"Export all services with private API keys"` CSV
/// endpoint (or via KiwiVM `main-exec.php?mode=api` SSO fallback), and immediately
/// purges all cookies, DOM, and transient secrets.
@MainActor
final class BandwagonWebAuthCoordinator: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate {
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
    private var visitedExportPage = false
    private var visitedManageServices = false
    private var visitedLegacyProducts = false
    private var visitedProductDetails = false
    private var clickedShowKey = false
    private var framesetRetryCount = 0
    private var servicesRenderRetries = 0
    private var pendingEmail: String?
    private var pendingPassword: String?
    private var timeoutTask: Task<Void, Never>?
    private var pollTask: Task<Void, Never>?

    override init() {
        let store = WKWebsiteDataStore.nonPersistent()
        let config = WKWebViewConfiguration()
        config.websiteDataStore = store
        config.preferences.javaScriptCanOpenWindowsAutomatically = true
        self.dataStore = store
        self.webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 420, height: 280), configuration: config)
        super.init()
        self.webView.navigationDelegate = self
        self.webView.uiDelegate = self
    }

    func prewarm() {
        guard !prewarmed else { return }
        prewarmed = true
        mirrorIndex = 0
        webView.load(URLRequest(url: loginMirrors[0], timeoutInterval: 25))
    }

    func startLogin(email: String, password: inout String) {
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let secret = password
        password = ""

        guard !trimmedEmail.isEmpty, !secret.isEmpty else {
            phase = .failed("请输入搬瓦工注册邮箱与密码。")
            return
        }

        timeoutTask?.cancel()
        pollTask?.cancel()
        activeAttempt = true
        submittedCredentials = false
        visitedExportPage = false
        visitedManageServices = false
        visitedLegacyProducts = false
        visitedProductDetails = false
        clickedShowKey = false
        framesetRetryCount = 0
        servicesRenderRetries = 0
        pendingEmail = trimmedEmail
        pendingPassword = secret
        phase = .authenticating("正在连接搬瓦工安全登录页…")

        timeoutTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(50))
            guard !Task.isCancelled, let self, self.activeAttempt else { return }
            if case .verificationRequired = self.phase { return }
            self.wipeTransientSecrets()
            self.activeAttempt = false
            self.phase = .failed("官网登录响应超时，请检查网络或展开左下角「手动输入 API」。")
        }

        let current = webView.url?.absoluteString ?? ""
        let onUsableLoginOrigin = !current.isEmpty && current != "about:blank" && current.contains("clientarea.php")
        if !onUsableLoginOrigin {
            prewarmed = true
            webView.load(URLRequest(url: loginMirrors[mirrorIndex], timeoutInterval: 25))
        } else if !webView.isLoading {
            Task { await advanceAutomation() }
        }
    }

    func destroySession() {
        timeoutTask?.cancel()
        timeoutTask = nil
        pollTask?.cancel()
        pollTask = nil
        wipeTransientSecrets()
        activeAttempt = false
        submittedCredentials = false
        visitedExportPage = false
        visitedManageServices = false
        visitedLegacyProducts = false
        visitedProductDetails = false
        clickedShowKey = false
        framesetRetryCount = 0
        servicesRenderRetries = 0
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

    private func finishExtraction(veid: String, apiKey: String) async {
        timeoutTask?.cancel()
        pollTask?.cancel()
        activeAttempt = false
        wipeTransientSecrets()
        webView.stopLoading()
        webView.loadHTMLString("", baseURL: nil)
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        await dataStore.removeData(ofTypes: types, modifiedSince: .distantPast)
        phase = .extracted(veid: veid, apiKey: apiKey)
    }

    // MARK: - WKUIDelegate & WKNavigationDelegate

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if let url = navigationAction.request.url {
            webView.load(URLRequest(url: url))
        }
        return nil
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void
    ) {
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
        if nsError.domain == "WebKitErrorDomain", nsError.code == 102 {
            return
        }
        if mirrorIndex + 1 < loginMirrors.count, !submittedCredentials {
            mirrorIndex += 1
            webView.load(URLRequest(url: loginMirrors[mirrorIndex], timeoutInterval: 25))
            return
        }
        guard activeAttempt else { return }
        wipeTransientSecrets()
        activeAttempt = false
        timeoutTask?.cancel()
        pollTask?.cancel()
        phase = .failed("无法连接搬瓦工官网，请检查网络代理或改用左下角「手动输入 API」。")
    }

    // MARK: - DOM State Machine

    private func advanceAutomation() async {
        guard activeAttempt else { return }
        let currentURL = webView.url?.absoluteString ?? ""
        let host = webView.url?.host?.lowercased() ?? ""

        if host.contains("64clouds.com") || host.contains("itsyourip.com") || host.contains("kiwivm") {
            await extractFromKiwiVM(currentURL: currentURL)
            return
        }

        await advanceClientArea(currentURL: currentURL)
    }

    private func advanceClientArea(currentURL: String) async {
        // BandwagonHost's real VPS list routes are `/services` (Manage Services UI,
        // featuring "Export all services with private API keys") and legacy
        // `/clientarea.php?action=products` — NOT `action=services`.
        let inspectScript = """
        function parseCsvCredentials(rawText) {
            if (!rawText || rawText.indexOf('private_') === -1) return null;
            const cleaned = rawText.replace(/<br\\s*\\/?>/gi, '\\n').replace(/<[^>]+>/g, '\\n');
            const lines = cleaned.split(/\\r?\\n/);
            let jsFallbackPair = null;
            for (const rawLine of lines) {
                const line = rawLine.trim();
                if (!line || /^VEID\\b/i.test(line)) continue;
                const keyHit = line.match(/\\b(private_[A-Za-z0-9]{16,64})\\b/);
                const veidHit = line.match(/^"?([0-9]{4,12})"?\\s*,/);
                if (keyHit && veidHit) {
                    const cols = line.split(',').map(c => c.replace(/^"|"$/g, '').trim());
                    // Format: VEID,VM_TYPE,HOSTNAME,PRIMARY_IP,IS_TERMINATED,IS_2FA_ENABLED,API_KEY
                    const isTerminated = cols.length >= 5 ? cols[4] : '0';
                    if (isTerminated === '0') {
                        return { veid: veidHit[1], apiKey: keyHit[1] };
                    }
                    if (!jsFallbackPair) {
                        jsFallbackPair = { veid: veidHit[1], apiKey: keyHit[1] };
                    }
                }
            }
            return jsFallbackPair;
        }

        function resolveHref(rawHref, baseHref) {
            if (!rawHref) return '';
            const trimmed = rawHref.trim();
            if (!trimmed || trimmed.startsWith('#') || trimmed.toLowerCase().startsWith('javascript:')) {
                return '';
            }
            try {
                return new URL(trimmed, baseHref).href;
            } catch (e) {
                return '';
            }
        }

        function scanDocForEntryPoints(doc, baseHref) {
            let jsExportUrl = '';
            let jsKiwiUrl = '';
            let jsDetailsUrl = '';
            const anchors = Array.from(doc.querySelectorAll('a[href]'));
            for (const a of anchors) {
                const rawHref = a.getAttribute('href') || '';
                const fullHref = resolveHref(rawHref, baseHref);
                if (!fullHref) continue;
                const label = (a.innerText || a.textContent || a.title || '').trim();
                if (!jsExportUrl && (/Export\\s+all\\s+services/i.test(label) || /private\\s+API\\s+keys/i.test(label) || /api.*export|export.*api/i.test(fullHref))) {
                    jsExportUrl = fullHref;
                }
                const matchesKiwiURL = /kiwivm|64clouds\\.com|itsyourip\\.com|modop=custom/i.test(fullHref);
                const matchesKiwiLabel = /KiwiVM\\s*Control\\s*Panel|Open\\s*KiwiVM|\\bKiwiVM\\b/i.test(label);
                if (!jsKiwiUrl && (matchesKiwiURL || matchesKiwiLabel)) {
                    jsKiwiUrl = fullHref;
                }
                if (!jsDetailsUrl && /clientarea\\.php\\?action=productdetails&id=[0-9]+/i.test(fullHref)) {
                    jsDetailsUrl = fullHref;
                }
            }
            return { exportUrl: jsExportUrl, kiwiUrl: jsKiwiUrl, detailsUrl: jsDetailsUrl };
        }

        const titleText = document.title || '';
        const bodyText = (document.body ? document.body.innerText : '') || '';
        const htmlText = (document.documentElement ? document.documentElement.innerHTML : '') || '';
        const pathName = window.location.pathname || '';
        const originHref = window.location.href;

        // Direct CSV export page hit
        const directCsv = parseCsvCredentials(bodyText) || parseCsvCredentials(htmlText);
        if (directCsv) {
            return { directVeid: directCsv.veid, directApiKey: directCsv.apiKey };
        }

        const jsCloudflare = /Just a moment|Attention Required|Checking your browser/i.test(titleText)
            || !!document.querySelector('#challenge-running, #challenge-stage, #cf-please-wait');
        const jsTurnstile = !!document.querySelector('.cf-turnstile, iframe[src*="challenges.cloudflare.com"]');
        const jsRecaptcha = !!document.querySelector('.g-recaptcha, iframe[src*="recaptcha"], iframe[src*="hcaptcha"]');
        const jsImageCaptcha = !!document.querySelector('img[src*="verifyimage"], input[name="code"]');

        const userInput = document.querySelector('input[name="username"], input[type="email"]');
        const passInput = document.querySelector('input[name="password"]');
        const jsHasLoginForm = !!userInput && !!passInput;

        // Authenticated either on WHMCS (`logout.php`) OR on BandwagonHost's standalone `/services`
        // Manage Services page ("Back to Client Area" / "Export all services with private API keys").
        const hasLogoutLink = !!document.querySelector('a[href*="logout.php"], a[href*="logout"]');
        const onStandaloneServices = pathName.indexOf('/services') === 0
            && (/Back to Client Area|Export all services|Old version of this page|KiwiVM/i.test(bodyText)
                || !!document.querySelector('a[href*="clientarea.php"]'));
        const jsIsLoggedIn = !jsHasLoginForm && (hasLogoutLink || onStandaloneServices);

        const jsHasTwoFactor = !jsHasLoginForm && !jsIsLoggedIn && (
            !!document.querySelector('input[name="key"], input[name="twofa"], input[name="totp"], input[name*="twofa" i]')
            || (/Two-Factor|Second Factor|两步验证|Two Factor/i.test(bodyText) && !!document.querySelector('form input[type="text"], form input[type="tel"], form input[type="number"]'))
        );

        const alertEl = document.querySelector('.alert-danger, .errorbox, .alert-error, .logincontainer .alert');
        const alertText = alertEl ? (alertEl.innerText || '') : '';
        const jsHasLoginError = alertText.length > 0
            || (jsHasLoginForm && /Login Details Incorrect|incorrect|invalid|failed/i.test(alertText));
        const jsErrorCaptcha = /captcha|verify|security code|human|验证码/i.test(alertText);

        let jsKiwiAction = '';
        let jsKiwiHref = '';
        let jsExportHref = '';
        let jsDetailsHref = '';

        if (jsIsLoggedIn) {
            const localScan = scanDocForEntryPoints(document, originHref);
            jsExportHref = localScan.exportUrl;
            jsKiwiHref = localScan.kiwiUrl;
            jsDetailsHref = localScan.detailsUrl;

            // Fast path: probe `/services` and `/clientarea.php?action=products` via same-origin
            // authenticated fetch to grab the official CSV API export directly in <0.5s!
            const probePaths = [];
            if (!jsExportHref) {
                probePaths.push('/services', '/clientarea.php?action=products');
            }
            for (const p of probePaths) {
                try {
                    const resp = await fetch(p, { credentials: 'same-origin' });
                    if (!resp.ok) continue;
                    const txt = await resp.text();
                    const inlineCsv = parseCsvCredentials(txt);
                    if (inlineCsv) {
                        return { directVeid: inlineCsv.veid, directApiKey: inlineCsv.apiKey };
                    }
                    const parsed = new DOMParser().parseFromString(txt, 'text/html');
                    const baseHref = resp.url || (window.location.origin + p);
                    const remoteScan = scanDocForEntryPoints(parsed, baseHref);
                    if (!jsExportHref && remoteScan.exportUrl) jsExportHref = remoteScan.exportUrl;
                    if (!jsKiwiHref && remoteScan.kiwiUrl) jsKiwiHref = remoteScan.kiwiUrl;
                    if (!jsDetailsHref && remoteScan.detailsUrl) jsDetailsHref = remoteScan.detailsUrl;
                    if (jsExportHref) break;
                } catch (e) {}
            }

            // Fetch the discovered CSV export URL immediately in-memory if available
            if (jsExportHref) {
                try {
                    const csvResp = await fetch(jsExportHref, { credentials: 'same-origin' });
                    if (csvResp.ok) {
                        const csvText = await csvResp.text();
                        const csvPair = parseCsvCredentials(csvText);
                        if (csvPair) {
                            return { directVeid: csvPair.veid, directApiKey: csvPair.apiKey };
                        }
                    }
                } catch (e) {}
            }

            // Fallback DOM triggers (POST forms / onclick buttons) on the current page
            if (!jsKiwiHref) {
                const forms = Array.from(document.querySelectorAll('form'));
                for (const f of forms) {
                    const fAction = f.getAttribute('action') || '';
                    const fText = (f.innerText || '') + ' ' + Array.from(f.querySelectorAll('input')).map(i => i.value || '').join(' ');
                    if (/kiwivm|64clouds\\.com|itsyourip\\.com/i.test(fAction) || /KiwiVM\\s*Control\\s*Panel|Open\\s*KiwiVM/i.test(fText)) {
                        f.removeAttribute('target');
                        const submitter = f.querySelector('input[type="submit"], button[type="submit"], button, input[type="button"]');
                        if (submitter) {
                            submitter.removeAttribute('formtarget');
                            submitter.click();
                        } else {
                            f.submit();
                        }
                        jsKiwiAction = '__CLICKED__';
                        break;
                    }
                }
            }

            if (!jsKiwiHref && !jsKiwiAction) {
                const buttons = Array.from(document.querySelectorAll('input[type="button"], input[type="submit"], button'));
                for (const b of buttons) {
                    const bLabel = (b.value || b.innerText || b.textContent || '').trim();
                    const bOnclick = b.getAttribute('onclick') || '';
                    if (/KiwiVM/i.test(bLabel) || /kiwivm|64clouds|itsyourip/i.test(bOnclick)) {
                        b.click();
                        jsKiwiAction = '__CLICKED__';
                        break;
                    }
                }
            }
        }

        return {
            isCloudflareInterstitial: jsCloudflare,
            hasTurnstile: jsTurnstile,
            hasRecaptcha: jsRecaptcha,
            hasImageCaptcha: jsImageCaptcha,
            hasTwoFactor: jsHasTwoFactor,
            hasLoginForm: jsHasLoginForm,
            hasLoginError: jsHasLoginError,
            errorMentionsCaptcha: jsErrorCaptcha,
            isLoggedIn: jsIsLoggedIn,
            onStandaloneServices,
            exportHref: jsExportHref,
            kiwiAction: jsKiwiAction,
            kiwiHref: jsKiwiHref,
            detailsHref: jsDetailsHref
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

        if let directVeid = raw["directVeid"] as? String,
           let directApiKey = raw["directApiKey"] as? String,
           !directVeid.isEmpty, !directApiKey.isEmpty {
            await finishExtraction(veid: directVeid, apiKey: directApiKey)
            return
        }

        let isCloudflare = (raw["isCloudflareInterstitial"] as? Bool) == true
        let isLoggedIn = (raw["isLoggedIn"] as? Bool) == true
        let onStandaloneServices = (raw["onStandaloneServices"] as? Bool) == true
        let hasLoginForm = (raw["hasLoginForm"] as? Bool) == true
        let hasLoginError = (raw["hasLoginError"] as? Bool) == true
        let errorMentionsCaptcha = (raw["errorMentionsCaptcha"] as? Bool) == true
        let hasTwoFactor = (raw["hasTwoFactor"] as? Bool) == true
        let hasCaptcha = (raw["hasTurnstile"] as? Bool) == true
            || (raw["hasRecaptcha"] as? Bool) == true
            || (raw["hasImageCaptcha"] as? Bool) == true

        if isCloudflare && !hasLoginForm && !isLoggedIn {
            phase = .verificationRequired("检测到 Cloudflare 安全验证，请在下方验证区完成验证后继续。")
            return
        }

        if isLoggedIn {
            wipeTransientSecrets()
            phase = .authenticating("已登录搬瓦工，正在自动提取 VEID 与 API Key…")

            let kiwiAction = (raw["kiwiAction"] as? String) ?? ""
            if kiwiAction == "__CLICKED__" {
                return
            }
            let exportHref = (raw["exportHref"] as? String) ?? ""
            if !exportHref.isEmpty, !visitedExportPage, let url = URL(string: exportHref) {
                visitedExportPage = true
                webView.load(URLRequest(url: url))
                return
            }
            let kiwiHref = (raw["kiwiHref"] as? String) ?? ""
            if !kiwiHref.isEmpty, let url = URL(string: kiwiHref) {
                webView.load(URLRequest(url: url))
                return
            }
            let detailsHref = (raw["detailsHref"] as? String) ?? ""
            if !detailsHref.isEmpty, !visitedProductDetails, let url = URL(string: detailsHref) {
                visitedProductDetails = true
                webView.load(URLRequest(url: url))
                return
            }
            // Navigate to BandwagonHost's real `/services` Manage Services page first
            if !visitedManageServices,
               let origin = webView.url.flatMap({ URL(string: "/", relativeTo: $0)?.absoluteURL }),
               let manageURL = URL(string: "services", relativeTo: origin)?.absoluteURL {
                visitedManageServices = true
                webView.load(URLRequest(url: manageURL))
                return
            }
            // Allow `/services` async JS table a short render beat before falling back
            if onStandaloneServices && servicesRenderRetries < 2 {
                servicesRenderRetries += 1
                try? await Task.sleep(for: .milliseconds(500))
                guard activeAttempt else { return }
                await advanceClientArea(currentURL: webView.url?.absoluteString ?? currentURL)
                return
            }
            // Fallback to legacy WHMCS `/clientarea.php?action=products`
            if !visitedLegacyProducts,
               let origin = webView.url.flatMap({ URL(string: "/", relativeTo: $0)?.absoluteURL }),
               let productsURL = URL(string: "clientarea.php?action=products", relativeTo: origin)?.absoluteURL {
                visitedLegacyProducts = true
                webView.load(URLRequest(url: productsURL))
                return
            }

            activeAttempt = false
            timeoutTask?.cancel()
            pollTask?.cancel()
            phase = .failed("该账号下未找到处于有效期的 KiwiVM 主机服务，可展开左下角「手动输入 API」。")
            return
        }

        if hasTwoFactor {
            wipeTransientSecrets()
            phase = .verificationRequired("检测到账号开启了两步验证，请在下方验证区输入验证码完成登录。")
            return
        }

        if hasLoginForm {
            if submittedCredentials {
                wipeTransientSecrets()
                if hasCaptcha || errorMentionsCaptcha {
                    phase = .verificationRequired("官网要求完成验证码校验，请在下方验证区内完成验证并点击登录。")
                    return
                }
                if hasLoginError {
                    activeAttempt = false
                    timeoutTask?.cancel()
                    phase = .failed("邮箱或密码不正确，请核对后重试。")
                    return
                }
            }

            if let email = pendingEmail, let password = pendingPassword {
                let fillScript = """
                const userField = document.querySelector('input[name="username"], input[type="email"]');
                const passField = document.querySelector('input[name="password"]');
                if (!userField || !passField) return false;
                userField.focus();
                userField.value = email;
                userField.dispatchEvent(new Event('input', { bubbles: true }));
                userField.dispatchEvent(new Event('change', { bubbles: true }));
                passField.focus();
                passField.value = pwd;
                passField.dispatchEvent(new Event('input', { bubbles: true }));
                passField.dispatchEvent(new Event('change', { bubbles: true }));
                if (!holdSubmit) {
                    const form = passField.closest('form') || document.querySelector('form[action*="dologin"]');
                    if (form) {
                        const btn = form.querySelector('input[type="submit"], button[type="submit"], #login');
                        if (btn) {
                            btn.click();
                        } else if (typeof form.requestSubmit === 'function') {
                            form.requestSubmit();
                        } else {
                            form.submit();
                        }
                        return true;
                    }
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
                wipeTransientSecrets()
                submittedCredentials = true

                if hasCaptcha {
                    phase = .verificationRequired("需要完成人机验证，完成后点击验证区内的 Login 即可自动提取密钥。")
                } else {
                    phase = .authenticating("正在校验搬瓦工账号凭证…")
                }
                return
            }
        }

        if hasCaptcha {
            phase = .verificationRequired("检测到安全人机验证，请在下方验证区内点击通过。")
        }
    }

    // MARK: - KiwiVM (`<frameset>` + `main-exec.php?mode=api`) Fallback Extraction

    private func extractFromKiwiVM(currentURL: String) async {
        wipeTransientSecrets()
        phase = .authenticating("正在读取 KiwiVM VEID 与 API Key…")

        let kiwiScript = """
        const docs = [document];
        try {
            for (let jsIdx = 0; jsIdx < window.frames.length; jsIdx++) {
                try {
                    if (window.frames[jsIdx].document) {
                        docs.push(window.frames[jsIdx].document);
                    }
                } catch (e) {}
            }
        } catch (e) {}

        const jsIsFrameset = document.getElementsByTagName('frameset').length > 0;
        let jsCombinedText = '';
        let jsCombinedHTML = '';
        let jsApiMenuHref = '';
        let jsContentFrameSrc = '';

        const frameEls = Array.from(document.querySelectorAll('frame[src], iframe[src]'));
        for (const fe of frameEls) {
            if (fe.src && /main-exec\\.php/i.test(fe.src)) {
                jsContentFrameSrc = fe.src;
            }
        }

        for (const d of docs) {
            const dText = (d.body ? d.body.innerText : '') || '';
            const dHTML = (d.documentElement ? d.documentElement.innerHTML : '') || '';
            jsCombinedText += '\\n' + dText;
            jsCombinedHTML += '\\n' + dHTML;

            if (!jsApiMenuHref) {
                const links = Array.from(d.querySelectorAll('a[href]'));
                for (const a of links) {
                    const h = a.href || '';
                    const label = (a.innerText || a.textContent || '').trim();
                    if (/mode=api/i.test(h) || /^API$|^REST\\s*API$|^API\\s*管理$/i.test(label)) {
                        if (h && !h.toLowerCase().startsWith('javascript:')) {
                            jsApiMenuHref = h;
                            break;
                        }
                    }
                }
            }
        }

        const keyMatch = jsCombinedHTML.match(/private_[A-Za-z0-9]{16,64}/)
            || jsCombinedText.match(/private_[A-Za-z0-9]{16,64}/);

        let jsFoundVeid = '';
        const veidPatterns = [
            /Your\\s+VEID\\s*[:：]?\\s*([0-9]{4,12})/i,
            /\\bVEID\\s*[:：=]\\s*["']?([0-9]{4,12})/i,
            /\\$veid\\s*=\\s*["']?([0-9]{4,12})/i,
            /veid=([0-9]{4,12})/i,
            /VPS\\s+ID\\s*[:：]?\\s*([0-9]{4,12})/i
        ];
        for (const re of veidPatterns) {
            const m = jsCombinedText.match(re) || jsCombinedHTML.match(re);
            if (m && m[1]) {
                jsFoundVeid = m[1];
                break;
            }
        }

        let jsTriggeredShow = false;
        if (!keyMatch) {
            for (const d of docs) {
                const controls = Array.from(d.querySelectorAll('input[type="submit"], input[type="button"], button, a'));
                for (const el of controls) {
                    const label = (el.value || el.innerText || el.textContent || '').trim();
                    if (/^Show\\s*API\\s*Key$/i.test(label) || /显示\\s*API\\s*密钥/i.test(label)) {
                        el.click();
                        jsTriggeredShow = true;
                        break;
                    }
                }
                if (jsTriggeredShow) break;
            }
        }

        const jsOnApiPage = /mode=api/i.test(window.location.href)
            || /REST\\s*API|Your\\s+API\\s+KEY|Show\\s+API\\s+Key/i.test(jsCombinedText);

        return {
            isFrameset: jsIsFrameset,
            onApiPage: jsOnApiPage,
            apiMenuHref: jsApiMenuHref,
            contentFrameSrc: jsContentFrameSrc,
            veid: jsFoundVeid,
            apiKey: keyMatch ? keyMatch[0] : '',
            triggeredShow: jsTriggeredShow
        };
        """

        guard let result = try? await webView.callAsyncJavaScript(
            kiwiScript,
            arguments: [:],
            in: nil,
            contentWorld: .page
        ) as? [String: Any] else {
            return
        }

        let veid = (result["veid"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let apiKey = (result["apiKey"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let triggeredShow = (result["triggeredShow"] as? Bool) == true
        let onApiPage = (result["onApiPage"] as? Bool) == true
        let isFrameset = (result["isFrameset"] as? Bool) == true
        let apiMenuHref = (result["apiMenuHref"] as? String) ?? ""
        let contentFrameSrc = (result["contentFrameSrc"] as? String) ?? ""

        if !veid.isEmpty, !apiKey.isEmpty {
            await finishExtraction(veid: veid, apiKey: apiKey)
            return
        }

        if triggeredShow && !clickedShowKey {
            clickedShowKey = true
            pollTask?.cancel()
            pollTask = Task { [weak self] in
                for delayMs in [700, 1600] {
                    try? await Task.sleep(for: .milliseconds(delayMs))
                    guard !Task.isCancelled, let self, self.activeAttempt else { return }
                    await self.extractFromKiwiVM(currentURL: self.webView.url?.absoluteString ?? currentURL)
                }
            }
            return
        }

        if !onApiPage {
            if !apiMenuHref.isEmpty, let apiURL = URL(string: apiMenuHref) {
                webView.load(URLRequest(url: apiURL))
                return
            }
            if isFrameset && framesetRetryCount < 2 {
                framesetRetryCount += 1
                try? await Task.sleep(for: .milliseconds(400))
                guard activeAttempt else { return }
                await extractFromKiwiVM(currentURL: webView.url?.absoluteString ?? currentURL)
                return
            }
            let baseForAPI = (!contentFrameSrc.isEmpty ? URL(string: contentFrameSrc) : nil) ?? webView.url
            if let base = baseForAPI,
               let execAPI = URL(string: "main-exec.php?mode=api", relativeTo: base)?.absoluteURL {
                webView.load(URLRequest(url: execAPI))
                return
            }
        }

        if clickedShowKey && webView.isLoading {
            return
        }

        timeoutTask?.cancel()
        pollTask?.cancel()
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
