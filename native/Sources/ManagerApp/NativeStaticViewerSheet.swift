// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import WebKit
import ManagerCore

@MainActor
final class NativeOrdinaryBakeViewerPresentation: Identifiable {
    private enum Phase { case unmounted, mounted, retiring, detaching, returned, held }

    let entry: NativeStaticViewerEntry
    nonisolated let id: String

    private var phase = Phase.unmounted
    private var view: WKWebView?
    private weak var delegate: (any WKNavigationDelegate)?
    private var retirementNavigation: WKNavigation?
    private var retirementCutoff: ContinuousClock.Instant?

    init(entry: NativeStaticViewerEntry) {
        self.entry = entry
        self.id = entry.id
    }

    var isRetiring: Bool { phase == .retiring }
    var hasReturned: Bool { phase == .returned }

    // Only the never-mounted case is eligible for withdrawal when the
    // presenting window disappears. A late view factory cannot mount it.
    func withdrawBeforeMount() -> Bool {
        guard phase == .unmounted else { return false }
        phase = .returned
        return true
    }

    func mount(_ web: WKWebView, delegate: any WKNavigationDelegate) -> Bool {
        guard phase == .unmounted, view == nil, web.navigationDelegate === delegate else { return false }
        view = web
        self.delegate = delegate
        phase = .mounted
        return true
    }

    /// The unmounted case is also one-use: a late SwiftUI factory cannot
    /// start navigation once local retirement has been positively recorded.
    func retire(until deadline: ContinuousClock.Instant) async -> Bool {
        switch phase {
        case .unmounted:
            return withdrawBeforeMount()
        case .mounted:
            guard let view, let delegate, view.navigationDelegate === delegate else {
                phase = .held
                return false
            }
            guard ContinuousClock.now < deadline else { phase = .held; return false }
            retirementCutoff = deadline
            phase = .retiring
            view.stopLoading()
            retirementNavigation = view.loadHTMLString("<!doctype html><title></title>", baseURL: nil)
            guard retirementNavigation != nil else {
                phase = .held
                return false
            }
        case .retiring:
            break
        case .returned:
            return true
        case .detaching, .held:
            return false
        }
        while phase == .retiring, ContinuousClock.now < deadline {
            do { try await Task.sleep(for: .milliseconds(20)) }
            catch { phase = .held; return false }
        }
        if phase != .returned { phase = .held }
        return phase == .returned
    }

    func finished(_ web: WKWebView, _ navigation: WKNavigation?) {
        guard phase == .retiring, web === view, let retirementNavigation,
              navigation === retirementNavigation, web.url?.absoluteString == "about:blank",
              let cutoff = retirementCutoff, ContinuousClock.now < cutoff,
              let delegate, web.navigationDelegate === delegate else { return }
        phase = .detaching
        web.stopLoading()
        web.navigationDelegate = nil
        web.configuration.userContentController.removeAllUserScripts()
        web.removeFromSuperview()
        guard web.window == nil, web.superview == nil, web.navigationDelegate == nil else {
            phase = .held
            return
        }
        self.retirementNavigation = nil
        retirementCutoff = nil
        view = nil
        self.delegate = nil
        phase = .returned
    }

    func dismantled(_ web: WKWebView) {
        if web === view, phase != .detaching, phase != .returned { phase = .held }
    }
}

struct NativeStaticViewerSheet: View {
    let entry: NativeStaticViewerEntry
    let close: () -> Void
    var ordinaryBake: NativeOrdinaryBakeViewerPresentation? = nil
    @State private var failed = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("내보낸 전시").font(.headline)
                Text("리비전 " + String(entry.revisionSha256.prefix(12)))
                    .foregroundStyle(.secondary)
                    .help(entry.revisionSha256)
                Spacer()
                Button("닫기", action: close).keyboardShortcut(.cancelAction)
            }
            .padding()
            Divider()
            StaticViewerWebView(entry: entry, failed: $failed, ordinaryBake: ordinaryBake)
                .overlay {
                    if failed {
                        ContentUnavailableView("내보낸 전시를 열 수 없습니다", systemImage: "exclamationmark.triangle",
                            description: Text("창을 닫고 저장 폴더의 파일을 확인한 뒤 다시 여세요."))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(.background)
                    }
                }
        }
        .frame(minWidth: 700, idealWidth: 1000, minHeight: 440, idealHeight: 700)
    }
}

private struct StaticViewerWebView: NSViewRepresentable {
    let entry: NativeStaticViewerEntry
    @Binding var failed: Bool
    let ordinaryBake: NativeOrdinaryBakeViewerPresentation?

    func makeCoordinator() -> Coordinator {
        Coordinator(origin: entry.url, failed: $failed, ordinaryBake: ordinaryBake)
    }

    func makeNSView(context: NSViewRepresentableContext<StaticViewerWebView>) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        let scope = [entry.url.deletingLastPathComponent().absoluteString, entry.authorization]
        guard let data = try? JSONEncoder().encode(scope) else {
            Task { @MainActor in failed = true }
            return WKWebView(frame: .zero, configuration: configuration)
        }
        let script = Self.fetchAuthorization + "(" + String(decoding: data, as: UTF8.self) + ");"
        configuration.userContentController.addUserScript(WKUserScript(
            source: script, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: .page))
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = context.coordinator
        if let ordinaryBake, !ordinaryBake.mount(view, delegate: context.coordinator) {
            view.navigationDelegate = nil
            configuration.userContentController.removeAllUserScripts()
            return view
        }
        var request = URLRequest(url: entry.url, cachePolicy: .reloadIgnoringLocalCacheData)
        request.setValue(entry.authorization, forHTTPHeaderField: "Authorization")
        view.load(request)
        return view
    }

    // The exported Viewer deliberately omits cookies on static data fetches.
    // Supply only the ephemeral preview credential and keep that fetch policy.
    private static let fetchAuthorization = #"""
    ((scope) => {
        const origin = new URL(scope[0]).origin;
        if (location.origin !== origin) return;
        const fetchOriginal = window.fetch.bind(window);
        window.fetch = (input, options) => {
            const request = input instanceof Request ? input : null;
            const method = options?.method ?? request?.method ?? "GET";
            const credentials = options?.credentials ?? request?.credentials;
            if (credentials !== "omit" || !["GET", "HEAD"].includes(method.toUpperCase())) {
                return fetchOriginal(input, options);
            }
            let url;
            try { url = new URL(request?.url ?? input, document.baseURI); }
            catch { return fetchOriginal(input, options); }
            if (url.origin !== origin || url.username || url.password || url.search || url.hash) {
                return fetchOriginal(input, options);
            }
            const read = new Request(input, options);
            const headers = new Headers(read.headers);
            headers.set("Authorization", scope[1]);
            return fetchOriginal(new Request(read, {headers, redirect: "error"}));
        };
    })
    """#

    func updateNSView(_ view: WKWebView, context: NSViewRepresentableContext<StaticViewerWebView>) {}
    static func dismantleNSView(_ view: WKWebView, coordinator: Coordinator) {
        coordinator.ordinaryBake?.dismantled(view)
        view.navigationDelegate = nil
        view.stopLoading()
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate {
        private let origin: URL
        @Binding private var failed: Bool
        let ordinaryBake: NativeOrdinaryBakeViewerPresentation?

        init(origin: URL, failed: Binding<Bool>, ordinaryBake: NativeOrdinaryBakeViewerPresentation?) {
            self.origin = origin
            self.ordinaryBake = ordinaryBake
            _failed = failed
        }

        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
            if ordinaryBake?.isRetiring == true {
                return action.targetFrame?.isMainFrame == true && action.request.url?.absoluteString == "about:blank" ? .allow : .cancel
            }
            guard action.targetFrame?.isMainFrame == true, let url = action.request.url,
                  url.scheme == origin.scheme, url.host == origin.host, url.port == origin.port,
                  url.path == origin.path || url.path == "/" else { return .cancel }
            return .allow
        }

        func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse) async -> WKNavigationResponsePolicy {
            if ordinaryBake?.isRetiring == true {
                return response.isForMainFrame && response.response.url?.absoluteString == "about:blank" ? .allow : .cancel
            }
            guard let http = response.response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                failed = true
                return .cancel
            }
            return .allow
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            ordinaryBake?.finished(webView, navigation)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            if (error as NSError).code != NSURLErrorCancelled { failed = true }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            if (error as NSError).code != NSURLErrorCancelled { failed = true }
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { failed = true }
    }
}
