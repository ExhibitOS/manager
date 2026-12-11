// SPDX-License-Identifier: Apache-2.0
import AppKit
import CryptoKit
import Foundation
import WebKit

/// A fresh App-owned document for one independent plan or one raster. The
/// Worker listener remains live until every document has positively retired.
@MainActor
final class NativeOrdinaryBakeView: NSObject, WKNavigationDelegate {
    enum Failure: Error {
        case invalidInput, unavailable, invalidReply, timeout, planAbsent, retirementUnconfirmed
    }

    struct Slot: Sendable {
        let quality: String
        let light: String
        let width: Int
        let height: Int
        let planJSON: String
    }

    struct Returned: Sendable {
        let generation: String
        let bytes: Data
        let digest: String
        fileprivate init(generation: String, bytes: Data, digest: String) {
            self.generation = generation
            self.bytes = bytes
            self.digest = digest
        }
    }

    private var startedView = false
    private var spent = false

    @MainActor
    private final class PreparationWait<Value> {
        var continuation: CheckedContinuation<Void, Never>?
        var timer: Task<Void, Never>?
        private var result: Result<Value, Error>?

        @discardableResult
        func finish(_ result: Result<Value, Error>) -> Bool {
            guard let continuation else { return false }
            self.continuation = nil
            self.result = result
            timer?.cancel()
            timer = nil
            continuation.resume()
            return true
        }

        func takeValue() throws -> Value {
            guard let result else { throw Failure.unavailable }
            self.result = nil
            return try result.get()
        }
    }

    @MainActor
    private final class PreparationRule {
        let store: WKContentRuleListStore
        let identifier = "ExhibitOSPrivateShadow-" + UUID().uuidString
        private var removing = false

        init(store: WKContentRuleListStore) {
            self.store = store
        }

        func compile(_ json: String) async throws -> WKContentRuleList {
            let rule: WKContentRuleList? = try await store.compileContentRuleList(
                forIdentifier: identifier, encodedContentRuleList: json
            )
            guard let rule, rule.identifier == identifier else { throw Failure.invalidReply }
            return rule
        }

        func remove() async throws {
            guard !removing else { throw Failure.unavailable }
            removing = true
            try await store.removeContentRuleList(forIdentifier: identifier)
        }

        func discard() {
            guard !removing else { return }
            removing = true
            // Late completion can only discard this positively identified
            // rule. Its callback neither resumes the owner nor starts work.
            store.removeContentRuleList(forIdentifier: identifier) { _ in }
        }
    }

    private let offer: NativeOrdinaryBakeWire.ObserverOffer
    private let lifetime: NativeOrdinaryBakeLifetime
    private let current: @MainActor () -> Bool
    private let generation = UUID().uuidString.lowercased()
    private let slot: Slot?
    private static let chunkBytes = 49_152
    private static let module = "/__exhibitos/owner-shadow-renderer.js"
    private var view: WKWebView?
    private var page: URL?
    private var retiring = false
    private var failed = false
    private var pending: (UUID, CheckedContinuation<Data, Error>)?
    private var issuedCallbacks: Set<UUID> = []
    private(set) var retired = false

    init(offer: NativeOrdinaryBakeWire.ObserverOffer, lifetime: NativeOrdinaryBakeLifetime, slot: Slot? = nil,
         current: @escaping @MainActor () -> Bool) {
        self.offer = offer
        self.lifetime = lifetime
        self.slot = slot
        self.current = current
        super.init()
    }

    private var source: [String: String] {
        ["publicationId": offer.source.publicationId, "revisionSha256": offer.source.revisionSHA256,
         "indexSha256": offer.source.indexSHA256, "bodySha256": offer.source.bodySHA256]
    }

    func readAndRetire() async throws -> Returned {
        guard !spent else { throw Failure.invalidInput }
        spent = true
        let result: Result<(Data, String), Error>
        do {
            try await prepare(page: admittedPage())
            if let slot { result = .success(try await readCapture(slot)) }
            else { result = .success(try await readPlan()) }
        } catch { result = .failure(error) }

        retired = try await retireView()
        guard retired else { throw Failure.retirementUnconfirmed }
        try Task.checkCancellation()
        guard ContinuousClock.now < lifetime.writeCutoff, lifetime.isCurrent, current() else { throw Failure.unavailable }
        let (bytes, digest) = try result.get()
        return Returned(generation: generation, bytes: bytes, digest: digest)
    }

    private func readCapture(_ slot: Slot) async throws -> (Data, String) {
        let quality = slot.quality
        let bytes = 4 * slot.width * slot.height
        let prefix = "const api=await import('" + Self.module + "');"
        let declaration = try await evaluate(
            prefix + "return await api.startOwnedStaticShadowWebKitCapture({generation,plan:JSON.parse(planJSON),browserLimit});",
            ["generation": generation, "planJSON": slot.planJSON, "browserLimit": 64 * 1024 * 1024],
            timeout: .seconds(45)
        )
        try requireCurrent()
        guard let reply = declaration as? [String: Any],
              Set(reply.keys) == ["status", "generation", "source", "manifestSha256", "light",
                                  "quality", "width", "height", "bytes", "sha256"],
              reply["status"] as? String == "captured", reply["generation"] as? String == generation,
              reply["source"] as? [String: String] == source,
              reply["manifestSha256"] as? String == offer.baseManifestSHA256,
              reply["light"] as? String == slot.light, reply["quality"] as? String == quality,
              reply["width"] as? Int == slot.width, reply["height"] as? Int == slot.height,
              reply["bytes"] as? Int == bytes, let digest = reply["sha256"] as? String, Self.isSHA(digest)
        else { throw Failure.invalidReply }
        let pixels = try await readChunks(bytes: bytes, digest: digest,
            script: prefix + "return await api.readOwnedStaticShadowWebKitChunk(generation,offset);")
        return (pixels, digest)
    }

    private func readPlan() async throws -> (bytes: Data, sha256: String) {
        let prefix = "const api=await import('" + Self.module + "');"
        let raw = try await evaluate(
            prefix + "return await api.startOwnedStaticShadowWebKitPlan({generation,source,manifestSha256});",
            ["generation": generation, "source": source, "manifestSha256": offer.baseManifestSHA256],
            timeout: .seconds(45)
        )
        try requireCurrent()
        let pins: Set<String> = ["generation", "source", "manifestSha256", "status"]
        guard let reply = raw as? [String: Any], reply["generation"] as? String == generation,
              reply["source"] as? [String: String] == source,
              reply["manifestSha256"] as? String == offer.baseManifestSHA256
        else { throw Failure.invalidReply }
        if reply["status"] as? String == "absent" { throw Failure.planAbsent }
        guard reply["status"] as? String == "planned", Set(reply.keys) == pins.union(["bytes", "sha256"]),
              let bytes = reply["bytes"] as? Int, (1...2 * 1024 * 1024).contains(bytes),
              let digest = reply["sha256"] as? String, Self.isSHA(digest)
        else { throw Failure.invalidReply }
        let data = try await readChunks(bytes: bytes, digest: digest,
            script: prefix + "return await api.readOwnedStaticShadowWebKitPlanChunk(generation,offset);")
        return (data, digest)
    }

    private func admittedPage() throws -> URL {
        let origin = offer.origin
        let cookie = offer.cookie
        let parts = URLComponents(url: origin, resolvingAgainstBaseURL: false)
        guard let port = parts?.port, (1024...65_535).contains(port),
              origin.absoluteString == "http://127.0.0.1:\(port)",
              NativeOrdinaryBakeWire.validObserverCookie(cookie),
              let page = URL(string: origin.absoluteString + "/")
        else { throw Failure.invalidInput }
        return page
    }

    private static func isSHA(_ value: String?) -> Bool {
        guard let value, value.utf8.count == 64 else { return false }
        return value.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
    }

    private func requireCurrent() throws {
        try Task.checkCancellation()
        guard ContinuousClock.now < lifetime.writeCutoff else { throw Failure.timeout }
        guard lifetime.isCurrent, current(), !failed, !retiring else { throw Failure.unavailable }
    }

    private func prepare(page: URL) async throws {
        try requireCurrent()
        _ = NSApplication.shared
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        config.preferences.inactiveSchedulingPolicy = .none
        let originPattern = NSRegularExpression.escapedPattern(for: offer.origin.absoluteString)
        var rules: [[String: [String: Any]]] = [
            ["trigger": ["url-filter": ".*"], "action": ["type": "block"]],
            ["trigger": ["url-filter": "^" + originPattern + "/"],
             "action": ["type": "ignore-previous-rules"]],
        ]
        if slot != nil {
            let hex = "[0-9a-f]"
            let uuidV4 = [
                String(repeating: hex, count: 8), String(repeating: hex, count: 4),
                "4" + String(repeating: hex, count: 3), "[89ab]" + String(repeating: hex, count: 3),
                String(repeating: hex, count: 12),
            ].joined(separator: "-")
            rules.append([
                "trigger": ["url-filter": "^blob:" + originPattern + "/" + uuidV4 + "$",
                            "url-filter-is-case-sensitive": true],
                "action": ["type": "ignore-previous-rules"],
            ])
        }
        let json = String(decoding: try JSONSerialization.data(withJSONObject: rules), as: UTF8.self)
        let defaultStore: WKContentRuleListStore? = WKContentRuleListStore.default()
        guard let defaultStore else { throw Failure.unavailable }
        let entry = PreparationRule(store: defaultStore)
        let rule = try await awaitPreparation({ try await entry.compile(json) }, discard: { _ in entry.discard() })
        defer { entry.discard() }
        try requireCurrent()
        try await awaitPreparation { try await entry.remove() }
        try requireCurrent()
        config.userContentController.add(rule)
        let cookieField = "exhibitos_shadow_observer=" + offer.cookie + "; Path=/; HttpOnly; SameSite=Strict"
        guard let cookie = HTTPCookie.cookies(withResponseHeaderFields: ["Set-Cookie": cookieField], for: page).first,
              cookie.isHTTPOnly, cookie.path == "/", cookie.domain == "127.0.0.1"
        else { throw Failure.invalidInput }
        try requireCurrent()
        let dataStore = config.websiteDataStore
        try await awaitPreparation { await dataStore.httpCookieStore.setCookie(cookie) }
        try requireCurrent()
        let web = WKWebView(frame: NSRect(x: 0, y: 0, width: 256, height: 256), configuration: config)
        self.page = page
        self.view = web
        web.navigationDelegate = self
        let request = URLRequest(url: page, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        guard web.load(request) != nil else { throw Failure.unavailable }
        startedView = true
        let deadline = min(lifetime.writeCutoff, ContinuousClock.now.advanced(by: .seconds(20)))
        while web.isLoading || web.url != page {
            try requireCurrent()
            guard ContinuousClock.now < deadline else { throw Failure.timeout }
            try await Task.sleep(for: .milliseconds(25))
        }
        try requireCurrent()
    }

    private func awaitPreparation<Value>(
        _ operation: @escaping @MainActor () async throws -> Value,
        discard: @escaping @MainActor (Value) -> Void = { _ in }
    ) async throws -> Value {
        try requireCurrent()
        let wait = PreparationWait<Value>()
        let clock = ContinuousClock()
        let cutoff = lifetime.writeCutoff
        await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                wait.continuation = continuation
                guard !Task.isCancelled else {
                    wait.finish(.failure(CancellationError()))
                    return
                }
                wait.timer = Task { @MainActor in
                    do { try await clock.sleep(until: cutoff) } catch { return }
                    wait.finish(.failure(Failure.timeout))
                }
                // WebKit's async imports wait for platform callbacks that may
                // outlive this wait. The original task owns any late value.
                Task { @MainActor in
                    guard wait.continuation != nil else { return }
                    do {
                        try requireCurrent()
                        let value = try await operation()
                        do {
                            try requireCurrent()
                            if !wait.finish(.success(value)) { discard(value) }
                        } catch {
                            wait.finish(.failure(error))
                            discard(value)
                        }
                    } catch {
                        wait.finish(.failure(error))
                    }
                }
            }
        } onCancel: {
            Task { @MainActor in
                wait.finish(.failure(CancellationError()))
            }
        }
        return try wait.takeValue()
    }

    private func readChunks(
        bytes totalBytes: Int, digest: String, script: String
    ) async throws -> Data {
        var data = Data(capacity: totalBytes)
        var complete = false
        defer { if !complete { data.resetBytes(in: 0..<data.count) } }
        for offset in stride(from: 0, to: totalBytes, by: Self.chunkBytes) {
            try requireCurrent()
            let expected = min(Self.chunkBytes, totalBytes - offset)
            let arguments: [String: Any] = ["generation": generation, "offset": offset]
            let rawChunk = try await evaluate(
                script, arguments, timeout: .seconds(2), isChunkReply: true
            )
            try requireCurrent()
            guard let chunk = rawChunk as? [String: Any],
                  Set(chunk.keys) == ["generation", "offset", "bytes", "base64"],
                  chunk["generation"] as? String == generation,
                  chunk["offset"] as? Int == offset, chunk["bytes"] as? Int == expected,
                  let encoded = chunk["base64"] as? String, encoded.utf8.count == ((expected + 2) / 3) * 4,
                  var decoded = Data(base64Encoded: encoded), decoded.count == expected
            else { throw Failure.invalidReply }
            if decoded.base64EncodedString() != encoded {
                decoded.resetBytes(in: 0..<decoded.count)
                throw Failure.invalidReply
            }
            data.append(decoded)
            decoded.resetBytes(in: 0..<decoded.count)
        }
        guard SHA256.hash(data: data).map({ String(format: "%02x", $0) }).joined() == digest
        else { throw Failure.invalidReply }
        complete = true
        return data
    }

    private func evaluate(
        _ script: String, _ values: [String: Any], timeout: Duration, isChunkReply: Bool = false
    ) async throws -> Any? {
        guard let web = view, pending == nil else { throw Failure.unavailable }
        let id = UUID()
        let clock = ContinuousClock()
        let operationDeadline = clock.now.advanced(by: timeout)
        let cutoff = retiring ? operationDeadline : min(operationDeadline, lifetime.writeCutoff)
        guard clock.now < cutoff else { throw Failure.timeout }
        let timer = Task { @MainActor [weak self] in
            do { try await clock.sleep(until: cutoff) } catch { return }
            self?.finish(id, .failure(Failure.timeout))
        }
        defer { timer.cancel() }
        let data: Data = try await withCheckedThrowingContinuation { continuation in
            do {
                if !retiring { try requireCurrent() }
            } catch {
                continuation.resume(throwing: error)
                return
            }
            pending = (id, continuation)
            // Local timeout or process failure only resolves the waiter. The
            // original WebKit callback alone can clear this issued identity.
            issuedCallbacks.insert(id)
            web.callAsyncJavaScript(script, arguments: values, in: nil, in: .page) { [weak self] result in
                guard let self else { return }
                if self.issuedCallbacks.remove(id) == nil { return }
                self.finish(id, result, isChunkReply: isChunkReply)
            }
        }
        guard clock.now < cutoff else { throw Failure.timeout }
        return try JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)
    }

    private func finish(_ id: UUID, _ result: Result<Any, Error>, isChunkReply: Bool = false) {
        guard let (expected, continuation) = pending, id == expected else { return }
        pending = nil
        continuation.resume(with: result.flatMap { value in
            do {
                // A full Base64 chunk fits the same cap without escaping its slashes.
                var options: JSONSerialization.WritingOptions = .fragmentsAllowed
                if isChunkReply { options.insert(.withoutEscapingSlashes) }
                let data = try JSONSerialization.data(withJSONObject: value, options: options)
                guard data.count <= 70_000 else { return .failure(Failure.invalidReply) }
                return .success(data)
            } catch {
                return .failure(Failure.invalidReply)
            }
        })
    }

    private func retireView() async throws -> Bool {
        guard let web = view else { return false }
        retiring = true
        let prefix = "const api=await import('" + Self.module + "');"
        let close = slot == nil
            ? "return await api.closeOwnedStaticShadowWebKitPlan(generation);"
            : "return await api.closeOwnedStaticShadowWebKitCapture(generation);"
        let reply = try? await evaluate(prefix + close,
                                        ["generation": generation], timeout: .seconds(5))
        let acknowledged = reply as? [String: String] == ["status": "retired", "generation": generation]
        web.stopLoading()
        web.loadHTMLString("<!doctype html><title>exhibitos-shadow-retired</title>", baseURL: nil)
        let deadline = ContinuousClock.now.advanced(by: .seconds(2))
        while web.isLoading && ContinuousClock.now < deadline {
            await pauseForRetirement()
        }
        let blank = try? await evaluate(
            "return location.href === 'about:blank' && document.title === 'exhibitos-shadow-retired';",
            [:], timeout: .seconds(2)
        )
        web.stopLoading()
        web.navigationDelegate = nil
        web.configuration.userContentController.removeAllContentRuleLists()
        view = nil
        page = nil
        guard startedView, acknowledged, blank as? Bool == true, pending == nil,
              issuedCallbacks.isEmpty, !failed else {
            throw Failure.retirementUnconfirmed
        }
        // The view was created only after all three preparation waits returned
        // positively. This witness describes teardown even for a failed read.
        return true
    }

    private func pauseForRetirement() async {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(25)) { continuation.resume() }
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard webView === view, action.targetFrame?.isMainFrame == true else { return .cancel }
        let url = action.request.url
        let allowed = retiring
            ? url?.absoluteString == "about:blank"
            : url == page && action.request.httpMethod == "GET"
        return allowed ? .allow : .cancel
    }

    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse) async -> WKNavigationResponsePolicy {
        guard webView === view, response.isForMainFrame else { return .cancel }
        if retiring { return response.response.url?.absoluteString == "about:blank" ? .allow : .cancel }
        guard let http = response.response as? HTTPURLResponse, http.url == page, http.statusCode == 200 else {
            failed = true
            return .cancel
        }
        return .allow
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        guard webView === view else { return }
        failed = true
        if let (id, _) = pending { finish(id, .failure(Failure.unavailable)) }
    }
}
