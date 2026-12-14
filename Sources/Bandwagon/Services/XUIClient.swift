import Foundation

enum XUIClient {
    static func fetch(_ settings: AppSettings) async throws -> XUIOverview {
        try await withConnection(settings, retryOnAuthFailure: true) { base, session, csrf in
            try await overview(base: base, settings: settings, session: session, csrf: csrf)
        }
    }

    // MARK: - Writes
    //
    // Written against 3X-UI v3, where a client is one record (addressed by email)
    // that can be attached to several inbounds. The per-inbound `updateClient`
    // and `resetClientTraffic` routes of v2 no longer exist there.

    /// Applies `changes` to one client.
    ///
    /// Enabling and disabling go through `bulkEnable` / `bulkDisable`, which touch
    /// nothing else. Quota and expiry need `update`, which replaces the whole
    /// client row, so the stored record is read first and sent back with only
    /// those fields changed — converted the same way the panel's own
    /// `ClientRecord.ToClient` does, which is also what its traffic reset uses.
    static func updateClient(_ settings: AppSettings, client: Client, changes: ClientChanges) async throws {
        guard !changes.isEmpty else { return }
        guard let email = client.email, !email.isEmpty else { throw XUIError.missingClientData }
        try await withConnection(settings) { base, session, csrf in
            if changes.totalBytes != nil || changes.expiryTime != nil {
                let raw = try await request(
                    "GET", base: base, path: "/panel/api/clients/get/" + pathComponent(email),
                    settings: settings, session: session, csrf: csrf
                )
                let record = JSONValue.object(JSONValue.object(raw)["client"])
                guard !record.isEmpty, JSONValue.string(record["email"]) == email else {
                    throw XUIError.missingClientData
                }
                var payload = clientPayload(fromRecord: record)
                if let total = changes.totalBytes { payload["totalGB"] = max(0, total) }
                if let expiry = changes.expiryTime { payload["expiryTime"] = expiry }
                if let enable = changes.enable { payload["enable"] = enable }
                _ = try await request(
                    "POST", base: base, path: "/panel/api/clients/update/" + pathComponent(email),
                    settings: settings, session: session, csrf: csrf, json: payload
                )
            } else if let enable = changes.enable {
                let raw = try await request(
                    "POST", base: base,
                    path: enable ? "/panel/api/clients/bulkEnable" : "/panel/api/clients/bulkDisable",
                    settings: settings, session: session, csrf: csrf, json: ["emails": [email]]
                )
                // A refusal for this one email comes back inside a successful
                // response, as a skipped entry with the reason.
                for item in JSONValue.array(JSONValue.object(raw)["skipped"]) {
                    let entry = JSONValue.object(item)
                    if JSONValue.string(entry["email"]) == email {
                        let reason = JSONValue.string(entry["reason"])
                        throw XUIError.rejected(reason.isEmpty ? "面板跳过了这个客户端" : reason)
                    }
                }
            }
        }
    }

    /// Zeroes the client's counters on every inbound it is attached to. On v3 the
    /// panel also re-enables a client that was switched off.
    static func resetTraffic(_ settings: AppSettings, client: Client) async throws {
        guard let email = client.email, !email.isEmpty else { throw XUIError.missingClientData }
        try await withConnection(settings) { base, session, csrf in
            _ = try await request(
                "POST", base: base, path: "/panel/api/clients/resetTraffic/" + pathComponent(email),
                settings: settings, session: session, csrf: csrf
            )
        }
    }

    /// The panel's subscription addresses, to which a client's `subId` is
    /// appended: the standard link list and the Clash YAML, each nil when that
    /// format is switched off on the panel.
    ///
    /// `defaultSettings` is what the panel's own QR dialog uses: it already folds
    /// the sub domain, port, path and TLS into each URI (filling in any left
    /// blank), and unlike `setting/all` it carries no secrets.
    static func subscriptionBases(_ settings: AppSettings) async throws -> SubscriptionBases {
        try await withConnection(settings, retryOnAuthFailure: true) { base, session, csrf in
            let raw = try await request(
                "POST", base: base, path: "/panel/api/setting/defaultSettings",
                settings: settings, session: session, csrf: csrf
            )
            let object = JSONValue.object(raw)
            func uri(_ enableKey: String, _ uriKey: String) -> String? {
                guard JSONValue.bool(object[enableKey]) else { return nil }
                let value = JSONValue.string(object[uriKey]).trimmingCharacters(in: .whitespacesAndNewlines)
                return value.isEmpty ? nil : value
            }
            return SubscriptionBases(
                standard: uri("subEnable", "subURI"),
                clash: uri("subClashEnable", "subClashURI")
            )
        }
    }

    /// `ClientRecord` (what `clients/get` returns) → `model.Client` (what
    /// `clients/update` binds), field for field as the panel's `ToClient` maps
    /// them. The two shapes disagree on `id` (row number vs UUID), `reverse`
    /// (JSON text vs object) and `allowedIPs` (comma list vs array), so the
    /// record cannot be sent back as it came.
    static func clientPayload(fromRecord record: [String: Any]) -> [String: Any] {
        var out: [String: Any] = [:]
        let copied = [
            "email", "subId", "password", "auth", "flow", "security", "limitIp", "totalGB",
            "expiryTime", "enable", "tgId", "group", "comment", "reset", "resetDay",
            "resetWeekday", "resetMax", "trafficReset", "trafficResetDay",
            "privateKey", "publicKey", "preSharedKey", "forwardedPorts", "secret", "adTag",
            "limitHwid",
        ]
        for key in copied {
            if let value = record[key], !(value is NSNull) { out[key] = value }
        }
        out["id"] = JSONValue.string(record["uuid"])
        let allowed = JSONValue.string(record["allowedIPs"])
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        if !allowed.isEmpty { out["allowedIPs"] = allowed }
        let keepAlive = JSONValue.int(record["keepAlive"])
        if keepAlive > 0 { out["keepAlive"] = keepAlive }
        let reverse = JSONValue.string(record["reverse"])
        if !reverse.isEmpty, let data = reverse.data(using: .utf8),
           let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            out["reverse"] = object
        }
        return out
    }

    private static func pathComponent(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))) ?? value
    }

    // MARK: - Session

    /// Normalizes the base URL for 3X-UI requests, stripping common web-browser path suffixes
    /// (such as `/panel`, `/panel/inbounds`) so API requests always target the root properly.
    static func normalizedBaseURLString(from rawURLString: String) throws -> String {
        let baseURL = try SecureURLPolicy.baseURL(from: rawURLString)
        var base = baseURL.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if base.hasSuffix("/panel/inbounds") {
            base = String(base.dropLast(15)).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        } else if base.hasSuffix("/panel/settings") {
            base = String(base.dropLast(15)).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        } else if base.hasSuffix("/panel") {
            base = String(base.dropLast(6)).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        }
        return base
    }

    /// The authenticated panel session, kept across refreshes. Logging in
    /// costs three serial round trips (login page, login POST, fresh CSRF)
    /// through whatever proxy reaches the panel; paying that on every poll
    /// and every manual refresh was most of the wait. Keyed by base +
    /// credentials, so editing settings can never reuse a stale login.
    private actor SessionCache {
        struct Entry {
            let base: String
            let username: String
            let password: String
            let session: URLSession
            let csrf: String?
            /// The online-list route that last answered with the documented
            /// shape, so an empty online set costs one request, not four.
            var onlineRoute: (method: String, path: String)?
        }

        private var entry: Entry?

        func cached(base: String, settings: AppSettings) -> Entry? {
            guard let entry, entry.base == base,
                  entry.username == settings.xuiUsername,
                  entry.password == settings.xuiPassword else { return nil }
            return entry
        }

        func store(_ newEntry: Entry) {
            if let old = entry, old.session !== newEntry.session {
                old.session.invalidateAndCancel()
            }
            entry = newEntry
        }

        func rememberOnlineRoute(base: String, method: String, path: String) {
            guard entry?.base == base else { return }
            entry?.onlineRoute = (method, path)
        }

        func invalidate(base: String) {
            guard entry?.base == base else { return }
            entry?.session.invalidateAndCancel()
            entry = nil
        }
    }

    private static let sessionCache = SessionCache()

    /// Runs `body` on an authenticated session, reusing the cached login
    /// when one matches. A read that fails with an auth error (the panel
    /// session expired server-side) drops the cache, logs in fresh, and
    /// retries once; writes never retry — a refused write must surface,
    /// not silently run twice — but they still invalidate the cache so
    /// the next refresh re-logs in. A pending 2FA code always forces a
    /// fresh login: the code is single-use and belongs to that attempt.
    private static func withConnection<T>(
        _ settings: AppSettings,
        retryOnAuthFailure: Bool = false,
        _ body: (String, URLSession, String?) async throws -> T
    ) async throws -> T {
        let base = try normalizedBaseURLString(from: settings.xuiBaseUrl)
        if !settings.xuiApiToken.isEmpty {
            let session = makeSession()
            defer { session.invalidateAndCancel() }
            return try await body(base, session, nil)
        }
        if settings.xuiTwoFactor.isEmpty,
           let cached = await sessionCache.cached(base: base, settings: settings) {
            do {
                return try await body(base, cached.session, cached.csrf)
            } catch {
                guard isAuthFailure(error) else { throw error }
                await sessionCache.invalidate(base: base)
                guard retryOnAuthFailure else { throw error }
            }
        }
        let session = makeSession()
        var csrf = try await login(base: base, settings: settings, session: session)
        // The token scraped from the login page belongs to the pre-login
        // session. 3X-UI only accepts X-CSRF-Token on unsafe methods when
        // it matches the token stored in the *current* session, so POSTs
        // made with the pre-login token can be rejected (403) while GETs
        // keep working — the panel then looks fine in a browser while the
        // app reports everyone offline. The panel's own SPA fetches a
        // fresh token at startup via GET /panel/csrf-token; do the same.
        if let fresh = await freshCSRFToken(base: base, settings: settings, session: session, fallback: csrf) {
            csrf = fresh
        }
        await sessionCache.store(SessionCache.Entry(
            base: base,
            username: settings.xuiUsername,
            password: settings.xuiPassword,
            session: session,
            csrf: csrf,
            onlineRoute: nil
        ))
        do {
            return try await body(base, session, csrf)
        } catch {
            if isAuthFailure(error) {
                await sessionCache.invalidate(base: base)
            }
            throw error
        }
    }

    private static func isAuthFailure(_ error: Error) -> Bool {
        switch error as? XUIError {
        case .authentication, .http(401), .http(403): return true
        default: return false
        }
    }

    /// Mints a CSRF token for the logged-in session, as the panel's own SPA
    /// does at startup. Tries the v3 path first, then the older root path.
    /// Returns the pre-login token when neither answers with a token string,
    /// so panels without the endpoint keep working as before.
    private static func freshCSRFToken(
        base: String,
        settings: AppSettings,
        session: URLSession,
        fallback: String?
    ) async -> String? {
        for path in ["/panel/csrf-token", "/csrf-token"] {
            if let raw = try? await request("GET", base: base, path: path, settings: settings, session: session, csrf: fallback),
               let token = raw as? String, !token.isEmpty {
                return token
            }
        }
        return fallback
    }

    private static func overview(base: String, settings: AppSettings, session: URLSession, csrf: String?) async throws -> XUIOverview {
        // Independent reads: run them together instead of paying both
        // round trips in series on every refresh.
        async let onlineTask = onlineEmails(base: base, settings: settings, session: session, csrf: csrf)
        let inbounds = try await inboundsList(base: base, settings: settings, session: session, csrf: csrf)
        let online = await onlineTask
        var clients = parseClients(inbounds: inbounds, online: online ?? [])
        // When the online set could not be read at all, do not pretend nobody
        // is online: a client whose last traffic stamp is fresh was online
        // moments ago, which is what the panel itself means by "online".
        // The overview still says the live read failed, so the header shows
        // 未知 instead of a 0 the data does not support.
        var onlineUnknown = false
        if online == nil {
            onlineUnknown = true
            let now = Date().timeIntervalSince1970 * 1000
            for index in clients.indices {
                guard clients[index].online != true,
                      var last = clients[index].lastOnline.map(Double.init),
                      last > 0 else { continue }
                if last < 100_000_000_000 { last *= 1000 }
                if last <= now, now - last < onlineGraceMillis {
                    clients[index].online = true
                }
            }
        }
        clients.sort { ($0.used ?? 0) > ($1.used ?? 0) }
        return XUIOverview(
            configured: true,
            error: nil,
            clients: clients,
            onlineCount: clients.filter { $0.online == true }.count,
            clientCount: clients.count,
            onlineUnknown: onlineUnknown
        )
    }

    private static func makeSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieAcceptPolicy = .always
        config.httpShouldSetCookies = true
        config.timeoutIntervalForRequest = 20
        return URLSession(configuration: config)
    }

    private static func headers(_ settings: AppSettings) -> [String: String] {
        var headers = [
            "Accept": "application/json",
            "X-Requested-With": "XMLHttpRequest"
        ]
        if var origin = URLComponents(string: settings.xuiBaseUrl) {
            origin.path = ""; origin.query = nil; origin.fragment = nil
            headers["Origin"] = origin.string
            headers["Referer"] = settings.xuiBaseUrl.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/"
        }
        if !settings.xuiApiToken.isEmpty {
            headers["Authorization"] = "Bearer \(settings.xuiApiToken)"
        }
        return headers
    }

    private static func login(base: String, settings: AppSettings, session: URLSession) async throws -> String? {
        guard let root = URL(string: base + "/"),
              let tokenURL = URL(string: base + "/csrf-token") else { throw XUIError.invalidURL }
        let (page, pageResponse) = try await session.data(from: root)
        try checkHTTP(pageResponse)
        var token = csrfToken(in: String(data: page, encoding: .utf8) ?? "")
        if token == nil {
            let (data, response) = try await session.data(from: tokenURL)
            let status = (response as? HTTPURLResponse)?.statusCode
            if status != 404 && status != 405 {
                try checkHTTP(response)
                let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any]
                token = obj?["obj"] as? String
            }
        }
        let payload = ["username": settings.xuiUsername, "password": settings.xuiPassword,
                       "twoFactorCode": settings.xuiTwoFactor]
        for path in ["/login", "/panel/login"] {
            guard let url = URL(string: base + path) else { throw XUIError.invalidURL }
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/x-www-form-urlencoded; charset=UTF-8", forHTTPHeaderField: "Content-Type")
            request.setValue(token, forHTTPHeaderField: "X-CSRF-Token")
            for (k, v) in headers(settings) { request.setValue(v, forHTTPHeaderField: k) }
            request.httpBody = formBody(payload)
            let (data, response) = try await session.data(for: request)
            if let http = response as? HTTPURLResponse, [404, 405].contains(http.statusCode) { continue }
            try checkHTTP(response)
            guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                throw XUIError.invalidResponse
            }
            let message = JSONValue.string(obj["msg"])
            guard JSONValue.bool(obj["success"]) else {
                throw XUIError.authentication(message.isEmpty ? nil : message)
            }
            return token
        }
        throw XUIError.http(404)
    }

    static func csrfToken(in html: String) -> String? {
        let tags = html.matches(of: /<meta\b[^>]*>/)
        for tag in tags {
            let text = String(tag.output)
            guard text.range(of: #"name\s*=\s*["']csrf-token["']"#, options: .regularExpression) != nil,
                  let range = text.range(of: #"content\s*=\s*["'][^"']+["']"#, options: .regularExpression) else { continue }
            let attribute = String(text[range])
            guard let quote = attribute.firstIndex(where: { $0 == "\"" || $0 == "'" }) else { continue }
            return String(attribute[attribute.index(after: quote)..<attribute.index(before: attribute.endIndex)])
        }
        return nil
    }

    private static func formBody(_ values: [String: String]) -> Data? {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
        let body = values.keys.sorted().map { key in
            let value = values[key] ?? ""
            let encodedKey = key.addingPercentEncoding(withAllowedCharacters: allowed) ?? key
            let encodedValue = value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
            return "\(encodedKey)=\(encodedValue)"
        }.joined(separator: "&")
        return body.data(using: .utf8)
    }

    private static func checkHTTP(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else { throw XUIError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else { throw XUIError.http(http.statusCode) }
    }

    private static func request(
        _ method: String,
        base: String,
        path: String,
        settings: AppSettings,
        session: URLSession,
        csrf: String?,
        json: Any? = nil
    ) async throws -> Any {
        guard let url = URL(string: base + path) else { throw XUIError.invalidURL }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue(csrf, forHTTPHeaderField: "X-CSRF-Token")
        for (k, v) in headers(settings) { request.setValue(v, forHTTPHeaderField: k) }
        if let json {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: json, options: [.sortedKeys])
        }
        let (data, response) = try await session.data(for: request)
        try checkHTTP(response)
        guard let obj = try? JSONSerialization.jsonObject(with: data) else { throw XUIError.invalidResponse }
        if let dict = obj as? [String: Any] {
            if dict["success"] as? Bool == false {
                // A write the panel refused says why in `msg`; keep it for the user.
                let message = JSONValue.string(dict["msg"])
                throw message.isEmpty ? XUIError.invalidResponse : XUIError.rejected(message)
            }
            return dict["obj"] ?? dict
        }
        return obj
    }

    private static func inboundsList(base: String, settings: AppSettings, session: URLSession, csrf: String?) async throws -> [[String: Any]] {
        let raw: Any
        do {
            raw = try await request("GET", base: base, path: "/panel/api/inbounds/list", settings: settings, session: session, csrf: csrf)
        } catch XUIError.http(let code) where [404, 405].contains(code) {
            raw = try await request("POST", base: base, path: "/panel/api/inbounds/list", settings: settings, session: session, csrf: csrf)
        }
        if let arr = raw as? [[String: Any]] { return arr }
        if let arr = raw as? [Any] { return arr.compactMap { $0 as? [String: Any] } }
        if let dict = raw as? [String: Any] {
            let list = dict["list"] ?? dict["obj"]
            if let arr = list as? [[String: Any]] { return arr }
            if let arr = list as? [Any] { return arr.compactMap { $0 as? [String: Any] } }
        }
        throw XUIError.invalidResponse
    }

    /// The online set, or nil when it could not be determined at all.
    ///
    /// The online list is a separate read from the traffic list, and it is the
    /// only thing that says "connected right now". Every failure here used to
    /// be swallowed and rendered as "nobody online", so a dead endpoint looked
    /// exactly like an empty server. Returning nil instead lets the caller say
    /// "unknown" — and fall back to `lastOnline` — instead of lying with a 0.
    /// A request only counts as a determination when it answers with the
    /// shape the panel documents (`obj` as an array of emails); anything else
    /// is a shape we do not understand, not proof of zero online users.
    private static func onlineEmails(
        base: String, settings: AppSettings, session: URLSession, csrf: String?
    ) async -> Set<String>? {
        let paths = [
            ("POST", "/panel/api/clients/onlines"),
            ("POST", "/panel/api/inbounds/onlines"),
            ("GET", "/panel/api/inbounds/onlines"),
            ("GET", "/panel/api/clients/onlines"),
        ]
        func emails(in raw: Any) -> Set<String>? {
            guard raw is [Any] else { return nil }
            var found = Set<String>()
            for item in JSONValue.array(raw) {
                if let s = item as? String, !s.isEmpty { found.insert(s) }
                if let d = item as? [String: Any] {
                    let email = JSONValue.string(d["email"])
                    if !email.isEmpty { found.insert(email) }
                }
            }
            return found
        }
        // The route that answered last time goes first, and a determined
        // answer from it — empty included — is accepted as-is. Without
        // this, "nobody online" probed all four routes on every refresh.
        // A failed or misshapen answer falls through to the full scan.
        if let known = await sessionCache.cached(base: base, settings: settings)?.onlineRoute,
           let raw = try? await request(known.method, base: base, path: known.path, settings: settings, session: session, csrf: csrf),
           let found = emails(in: raw) {
            return found
        }
        var determined: (method: String, path: String, emails: Set<String>)?
        for (method, path) in paths {
            guard let raw = try? await request(method, base: base, path: path, settings: settings, session: session, csrf: csrf),
                  let found = emails(in: raw) else { continue }
            if determined == nil { determined = (method, path, found) }
            if !found.isEmpty {
                determined = (method, path, found)
                break
            }
        }
        guard let determined else { return nil }
        await sessionCache.rememberOnlineRoute(base: base, method: determined.method, path: determined.path)
        return determined.emails
    }

    /// How fresh `lastOnline` must be for a client to count as online when the
    /// live online set could not be read. The app polls about once a minute;
    /// five minutes covers a few missed polls without resurrecting clients
    /// that genuinely went away.
    private static let onlineGraceMillis: Double = 5 * 60 * 1000

    private static func parseClients(inbounds: [[String: Any]], online: Set<String>) -> [Client] {
        var clients: [Client] = []
        for inbound in inbounds {
            let settingsObj = JSONValue.object(inbound["settings"])
            var meta: [String: [String: Any]] = [:]
            for item in JSONValue.array(settingsObj["clients"]) {
                guard let dict = item as? [String: Any] else { continue }
                let email = JSONValue.string(dict["email"])
                if !email.isEmpty { meta[email] = dict }
            }
            let remark = JSONValue.string(inbound["remark"])
            let proto = JSONValue.string(inbound["protocol"])
            let stats = inbound["clientStats"] ?? inbound["client_stats"]
            for item in JSONValue.array(stats) {
                guard let stat = item as? [String: Any] else { continue }
                let email = JSONValue.string(stat["email"])
                let info = meta[email] ?? [:]
                let up = JSONValue.int(stat["up"])
                let down = JSONValue.int(stat["down"])
                // Despite the name, the panel stores `totalGB` in bytes — its own
                // client dialog multiplies the GB field by 1024³ before saving.
                var total = JSONValue.int(stat["total"])
                if total == 0 { total = JSONValue.int(info["totalGB"]) }
                let used = up + down
                var expiry = JSONValue.int(stat["expiryTime"] ?? info["expiryTime"])
                if expiry > 0, expiry < 100_000_000_000 { expiry *= 1000 }
                clients.append(
                    Client(
                        email: email,
                        comment: JSONValue.string(info["comment"]).isEmpty ? email : JSONValue.string(info["comment"]),
                        inbound: remark,
                        protocol: proto,
                        used: used,
                        up: up,
                        down: down,
                        total: total,
                        percent: total > 0 ? Double(used) * 100 / Double(total) : nil,
                        expiryTime: expiry,
                        lastOnline: JSONValue.int(stat["lastOnline"]),
                        online: online.contains(email),
                        enable: JSONValue.bool(stat["enable"] ?? info["enable"], default: true),
                        subId: JSONValue.string(info["subId"]).isEmpty ? nil : JSONValue.string(info["subId"])
                    )
                )
            }
        }
        return clients
    }
}
