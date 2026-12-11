// SPDX-License-Identifier: Apache-2.0
import XCTest
@testable import ManagerCore

final class NativeOrdinaryBakeViewerWireTests: XCTestCase {
    func testViewerOpenUsesTheBakeJobAndCloseUsesTheReturnedViewerID() throws {
        let attempt = UUID(), generation = UUID(), job = UUID(), viewer = UUID()
        let scope = NativeOrdinaryBakeSelector(attemptId: attempt, runtimeGeneration: generation, jobId: job)
        let open = NativeOrdinaryBakeWire.ViewerOperation.open
        let close = NativeOrdinaryBakeWire.ViewerOperation.close(viewerId: viewer.uuidString.lowercased())
        XCTAssertEqual(open.command, "static_viewer_open")
        XCTAssertEqual(try open.identifier(for: scope), job.uuidString.lowercased())
        XCTAssertEqual(close.command, "static_viewer_close")
        XCTAssertEqual(try close.identifier(for: scope), viewer.uuidString.lowercased())
        let missingJob = NativeOrdinaryBakeSelector(attemptId: attempt, runtimeGeneration: generation)
        XCTAssertThrowsError(try open.identifier(for: missingJob))
        XCTAssertThrowsError(try close.identifier(for: missingJob))
    }

    func testViewerAllowsOnlyDedicatedDrainAfterTheEntireLineWasSent() {
        let identifier = UUID().uuidString.lowercased()
        let other = UUID().uuidString.lowercased()
        let viewer = NativeOrdinaryBakeWire.LineOwner.viewer(identifier)
        let selector = NativeOrdinaryBakeWire.LineOwner.selector

        XCTAssertTrue(selector.permitsSelectorContinuation)
        XCTAssertFalse(viewer.permitsSelectorContinuation)
        XCTAssertFalse(selector.permitsViewerReplyDrain(identifier: identifier, written: 48, lineBytes: 48))
        XCTAssertFalse(viewer.permitsViewerReplyDrain(identifier: identifier, written: 24, lineBytes: 48))
        XCTAssertFalse(viewer.permitsViewerReplyDrain(identifier: identifier, written: 0, lineBytes: 0))
        XCTAssertFalse(viewer.permitsViewerReplyDrain(identifier: other, written: 48, lineBytes: 48))
        XCTAssertTrue(viewer.permitsViewerReplyDrain(identifier: identifier, written: 48, lineBytes: 48))
    }

    func testViewerReplyAdmitsOnlyThePrivateEntryAndClosedTrue() throws {
        let revision = String(repeating: "a", count: 64)
        let viewer = UUID().uuidString.lowercased()
        var fields: [String: DocumentValue] = [
            "viewerId": .string(viewer), "url": .string("http://127.0.0.1:21560/index.html"),
            "authorization": .string("Bearer " + String(repeating: "f", count: 32)),
            "revisionSha256": .string(revision),
        ]
        func entry() throws -> NativeStaticViewerEntry {
            let value = DocumentValue.object(fields)
            return try NativeOrdinaryBakeWire.viewerEntry(value, data: JSONEncoder().encode(value))
        }
        XCTAssertEqual(try entry().id, viewer)
        fields["url"] = .string("http://127.0.0.1:21560/index.html?redirect=1")
        XCTAssertThrowsError(try entry())
        fields["url"] = .string("http://127.0.0.1:21560/index.html")
        fields["authorization"] = .string("Bearer " + String(repeating: "z", count: 32))
        XCTAssertThrowsError(try entry())

        XCTAssertNoThrow(try NativeOrdinaryBakeWire.verifyViewerClose(.object(["closed": .bool(true)])))
        XCTAssertThrowsError(try NativeOrdinaryBakeWire.verifyViewerClose(.object(["closed": .integer(1)])))
        XCTAssertThrowsError(try NativeOrdinaryBakeWire.verifyViewerClose(.object(["closed": .bool(false)])))
        XCTAssertThrowsError(try NativeOrdinaryBakeWire.verifyViewerClose(.null))
    }
}
