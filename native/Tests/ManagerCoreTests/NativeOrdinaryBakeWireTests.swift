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

    func testPlanBytesMustMatchCanonicalBase64LengthAndSHA256() throws {
        let digest = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        XCTAssertEqual(try NativeOrdinaryBakeWire.readPlan("YWJj", bytes: 3, sha256: digest), Data("abc".utf8))
        XCTAssertThrowsError(try NativeOrdinaryBakeWire.readPlan("YWJj", bytes: 2, sha256: digest))
        XCTAssertThrowsError(try NativeOrdinaryBakeWire.readPlan("YWJk", bytes: 3, sha256: digest))
        XCTAssertThrowsError(try NativeOrdinaryBakeWire.readPlan("YWJj\n", bytes: 3, sha256: digest))
        XCTAssertThrowsError(try NativeOrdinaryBakeWire.readPlan("YWJj", bytes: NativeOrdinaryBakeWire.planLimit + 1, sha256: digest))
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
}
