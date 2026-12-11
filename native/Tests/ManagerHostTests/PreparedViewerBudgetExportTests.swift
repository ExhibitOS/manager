// SPDX-License-Identifier: Apache-2.0
import XCTest
import ManagerCore
@testable import ManagerApp

@MainActor
final class PreparedViewerBudgetExportTests: XCTestCase {
    func testOrdinaryExportInspectsItsPublicationAndContinuesWithWarningsOrUnavailableResult() async throws {
        let publicationId = "44444444-4444-4444-8444-444444444444"
        let revision = String(repeating: "a", count: 64)
        let output = URL(fileURLWithPath: "/private/tmp/viewer-budget-export-fixture")
        let wire: [String: String] = ["publicationId": publicationId, "revisionSha256": revision,
            "publicUrl": "/p/" + publicationId, "publishedAt": "2026-11-16T14:00:00Z", "status": "published"]
        let publication = try JSONDecoder().decode(NativePublication.self, from: JSONEncoder().encode(wire))
        let owner = StaticExportOwner(workspaceId: publicationId, tenantId: publicationId, principalId: publicationId)
        func terminal(privateEditor: Bool) throws -> NativeStaticExportStatus {
            try JSONDecoder().decode(NativeStaticExportStatus.self, from: JSONSerialization.data(withJSONObject: [
                "format": 1, "jobId": publicationId, "workspaceId": owner.workspaceId, "tenantId": owner.tenantId,
                "principalId": owner.principalId, "publicationId": publicationId, "revisionSha256": revision,
                "output": output.path, "state": "completed", "privateEditor": privateEditor,
                "receipt": ["publicationId": publicationId, "revisionSha256": revision, "output": output.path,
                            "indexSha256": revision, "manifestSha256": revision, "files": 1, "bytes": 1],
            ]))
        }
        let warning: DocumentValue = .object(["estimates": .object(["wholeExhibition":
            .object(["evaluation": .object(["status": .string("admission-exceeded")])])])])
        let model = StaticExportModel()
        var events: [String] = []
        await model.connect(runtimeGeneration: { publicationId }, mayStart: { true }, read: { nil }, start: { id, destination, privateEditor in
            XCTAssertEqual(id, publicationId)
            XCTAssertEqual(destination, output)
            events.append(privateEditor ? "private" : "export")
            return try terminal(privateEditor: privateEditor)
        }, cancel: { nil }, openPreview: { _ in throw BridgeFailure("NATIVE_STATIC_VIEWER_UNAVAILABLE") }, closePreview: { _ in })
        await model.export(publication, to: output, owner: owner, privateEditor: false, isCurrent: { true }, inspectBudget: {
            events.append("inspect")
            return warning
        })
        XCTAssertEqual(events, ["inspect", "export"])
        XCTAssertEqual(model.budgetInspection(for: publication).report, warning)

        await model.export(publication, to: output, owner: owner, privateEditor: false, isCurrent: { true }, inspectBudget: {
            events.append("mismatch")
            throw AuthoringFailure("VIEWER_BUDGET_ANALYSIS_STALE")
        })
        XCTAssertEqual(events, ["inspect", "export", "mismatch", "export"])
        XCTAssertTrue(model.budgetInspection(for: publication).attempted)
        XCTAssertNil(model.budgetInspection(for: publication).report)
        let changed = try JSONDecoder().decode(NativePublication.self,
            from: JSONEncoder().encode(wire.merging(["revisionSha256": String(repeating: "b", count: 64)]) { _, new in new }))
        XCTAssertFalse(model.budgetInspection(for: changed).attempted)

        await model.export(publication, to: output, owner: owner, privateEditor: true, isCurrent: { true }, inspectBudget: { XCTFail("Private export"); return .null })
        XCTAssertEqual(events.last, "private")

        var current = true
        await model.export(publication, to: output, owner: owner, privateEditor: false, isCurrent: { current }, inspectBudget: {
            events.append("source-changed")
            current = false
            throw AuthoringFailure("VIEWER_BUDGET_ANALYSIS_STALE")
        })
        XCTAssertEqual(events.last, "source-changed")
        XCTAssertEqual(model.failure?.code, "NATIVE_PUBLICATION_STATE_CHANGED")
        XCTAssertFalse(model.budgetInspection(for: publication).attempted)

        await model.export(publication, to: output, owner: owner, privateEditor: false, isCurrent: { true }, inspectBudget: {
            events.append("interrupted")
            let stopped = await model.cancelAndWait()
            XCTAssertTrue(stopped)
            return warning
        })
        XCTAssertEqual(events.last, "interrupted")
        XCTAssertFalse(model.budgetInspection(for: publication).attempted)
    }

    func testStopKeepsAnUnconfirmedStartUntilTheOriginalOutputAndOwnerReturn() async throws {
        let publicationId = "44444444-4444-4444-8444-444444444444"
        let jobId = "55555555-5555-4555-8555-555555555555"
        let owner = StaticExportOwner(workspaceId: publicationId, tenantId: publicationId, principalId: publicationId)
        let revision = String(repeating: "a", count: 64)
        let output = URL(fileURLWithPath: "/private/tmp/expected-export")
        let publication = try JSONDecoder().decode(NativePublication.self, from: JSONSerialization.data(withJSONObject: [
            "publicationId": publicationId, "revisionSha256": revision, "publicUrl": "/p/" + publicationId,
            "publishedAt": "2026-11-16T14:00:00Z", "status": "published",
        ]))
        func terminal(output: String, principalId: String) throws -> NativeStaticExportStatus {
            try JSONDecoder().decode(NativeStaticExportStatus.self, from: JSONSerialization.data(withJSONObject: [
                "format": 1, "jobId": jobId, "workspaceId": owner.workspaceId, "tenantId": owner.tenantId,
                "principalId": principalId, "publicationId": publicationId, "revisionSha256": revision,
                "output": output, "state": "interrupted",
            ]))
        }
        let model = StaticExportModel()
        var observed: NativeStaticExportStatus?
        var runtimeGeneration = publicationId
        var starts = 0
        await model.connect(runtimeGeneration: { runtimeGeneration }, mayStart: { true }, read: { observed },
            start: { _, _, _ in starts += 1; throw BridgeFailure("NATIVE_TIMEOUT") },
            cancel: { XCTFail("An uncertain start must not cancel another job"); return nil },
            openPreview: { _ in throw BridgeFailure("NATIVE_STATIC_VIEWER_UNAVAILABLE") }, closePreview: { _ in })
        await model.export(publication, to: output, owner: owner, privateEditor: false,
                           isCurrent: { true }, inspectBudget: nil)

        let absent = await model.cancelAndWait()
        XCTAssertFalse(absent)
        observed = try terminal(output: "/private/tmp/prior-export", principalId: owner.principalId)
        let prior = await model.cancelAndWait()
        XCTAssertFalse(prior)
        observed = try terminal(output: output.path, principalId: jobId)
        let otherOwner = await model.cancelAndWait()
        XCTAssertFalse(otherOwner)
        observed = try terminal(output: output.path, principalId: owner.principalId)
        runtimeGeneration = jobId
        let otherGeneration = await model.cancelAndWait()
        XCTAssertFalse(otherGeneration)
        XCTAssertTrue(model.exportStatusUnconfirmed)
        XCTAssertNil(model.status)

        runtimeGeneration = publicationId
        let original = await model.cancelAndWait()
        XCTAssertTrue(original)
        XCTAssertFalse(model.exportStatusUnconfirmed)
        XCTAssertEqual(model.status?.jobId, jobId)
        XCTAssertEqual(model.status?.state, "interrupted")
        XCTAssertEqual(starts, 1)
    }
}
