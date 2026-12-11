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
        await model.connect(connectionIsCurrent: { true }, runtimeGeneration: { publicationId }, mayStart: { true }, read: { nil }, start: { id, destination, privateEditor in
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
        func terminal(output: String, principalId: String, indirect: Bool = false) throws -> NativeStaticExportStatus {
            var status: [String: Any] = [
                "format": 1, "jobId": jobId, "workspaceId": owner.workspaceId, "tenantId": owner.tenantId,
                "principalId": principalId, "publicationId": publicationId, "revisionSha256": revision,
                "output": output, "state": "interrupted",
            ]
            if indirect { status["roomIndirect"] = NativeRoomIndirectRecipe.diffuseOneBounceRGBA8V1.rawValue }
            return try JSONDecoder().decode(NativeStaticExportStatus.self, from: JSONSerialization.data(withJSONObject: status))
        }
        let model = StaticExportModel()
        var observed: NativeStaticExportStatus?
        var runtimeGeneration = publicationId
        var starts = 0
        await model.connect(connectionIsCurrent: { true }, runtimeGeneration: { runtimeGeneration }, mayStart: { true }, read: { observed },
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
        observed = try terminal(output: output.path, principalId: owner.principalId, indirect: true)
        let otherMode = await model.cancelAndWait()
        XCTAssertFalse(otherMode)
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

    func testUnconfirmedCommitKeepsOriginalBindingUntilVerifiedReceipt() async throws {
        let id = "44444444-4444-4444-8444-444444444444"
        let jobId = "55555555-5555-4555-8555-555555555555"
        let revision = String(repeating: "a", count: 64)
        let owner = StaticExportOwner(workspaceId: id, tenantId: id, principalId: id)
        let output = URL(fileURLWithPath: "/private/tmp/retained-export")
        let publication = try JSONDecoder().decode(NativePublication.self, from: JSONSerialization.data(withJSONObject: [
            "publicationId": id, "revisionSha256": revision, "publicUrl": "/p/" + id,
            "publishedAt": "2026-11-16T14:00:00Z", "status": "published",
        ]))
        func status(unconfirmed: Bool) throws -> NativeStaticExportStatus {
            var payload: [String: Any] = [
                "format": 1, "jobId": jobId, "workspaceId": id, "tenantId": id, "principalId": id,
                "publicationId": id, "revisionSha256": revision, "output": output.path,
                "state": unconfirmed ? "interrupted" : "completed",
                "receipt": ["publicationId": id, "revisionSha256": revision, "output": output.path,
                            "indexSha256": revision, "manifestSha256": revision, "files": 1, "bytes": 1],
            ]
            if unconfirmed { payload["errorCode"] = "NATIVE_STATIC_OUTPUT_COMMIT_UNCONFIRMED" }
            return try JSONDecoder().decode(NativeStaticExportStatus.self, from: JSONSerialization.data(withJSONObject: payload))
        }
        let held = try status(unconfirmed: true)
        let complete = try status(unconfirmed: false)
        let model = StaticExportModel()
        var observed: NativeStaticExportStatus?
        var runtimeGeneration = id
        var reads = 0
        await model.connect(connectionIsCurrent: { true }, runtimeGeneration: { runtimeGeneration }, mayStart: { true },
            read: { reads += 1; return observed },
            start: { _, _, _ in held }, cancel: { XCTFail("Commit custody is not a running job"); return nil },
            openPreview: { _ in throw BridgeFailure("NATIVE_STATIC_VIEWER_UNAVAILABLE") }, closePreview: { _ in })
        await model.export(publication, to: output, owner: owner, privateEditor: false,
                           isCurrent: { true }, inspectBudget: nil)

        XCTAssertEqual(model.status?.jobId, jobId)
        XCTAssertTrue(model.exportStatusUnconfirmed)
        XCTAssertFalse(model.canChooseExport)
        XCTAssertFalse(model.canOpenViewer)
        XCTAssertNil(model.completedReceiptForHosting)
        XCTAssertNil(model.settledStatus)
        let missing = await model.cancelAndWait()
        XCTAssertFalse(missing)
        XCTAssertEqual(reads, 2)

        runtimeGeneration = jobId
        observed = complete
        let recycled = await model.cancelAndWait()
        XCTAssertFalse(recycled)
        XCTAssertEqual(reads, 2)
        XCTAssertFalse(model.canOpenViewer)
        XCTAssertTrue(model.exportStatusUnconfirmed)

        runtimeGeneration = id
        let returned = await model.cancelAndWait()
        XCTAssertTrue(returned)
        XCTAssertEqual(reads, 3)
        XCTAssertFalse(model.exportStatusUnconfirmed)
        XCTAssertTrue(model.canOpenViewer)
        XCTAssertEqual(model.completedReceiptForHosting?.output, output.path)
        runtimeGeneration = jobId
        XCTAssertNil(model.settledStatus)
        XCTAssertNil(model.completedReceiptForHosting)
        XCTAssertFalse(model.canOpenViewer)
    }
}
