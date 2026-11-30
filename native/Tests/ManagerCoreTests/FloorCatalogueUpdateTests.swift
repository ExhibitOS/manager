// SPDX-License-Identifier: Apache-2.0
import Foundation
import XCTest
@testable import ManagerCore

@MainActor
final class FloorCatalogueUpdateTests: XCTestCase {
    func testSealedQuietOakFloorRendererRequiresReadinessAndExactManifest() {
        let seal = "56747f549411e4337df0fa379a8d25912952aa84f1b004addf523899dca1df68"
        XCTAssertTrue(NativePrivateFloorCatalog.supports(manifestSHA256: seal, ready: true))
        XCTAssertFalse(NativePrivateFloorCatalog.supports(manifestSHA256: seal, ready: false))
        XCTAssertFalse(NativePrivateFloorCatalog.supports(manifestSHA256:
            "dd0bc8ebe8ca7bfac36cfcc8106dc632447e481f5a98479d2829081403ace946", ready: true))
        XCTAssertFalse(NativePrivateFloorCatalog.supports(manifestSHA256: "0" + String(seal.dropFirst()), ready: true))
    }

    private func connected(_ mode: String, manifest: String? = String(repeating: "f", count: 64)) async throws -> AuthoringAPI {
        FloorUpdateWire.configure(mode)
        let api = try AuthoringAPI(port: 18091, tenantId: FloorUpdateWire.owner, nativeRuntimeManifestSHA256: manifest,
                                   protocolClasses: [FloorUpdateWire.self])
        _ = try await api.connect(.init(tenantId: FloorUpdateWire.owner, principalId: FloorUpdateWire.owner,
            origin: "http://127.0.0.1:18091", token: String(repeating: "a", count: 43)))
        return api
    }

    func testOwnerUsesExactServerCheckInstallRestoreAndActiveWire() async throws {
        let api = try await connected("runnable")
        let before = try await api.floorCatalogueUpdateState()
        XCTAssertNil(before.previousManifestSha256)
        let check = try await api.checkFloorCatalogueUpdate(tag: FloorUpdateWire.tag)
        let update = try XCTUnwrap(check.update)
        XCTAssertEqual(update.added.map(\.id), [NativePrivateFloorCatalog.id])
        XCTAssertEqual(update.added.map(\.version), [1])
        XCTAssertEqual(update.downloadBytes, 17) // The Server fixture reuses all roles except fixture-roughness.
        let installed = try await api.installFloorCatalogueUpdate(check)
        XCTAssertEqual(installed.active.bundleVersion, "1.1.0")
        XCTAssertEqual(installed.state.previousManifestSha256, before.activeManifestSha256)
        let installedState = try await api.floorCatalogueUpdateState()
        XCTAssertEqual(installedState, installed.state)
        let noChange = try await api.checkFloorCatalogueUpdate(tag: FloorUpdateWire.tag)
        XCTAssertNil(noChange.update)
        let restored = try await api.restoreFloorCatalogueUpdate(installedState)
        XCTAssertEqual(restored.activeManifestSha256, before.activeManifestSha256)
        XCTAssertEqual(restored.previousManifestSha256, installed.active.manifestSha256)

        let calls = FloorUpdateWire.calls()
        XCTAssertEqual(calls.map(\.action), ["active", "check", "install", "active", "check", "restore"])
        XCTAssertEqual(calls.map(\.method), ["GET", "POST", "POST", "GET", "POST", "POST"])
        for call in calls {
            XCTAssertEqual(call.path, FloorUpdateWire.prefix + call.action)
            XCTAssertEqual(call.origin, "http://127.0.0.1:18091")
            XCTAssertEqual(call.csrf, call.method == "POST" ? "floor-test-csrf" : nil)
        }
        XCTAssertEqual(calls[1].body, ["tag": FloorUpdateWire.tag])
        XCTAssertEqual(calls[2].body, ["tag": FloorUpdateWire.tag,
            "activeManifestSha256": FloorUpdateWire.base, "candidateManifestSha256": FloorUpdateWire.next,
            "planSha256": FloorUpdateWire.plan])
        XCTAssertEqual(calls[5].body, ["activeManifestSha256": FloorUpdateWire.next, "previousManifestSha256": FloorUpdateWire.base])
    }

    func testLegacyCapabilityInvalidTagsAndPlanningReplyCannotProduceInstallPins() async throws {
        for (mode, manifest) in [("legacy", String(repeating: "f", count: 64)), ("runnable", nil)] {
            let api = try await connected(mode, manifest: manifest)
            do {
                _ = try await api.checkFloorCatalogueUpdate(tag: FloorUpdateWire.tag)
                XCTFail("Non-runnable session")
            } catch let error as AuthoringFailure { XCTAssertEqual(error.code, "FLOOR_RELEASE_UNAVAILABLE") }
            XCTAssertTrue(FloorUpdateWire.calls().isEmpty)
        }
        let api = try await connected("legacy-reply")
        for tag in ["latest", "v1.1.0", "floor-v01.1.0", "floor-v1.1.0-beta", "floor-v1.1.0\n", "floor-v123456789.1.0"] {
            XCTAssertFalse(FloorCatalogueUpdateCheck.acceptsTag(tag))
            do {
                _ = try await api.checkFloorCatalogueUpdate(tag: tag)
                XCTFail("Invalid tag reached Server")
            } catch let error as AuthoringFailure { XCTAssertEqual(error.code, "FLOOR_RELEASE_INVALID") }
        }
        XCTAssertTrue(FloorUpdateWire.calls().isEmpty)
        do {
            _ = try await api.checkFloorCatalogueUpdate(tag: FloorUpdateWire.tag)
            XCTFail("Planning-only result")
        } catch is DecodingError {}
        XCTAssertEqual(FloorUpdateWire.calls().map(\.action), ["check"])
    }

    func testUnconfirmedMutationUsesOwnerReadbackAndRejectsWrongRestorePair() async throws {
        for committed in [true, false] {
            let api = try await connected(committed ? "unconfirmed-install" : "unconfirmed-no-commit")
            let check = try await api.checkFloorCatalogueUpdate(tag: FloorUpdateWire.tag)
            let before = try await api.floorCatalogueUpdateState()
            XCTAssertNil(before.previousManifestSha256)
            do {
                _ = try await api.installFloorCatalogueUpdate(check)
                XCTFail("Unconfirmed response")
            } catch let error as AuthoringFailure {
                XCTAssertEqual(error.code, "FLOOR_RELEASE_OUTCOME_UNCONFIRMED")
                XCTAssertEqual(error.status, 409)
            }
            let result = try await api.floorCatalogueUpdateState()
            XCTAssertEqual(result.mutationReadback(before: before, expectedActive: FloorUpdateWire.next,
                expectedPrevious: FloorUpdateWire.base), committed ? .applied : .unchanged)
            if committed {
                XCTAssertEqual(result.mutationReadback(before: before, expectedActive: FloorUpdateWire.next,
                    expectedPrevious: FloorUpdateWire.plan), .unresolved)
            }
            XCTAssertEqual(FloorUpdateWire.calls().map(\.action), ["check", "active", "install", "active"])
        }

        let bad = try await connected("wrong-restore")
        let plan = try await bad.checkFloorCatalogueUpdate(tag: FloorUpdateWire.tag)
        let installed = try await bad.installFloorCatalogueUpdate(plan)
        do {
            _ = try await bad.restoreFloorCatalogueUpdate(installed.state)
            XCTFail("Mismatched restore result")
        } catch let error as AuthoringFailure { XCTAssertEqual(error.code, "FLOOR_RELEASE_INVALID") }
        XCTAssertEqual(FloorUpdateWire.calls().map(\.action), ["check", "install", "restore"])
    }

    func testActiveReleaseProjectionKeepsExistingFloorVersionAndClearsOnRestore() async throws {
        let api = try await connected("runnable")
        let bundled = try await api.privateFloorCatalog()
        XCTAssertNil(bundled.activeRelease)
        let check = try await api.checkFloorCatalogueUpdate(tag: FloorUpdateWire.tag)
        let installed = try await api.installFloorCatalogueUpdate(check)
        let selected = try await api.privateFloorCatalog()
        XCTAssertEqual(selected.previewPath, bundled.previewPath)
        let provenance = try XCTUnwrap(selected.activeRelease)
        XCTAssertEqual(provenance.tag, FloorUpdateWire.tag)
        XCTAssertEqual(provenance.manifestSha256, installed.active.manifestSha256)
        _ = try await api.restoreFloorCatalogueUpdate(installed.state)
        let restored = try await api.privateFloorCatalog()
        XCTAssertEqual(restored, bundled)

        for mode in ["bad-floor-binding", "legacy-spurious-binding"] {
            let invalid = try await connected(mode)
            do {
                _ = try await invalid.privateFloorCatalog()
                XCTFail("Unnegotiated or mismatched active floor binding")
            } catch let error as AuthoringFailure { XCTAssertEqual(error.code, "MATERIAL_CATALOG_INVALID") }
        }
    }
}

private final class FloorUpdateWire: URLProtocol, @unchecked Sendable {
    static let owner = "11111111-1111-4111-8111-111111111111"
    static let prefix = "/api/v1/tenants/\(owner)/workspace/default-catalogue/floor/"
    static let tag = "floor-v1.1.0"
    static let base = String(repeating: "a", count: 64)
    static let next = String(repeating: "b", count: 64)
    static let plan = String(repeating: "c", count: 64)
    static let profile = "quiet-oak-floor-release-v1"

    struct Call {
        let path: String
        let action: String
        let method: String
        let origin: String?
        let csrf: String?
        let body: [String: String]
    }
    private static let lock = NSLock()
    nonisolated(unsafe) private static var mode = ""
    nonisolated(unsafe) private static var captured: [Call] = []
    nonisolated(unsafe) private static var installed = false

    static func configure(_ mode: String) {
        lock.lock(); defer { lock.unlock() }
        self.mode = mode; captured = []; installed = false
    }
    static func calls() -> [Call] {
        lock.lock(); defer { lock.unlock() }
        return captured
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        let (value, status) = Self.reply(request)
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil,
            headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: try! JSONSerialization.data(withJSONObject: value))
        client?.urlProtocolDidFinishLoading(self)
    }

    private static func reply(_ request: URLRequest) -> ([String: Any], Int) {
        let path = request.url!.path
        lock.lock(); defer { lock.unlock() }
        if path == "/api/v1/auth/session" {
            var session = ["tenantId": owner, "userId": owner, "role": "admin",
                           "csrfToken": "floor-test-csrf", "expiresAt": "2099-01-01T00:00:00Z"]
            session["quietOakFloorReleaseProfile"] = profile
            if mode != "legacy" && mode != "legacy-spurious-binding" { session["quietOakFloorUpdateProfile"] = profile }
            return (session, 200)
        }
        if path == "/api/v1/tenants/\(owner)/studio/materials/private-floor" {
            return (privateFloor(), 200)
        }
        let action = request.url!.lastPathComponent
        var bytes = request.httpBody ?? Data()
        if bytes.isEmpty, let stream = request.httpBodyStream {
            stream.open(); defer { stream.close() }
            var buffer = [UInt8](repeating: 0, count: 512)
            while true {
                let count = stream.read(&buffer, maxLength: buffer.count)
                if count <= 0 { break }
                bytes.append(contentsOf: buffer.prefix(count))
            }
        }
        let body = (try? JSONDecoder().decode([String: String].self, from: bytes)) ?? [:]
        captured.append(.init(path: path, action: action, method: request.httpMethod ?? "",
            origin: request.value(forHTTPHeaderField: "Origin"), csrf: request.value(forHTTPHeaderField: "x-csrf-token"), body: body))
        let baseline = ["bundleVersion": "0.0.0", "manifestSha256": base]
        let candidate = ["bundleVersion": "1.1.0", "manifestSha256": next]
        let state: [String: Any] = ["profile": profile, "activeManifestSha256": installed ? next : base,
                                    "previousManifestSha256": installed ? (base as Any) : NSNull()]
        switch action {
        case "active": return (state, 200)
        case "check":
            if mode == "legacy-reply" {
                return (["profile": profile, "tag": tag, "bundleVersion": "1.1.0", "download": [], "downloadBytes": 17], 200)
            }
            let update: [String: Any] = ["bundleVersion": "1.1.0", "manifestSha256": next, "planSha256": plan,
                "added": [["id": "quiet-oak-herringbone", "version": 1]], "changed": [], "downloadBytes": 17]
            return (["profile": profile, "tag": tag, "active": installed ? candidate : baseline,
                     "update": installed ? (NSNull() as Any) : update], 200)
        case "install":
            if mode == "unconfirmed-no-commit" { return (["code": "FLOOR_RELEASE_OUTCOME_UNCONFIRMED"], 409) }
            installed = true
            if mode == "unconfirmed-install" { return (["code": "FLOOR_RELEASE_OUTCOME_UNCONFIRMED"], 409) }
            return (["profile": profile, "tag": tag, "active": candidate, "previous": baseline, "downloadedBytes": 17], 200)
        case "restore":
            if mode == "wrong-restore" { return (state, 200) }
            installed = false
            return (["profile": profile, "activeManifestSha256": base, "previousManifestSha256": next], 200)
        default: return (["code": "REQUEST_FAILED"], 404)
        }
    }

    private static func privateFloor() -> [String: Any] {
        let id = "quiet-oak-herringbone"
        let preview: [String: Any] = [
            "url": "/api/v1/tenants/\(owner)/studio/materials/\(id)/1/preview",
            "mime": "image/png", "bytes": 27_373, "width": 256, "height": 256,
            "sha256": "4423a1fc11dc52075ae1882d6971c656819630098696b77608b7309d0e53c9a9"
        ]
        let defaults: [String: Any] = ["preset": "wood", "texturePack": ["id": id, "version": 1],
                                      "repeatMeters": [0.9, 0.9], "rotation": 0, "normalScale": 1]
        var catalog: [String: Any] = ["version": 1, "floor": ["id": id, "version": 1,
            "name": "차분한 오크 헤링본", "defaults": defaults, "preview": preview]]
        if installed || mode == "bad-floor-binding" || mode == "legacy-spurious-binding" {
            catalog["activeRelease"] = ["tag": tag, "bundleVersion": "1.1.0", "manifestSha256": next,
                "texturePack": ["id": id, "version": mode == "bad-floor-binding" ? 2 : 1]]
        }
        return catalog
    }
}
