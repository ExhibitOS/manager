// SPDX-License-Identifier: Apache-2.0
import AppKit
import ManagerCore
import WebKit
import XCTest
@testable import ManagerApp

@MainActor
final class OrdinaryBakeViewerRetirementTests: XCTestCase {
    private final class NavigationOwner: NSObject, WKNavigationDelegate {}

    private func presentation() throws -> NativeOrdinaryBakeViewerPresentation {
        let data = try JSONSerialization.data(withJSONObject: [
            "viewerId": UUID().uuidString.lowercased(),
            "url": "http://127.0.0.1:21560/index.html",
            "authorization": "Bearer " + String(repeating: "a", count: 32),
            "revisionSha256": String(repeating: "b", count: 64),
        ])
        return NativeOrdinaryBakeViewerPresentation(entry: try JSONDecoder().decode(NativeStaticViewerEntry.self, from: data))
    }

    private func unstartedView(owner: NavigationOwner) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = owner
        return view
    }

    func testNeverMountedRetirementRefusesADeferredViewerMount() async throws {
        let presentation = try presentation()
        let retired = await presentation.retire(until: ContinuousClock.now.advanced(by: .seconds(1)))
        XCTAssertTrue(retired)
        let owner = NavigationOwner()
        let view = unstartedView(owner: owner)
        XCTAssertFalse(presentation.mount(view, delegate: owner))
    }

    func testUnexpectedDismantleCannotCertifyTheMountedViewerReturned() async throws {
        let presentation = try presentation()
        let owner = NavigationOwner()
        let view = unstartedView(owner: owner)
        let unrelated = unstartedView(owner: owner)
        XCTAssertTrue(presentation.mount(view, delegate: owner))
        presentation.dismantled(unrelated)
        XCTAssertFalse(presentation.mount(unrelated, delegate: owner))
        presentation.dismantled(view)
        let retired = await presentation.retire(until: ContinuousClock.now.advanced(by: .seconds(1)))
        XCTAssertFalse(retired)
    }
}
