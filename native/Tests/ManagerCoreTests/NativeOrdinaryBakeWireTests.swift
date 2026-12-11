// SPDX-License-Identifier: Apache-2.0
import XCTest
@testable import ManagerCore

final class NativeOrdinaryBakeWireTests: XCTestCase {
    func testCreditedChunkUsesFrozenKeysAndUnescapedCanonicalBase64() throws {
        let selector = NativeOrdinaryBakeSelector(
            attemptId: try XCTUnwrap(UUID(uuidString: "11111111-1111-4111-8111-111111111111")),
            runtimeGeneration: try XCTUnwrap(UUID(uuidString: "22222222-2222-4222-8222-222222222222")),
            jobId: try XCTUnwrap(UUID(uuidString: "33333333-3333-4333-8333-333333333333"))
        )
        let digest = String(repeating: "a", count: 64)
        let chunk = NativeOrdinaryBakeWire.Capture.rasterChunk(
            baseManifestSHA256: digest, index: 2, offset: 1_048_576, data: Data([255, 255, 255])
        )
        let line = try NativeOrdinaryBakeWire.line(command: "static_export_bake_capture", id: 7, fields: [
            "selection_token": "fixture",
            "ordinaryBake": try NativeOrdinaryBakeWire.json(selector),
            "capture": try chunk.fields(),
        ])
        let expected = #"{"capture":{"baseManifestSha256":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa","data":"////","index":2,"kind":"raster-chunk","offset":1048576},"command":"static_export_bake_capture","id":7,"ordinaryBake":{"attemptId":"11111111-1111-4111-8111-111111111111","jobId":"33333333-3333-4333-8333-333333333333","kind":"ordinary-static-shadow-v1","runtimeGeneration":"22222222-2222-4222-8222-222222222222"},"selection_token":"fixture","version":1}"#
        XCTAssertEqual(line, Data((expected + "\n").utf8))
    }

    func testPlanBytesMustMatchCanonicalBase64LengthSHA256AndUniqueJSON() throws {
        let digest = "e398848a61f020158676ca16bba062c68140e4d068a39df12497f477a20c4f73"
        let base64 = "eyJmaXh0dXJlIjoxfQ=="
        XCTAssertEqual(try NativeOrdinaryBakeWire.readPlan(base64, bytes: 13, sha256: digest),
                       Data(#"{"fixture":1}"#.utf8))
        XCTAssertThrowsError(try NativeOrdinaryBakeWire.readPlan(base64, bytes: 12, sha256: digest))
        XCTAssertThrowsError(try NativeOrdinaryBakeWire.readPlan(base64, bytes: 13, sha256: String(repeating: "a", count: 64)))
        XCTAssertThrowsError(try NativeOrdinaryBakeWire.readPlan(base64 + "\n", bytes: 13, sha256: digest))
        XCTAssertThrowsError(try NativeOrdinaryBakeWire.readPlan(base64, bytes: NativeOrdinaryBakeWire.planLimit + 1,
                                                                sha256: digest))
        let duplicate = "eyJzbG90cyI6W3sibGlnaHQiOjEsImxpXHUwMDY3aHQiOjJ9XX0="
        XCTAssertThrowsError(try NativeOrdinaryBakeWire.readPlan(
            duplicate, bytes: 38, sha256: "448fbc22d5d931103f7319fb0ad37c84acaa09d195f105fdd0f5b34ff4d5eaa6"
        ))
        XCTAssertThrowsError(try NativeOrdinaryBakeWire.readPlan(
            "W10=", bytes: 2, sha256: "4f53cda18c2baa0c0354bb5f9a3ecbe5ed12ab4d8e11ba873c2f11161202b945"
        ))
    }

    func testObserverCookieMustBeCanonicalBase64URLOf32Bytes() {
        let token = String(repeating: "A", count: 43)
        XCTAssertTrue(NativeOrdinaryBakeWire.validObserverCookie(token))
        XCTAssertFalse(NativeOrdinaryBakeWire.validObserverCookie(token + "="))
        XCTAssertFalse(NativeOrdinaryBakeWire.validObserverCookie(String(token.dropLast()) + "B"))
        XCTAssertFalse(NativeOrdinaryBakeWire.validObserverCookie(String(token.dropLast()) + "/"))
        XCTAssertFalse(NativeOrdinaryBakeWire.validObserverCookie("exhibitos_shadow_observer=" + token))
    }

    func testChunkAndCompleteLineBudgetsAreIndependent() throws {
        let digest = String(repeating: "a", count: 64)
        let cap = NativeOrdinaryBakeWire.chunkLimit
        let full = try NativeOrdinaryBakeWire.Capture.rasterChunk(
            baseManifestSHA256: digest, index: 0, offset: 0, data: Data(repeating: 255, count: cap)
        ).fields()
        XCTAssertLessThan(try NativeOrdinaryBakeWire.line(command: "static_export_bake_capture", id: 1,
                                                          fields: ["capture": full]).count, NativeOrdinaryBakeWire.lineLimit)
        XCTAssertThrowsError(try NativeOrdinaryBakeWire.Capture.rasterChunk(
            baseManifestSHA256: digest, index: 0, offset: 0, data: Data(repeating: 255, count: cap + 1)
        ).fields())
        XCTAssertThrowsError(try NativeOrdinaryBakeWire.line(command: "static_export_bake_capture", id: 1,
                                                              fields: ["capture": String(repeating: "a", count: NativeOrdinaryBakeWire.lineLimit)]))
    }
    func testReplyEnvelopeRejectsDuplicateMembersAndNoncanonicalIdentity() throws {
        func data(_ raw: String) -> Data { Data(raw.utf8) }
        XCTAssertNoThrow(try NativeOrdinaryBakeWire.replyEnvelope(data(#"{"version":1,"id":7,"result":{}}"#), id: 7))
        let invalid = [
            #"{"version":1,"id":7,"id":7,"result":{}}"#,
            #"{"version":1,"id":7,"result":{},"result":{}}"#,
            #"{"version":1,"id":7,"result":{"capture":{"kind":"pending","ki\u006ed":"observe"}}}"#,
            #"{"version":1,"id":7,"error":{"code":"NATIVE_TIMEOUT","code":"NATIVE_HELPER_EXITED"}}"#,
            #"{"version":true,"id":7,"result":{}}"#,
            #"{"version":1,"id":7.0,"result":{}}"#,
            #"{"version":1,"id":7e0,"result":{}}"#,
            #"{"version":1,"id":8,"result":{}}"#,
        ]
        for reply in invalid {
            XCTAssertThrowsError(try NativeOrdinaryBakeWire.replyEnvelope(data(reply), id: 7), reply)
        }
        try readyCapabilityFixture()
    }

    private func readyCapabilityFixture() throws {
        let generation = UUID().uuidString.lowercased()
        let manifest = String(repeating: "a", count: 64)
        let ports = ["web": 21553, "api": 21554, "database": 21555]
        let capability = ["kind": NativeOrdinaryBakeSelector.mode, "runtimeGeneration": generation,
                          "runtimeManifestSha256": manifest]
        var status: [String: Any] = [
            "busy": false, "operation": "status", "accountRequired": false,
            "configuration": ["kind": "personal", "ports": ports, "manifestSha256": manifest],
            "runtime": ["jobId": generation, "state": "ready", "ports": ports,
                        "readiness": ["ready": true], "exits": [String: Int](), "logTruncated": false],
        ]
        func supports() throws -> Bool {
            let data = try JSONSerialization.data(withJSONObject: status)
            return try JSONDecoder().decode(NativeHostStatus.self, from: data).supportsOrdinaryBake
        }
        XCTAssertFalse(try supports())
        status["ordinaryBake"] = capability
        XCTAssertTrue(try supports())
        status["ordinaryBake"] = capability.merging(["runtimeGeneration": UUID().uuidString.lowercased()]) { _, wrong in wrong }
        XCTAssertFalse(try supports())
        status["ordinaryBake"] = ["kind": NativeOrdinaryBakeSelector.mode, "runtimeGeneration": generation,
                                 "runtimeManifestSha256": manifest, "extra": "not-advertised"]
        XCTAssertFalse(try supports())
        status["ordinaryBake"] = true
        XCTAssertFalse(try supports())
    }

    func testOriginalCutoffAndInvalidatedOwnerPreventWrites() throws {
        let clock = ContinuousClock()
        let live = NativeOrdinaryBakeLifetime(writeCutoff: clock.now.advanced(by: .seconds(60)))
        let deadline = clock.now.advanced(by: .seconds(60))
        XCTAssertEqual(try live.writeBefore(deadline) { 1 }, 1)
        live.invalidate()
        XCTAssertThrowsError(try live.writeBefore(deadline) { XCTFail("Owner was invalidated"); return 0 })
        let expired = NativeOrdinaryBakeLifetime(writeCutoff: clock.now)
        XCTAssertThrowsError(try expired.writeBefore(deadline) { XCTFail("Original cutoff expired"); return 0 })
    }

    func testNotAllocatedRequiresOriginalSelectorAndNoJobOrReceipt() throws {
        let selector = NativeOrdinaryBakeSelector(attemptId: UUID(), runtimeGeneration: UUID())
        var object: [String: Any] = ["format": 2, "state": "not-allocated", "ordinaryBake": try NativeOrdinaryBakeWire.json(selector)]
        func data() throws -> Data { try JSONSerialization.data(withJSONObject: object) }
        guard case .notAllocated = try NativeOrdinaryBakeWire.StatusReply(data(), selector: selector) else {
            return XCTFail("Expected exact pre-allocation outcome")
        }
        let other = NativeOrdinaryBakeSelector(attemptId: UUID(), runtimeGeneration: UUID())
        XCTAssertThrowsError(try NativeOrdinaryBakeWire.StatusReply(data(), selector: other))
        object["jobId"] = UUID().uuidString.lowercased()
        XCTAssertThrowsError(try NativeOrdinaryBakeWire.StatusReply(data(), selector: selector))
    }

    func testCaptureReturnedIsOnlyAClosedCaptureReply() throws {
        let selector = NativeOrdinaryBakeSelector(attemptId: UUID(), runtimeGeneration: UUID(), jobId: UUID())
        let digest = String(repeating: "a", count: 64)
        var object: DocumentValue = .object([
            "format": .integer(2), "ordinaryBake": NativeOrdinaryBakeWire.scope(selector, hasJob: true),
            "capture": .object(["kind": .string("capture-returned"), "baseManifestSha256": .string(digest)]),
        ])
        guard case .captureReturned(let returnedDigest) = try NativeOrdinaryBakeWire.CaptureReply(object, selector: selector) else {
            return XCTFail("Expected original capture return")
        }
        XCTAssertEqual(returnedDigest, digest)
        var retirement = NativeOrdinaryBakeObserverRetirement(baseManifestSHA256: digest)
        XCTAssertFalse(retirement.hasReturned)
        XCTAssertThrowsError(try retirement.accept(base: digest))
        XCTAssertTrue(try retirement.begin())
        XCTAssertFalse(retirement.hasReturned)
        XCTAssertThrowsError(try retirement.begin())
        XCTAssertThrowsError(try retirement.accept(base: String(repeating: "b", count: 64)))
        XCTAssertFalse(retirement.hasReturned)
        try retirement.accept(base: digest)
        XCTAssertTrue(retirement.hasReturned)
        XCTAssertFalse(try retirement.begin())
        XCTAssertThrowsError(try NativeOrdinaryBakeWire.StatusReply(JSONEncoder().encode(object), selector: selector))
        object["capture"]["extra"] = .bool(true)
        XCTAssertThrowsError(try NativeOrdinaryBakeWire.CaptureReply(object, selector: selector))
    }

    func testOnlyCompletePrivateReceiptCanReportCompletion() throws {
        let job = UUID(), attempt = UUID(), generation = UUID()
        let selector = NativeOrdinaryBakeSelector(attemptId: attempt, runtimeGeneration: generation, jobId: job)
        let publication = UUID().uuidString.lowercased()
        let digest = String(repeating: "a", count: 64)
        let identity: [String: String] = ["device": "1", "inode": "2"]
        var proof: [String: Any] = ["kind": NativeOrdinaryBakeSelector.mode, "settlement": "complete",
                                   "runtimeManifestSha256": digest, "baseManifestSha256": digest,
                                   "bodySha256": digest, "rootIdentity": identity]
        var receipt: [String: Any] = ["publicationId": publication, "revisionSha256": digest,
                                     "indexSha256": digest, "manifestSha256": digest, "files": 1,
                                     "bytes": 1, "output": "/authorized", "ordinaryBake": proof]
        var status: [String: Any] = ["format": 2, "jobId": job.uuidString.lowercased(), "workspaceId": publication,
                                    "tenantId": publication, "principalId": publication, "publicationId": publication,
                                    "revisionSha256": digest, "output": "/authorized", "state": "completed",
                                    "receipt": receipt, "ordinaryBake": try NativeOrdinaryBakeWire.json(
                                        NativeOrdinaryBakeSelector(attemptId: attempt, runtimeGeneration: generation)
                                    )]
        func read() throws -> NativeOrdinaryBakeWire.StatusReply {
            try NativeOrdinaryBakeWire.StatusReply(JSONSerialization.data(withJSONObject: status), selector: selector)
        }
        guard case .completed(_, let completed) = try read() else { return XCTFail("Expected exact complete proof") }
        XCTAssertEqual(completed.rootInode, 2)
        proof["settlement"] = "absent"
        receipt["ordinaryBake"] = proof
        status["receipt"] = receipt
        XCTAssertThrowsError(try read())
        proof["settlement"] = "complete"
        proof["rootIdentity"] = ["device": "1", "inode": "02"]
        receipt["ordinaryBake"] = proof
        status["receipt"] = receipt
        XCTAssertThrowsError(try read())
        status["state"] = "cancelled"
        status["receipt"] = NSNull()
        status["errorCode"] = "NATIVE_STATIC_CANCELLED"
        guard case .cancelled = try read() else { return XCTFail("Expected exact cancellation proof") }
        status["errorCode"] = "NATIVE_TIMEOUT"
        XCTAssertThrowsError(try read())
        status["errorCode"] = "NATIVE_STATIC_CANCELLED"
        status.removeValue(forKey: "receipt")
        XCTAssertThrowsError(try read())
    }

}
