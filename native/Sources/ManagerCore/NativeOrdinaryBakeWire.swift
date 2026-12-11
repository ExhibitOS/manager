// SPDX-License-Identifier: Apache-2.0
import CryptoKit
import Foundation

struct NativeOrdinaryBakeSelector: Codable, Equatable, Sendable {
    static let mode = "ordinary-static-shadow-v1"
    let kind: String
    let attemptId: String
    let runtimeGeneration: String
    let jobId: String?

    init(attemptId: UUID, runtimeGeneration: UUID, jobId: UUID? = nil) {
        kind = Self.mode
        self.attemptId = attemptId.uuidString.lowercased()
        self.runtimeGeneration = runtimeGeneration.uuidString.lowercased()
        self.jobId = jobId?.uuidString.lowercased()
    }

    var valid: Bool {
        kind == Self.mode && Self.isCanonicalID(attemptId) && Self.isCanonicalID(runtimeGeneration)
            && (jobId.map(Self.isCanonicalID) ?? true)
    }

    static func isCanonicalID(_ value: String) -> Bool {
        UUID(uuidString: value)?.uuidString.lowercased() == value
    }
}

enum NativeOrdinaryBakeWire {
    static let lineLimit = 3_145_728
    static let planLimit = 2 * 1_024 * 1_024
    static let chunkLimit = 1_048_576

    enum Capture {
        case offer
        case retireObserver(baseManifestSHA256: String)
        case settled(baseManifestSHA256: String, source: DocumentValue, plan: DocumentValue, captures: [DocumentValue])
        case rasterChunk(baseManifestSHA256: String, index: Int, offset: Int, data: Data)

        func fields(selector: NativeOrdinaryBakeSelector? = nil) throws -> [String: Any] {
            switch self {
            case .offer:
                return ["kind": "offer"]
            case .retireObserver(let digest):
                guard NativeOrdinaryBakeWire.isSHA256(digest) else { throw NativeOrdinaryBakeWire.protocolFailure }
                return ["kind": "retire-observer", "baseManifestSha256": digest]
            case .settled(let digest, let source, let plan, let captures):
                guard NativeOrdinaryBakeWire.isSHA256(digest), let selector, let job = selector.jobId else {
                    throw NativeOrdinaryBakeWire.protocolFailure
                }
                var metadata = try NativeOrdinaryBakeWire.json(["source": source, "plan": plan, "captures": .array(captures)])
                var worker = metadata
                worker["version"] = 1
                worker["kind"] = "settled"
                worker["jobId"] = job
                worker["runtimeGeneration"] = selector.runtimeGeneration
                worker["baseManifestSha256"] = digest
                worker["status"] = "complete"
                worker["settlementVersion"] = 1
                worker["exchangeId"] = String(repeating: "f", count: 32)
                guard try JSONSerialization.data(withJSONObject: worker, options: [.withoutEscapingSlashes]).count
                    <= NativeOrdinaryBakeWire.planLimit else { throw NativeOrdinaryBakeWire.protocolFailure }
                metadata["kind"] = "settled"
                metadata["baseManifestSha256"] = digest
                metadata["settlementVersion"] = 1
                return metadata
            case .rasterChunk(let digest, let index, let offset, let data):
                guard NativeOrdinaryBakeWire.isSHA256(digest), index >= 0, offset >= 0, !data.isEmpty, data.count <= NativeOrdinaryBakeWire.chunkLimit
                else { throw NativeOrdinaryBakeWire.protocolFailure }
                return ["kind": "raster-chunk", "baseManifestSha256": digest, "index": index,
                        "offset": offset, "data": data.base64EncodedString()]
            }
        }
    }

    static var protocolFailure: BridgeFailure { BridgeFailure("NATIVE_PROTOCOL_INVALID") }

    static func isSHA256(_ value: String) -> Bool {
        value.utf8.count == 64 && value.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
    }

    static func readPlan(_ base64: String, bytes: Int, sha256: String) throws -> Data {
        guard bytes > 0, bytes <= planLimit, isSHA256(sha256), base64.utf8.count == ((bytes + 2) / 3) * 4,
              let data = Data(base64Encoded: base64), data.count == bytes, data.base64EncodedString() == base64,
              SHA256.hash(data: data).map({ String(format: "%02x", $0) }).joined() == sha256,
              let text = String(data: data, encoding: .utf8),
              LocalAuthoringRequest.uniqueKeys(text, maximumDepth: 64, checkedObjectDepth: 64),
              try JSONSerialization.jsonObject(with: data) is [String: Any] else { throw protocolFailure }
        return data
    }

    static func validObserverCookie(_ value: String) -> Bool {
        guard value.utf8.count == 43,
              value.utf8.allSatisfy({ (65...90).contains($0) || (97...122).contains($0)
                  || (48...57).contains($0) || $0 == 45 || $0 == 95 }) else { return false }
        let base64 = value.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/") + "="
        guard let decoded = Data(base64Encoded: base64), decoded.count == 32 else { return false }
        return decoded.base64EncodedString() == base64
    }

    static func json<T: Encodable>(_ value: T) throws -> [String: Any] {
        let data = try JSONEncoder().encode(value)
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw protocolFailure }
        return object
    }

    static func line(command: String, id: UInt64, fields: [String: Any]) throws -> Data {
        var frame = fields
        frame["version"] = 1
        frame["id"] = id
        frame["command"] = command
        var data = try JSONSerialization.data(withJSONObject: frame, options: [.sortedKeys, .withoutEscapingSlashes])
        guard data.count < lineLimit else { throw protocolFailure }
        data.append(10)
        return data
    }
}

/// Only the original Manager owner can invalidate this send permit. A read of
/// a previously sent request does not need a new permit.
final class NativeOrdinaryBakeLifetime: @unchecked Sendable {
    private let lock = NSLock()
    private var valid = true
    let writeCutoff: ContinuousClock.Instant
    let drainCutoff: ContinuousClock.Instant

    init(writeCutoff: ContinuousClock.Instant) {
        self.writeCutoff = writeCutoff
        drainCutoff = writeCutoff.advanced(by: .seconds(5))
    }

    func invalidate() {
        lock.withLock { valid = false }
    }

    var isCurrent: Bool { lock.withLock { valid } }

    func writeBefore(_ deadline: ContinuousClock.Instant, _ write: () -> Int) throws -> Int {
        try lock.withLock {
            guard valid else { throw BridgeFailure("NATIVE_STATIC_STOP_PENDING") }
            try Task.checkCancellation()
            guard ContinuousClock.now < min(writeCutoff, deadline) else { throw BridgeFailure("NATIVE_TIMEOUT") }
            return write()
        }
    }
}

extension NativeOrdinaryBakeWire {
    static func object(_ value: DocumentValue, keys: Set<String>) throws -> [String: DocumentValue] {
        guard case .object(let fields) = value, Set(fields.keys) == keys else { throw protocolFailure }
        return fields
    }

    static func integer(_ value: DocumentValue?, in range: ClosedRange<Int>) throws -> Int {
        guard let value = value?.integer, let number = Int(exactly: value), range.contains(number) else { throw protocolFailure }
        return number
    }

    static func digest(_ value: DocumentValue?) throws -> String {
        guard let sha = value?.string, isSHA256(sha) else { throw protocolFailure }
        return sha
    }

    static func scope(_ selector: NativeOrdinaryBakeSelector, hasJob: Bool) -> DocumentValue {
        var fields: [String: DocumentValue] = ["kind": .string(selector.kind), "attemptId": .string(selector.attemptId),
                                               "runtimeGeneration": .string(selector.runtimeGeneration)]
        if hasJob, let job = selector.jobId { fields["jobId"] = .string(job) }
        return .object(fields)
    }

    struct Source: Equatable, Sendable {
        let publicationId: String
        let revisionSHA256: String
        let indexSHA256: String
        let bodySHA256: String

        init(_ value: DocumentValue) throws {
            let fields = try NativeOrdinaryBakeWire.object(value, keys: ["publicationId", "revisionSha256", "indexSha256", "bodySha256"])
            guard let publication = fields["publicationId"]?.string, NativeOrdinaryBakeSelector.isCanonicalID(publication)
            else { throw NativeOrdinaryBakeWire.protocolFailure }
            publicationId = publication
            revisionSHA256 = try NativeOrdinaryBakeWire.digest(fields["revisionSha256"])
            indexSHA256 = try NativeOrdinaryBakeWire.digest(fields["indexSha256"])
            bodySHA256 = try NativeOrdinaryBakeWire.digest(fields["bodySha256"])
        }
    }

    struct ObserverOffer: Sendable {
        let baseManifestSHA256: String
        let source: Source
        let origin: URL
        let cookie: String
        let planSHA256: String
        let plan: Data
    }

    enum CaptureReply: Sendable {
        case pending
        case observe(ObserverOffer)
        case observerRetired(baseManifestSHA256: String)
        case rasterCredit(baseManifestSHA256: String, index: Int, offset: Int, maxBytes: Int)
        case captureReturned(baseManifestSHA256: String)

        init(_ value: DocumentValue, selector: NativeOrdinaryBakeSelector) throws {
            let root = try NativeOrdinaryBakeWire.object(value, keys: ["format", "ordinaryBake", "capture"])
            guard selector.valid, selector.jobId != nil, root["format"]?.integer == 2,
                  root["ordinaryBake"] == NativeOrdinaryBakeWire.scope(selector, hasJob: true),
                  let capture = root["capture"], case .object(let fields) = capture else { throw NativeOrdinaryBakeWire.protocolFailure }
            switch fields["kind"]?.string {
            case "pending":
                _ = try NativeOrdinaryBakeWire.object(capture, keys: ["kind"])
                self = .pending
            case "observe":
                _ = try NativeOrdinaryBakeWire.object(capture, keys: ["kind", "baseManifestSha256", "source", "origin", "cookie",
                                               "planBytes", "planSha256", "planBase64"])
                guard let text = fields["origin"]?.string, let components = URLComponents(string: text),
                      let port = components.port, (1...65535).contains(port), text == "http://127.0.0.1:\(port)",
                      let origin = components.url, let cookie = fields["cookie"]?.string,
                      NativeOrdinaryBakeWire.validObserverCookie(cookie),
                      let base64 = fields["planBase64"]?.string else { throw NativeOrdinaryBakeWire.protocolFailure }
                let sha = try NativeOrdinaryBakeWire.digest(fields["planSha256"])
                let count = try NativeOrdinaryBakeWire.integer(fields["planBytes"], in: 1...NativeOrdinaryBakeWire.planLimit)
                self = .observe(ObserverOffer(baseManifestSHA256: try NativeOrdinaryBakeWire.digest(fields["baseManifestSha256"]),
                                              source: try Source(fields["source"] ?? .null), origin: origin, cookie: cookie,
                                              planSHA256: sha, plan: try NativeOrdinaryBakeWire.readPlan(base64, bytes: count, sha256: sha)))
            case "observer-retired":
                _ = try NativeOrdinaryBakeWire.object(capture, keys: ["kind", "baseManifestSha256"])
                self = .observerRetired(baseManifestSHA256: try NativeOrdinaryBakeWire.digest(fields["baseManifestSha256"]))
            case "raster-credit":
                _ = try NativeOrdinaryBakeWire.object(capture, keys: ["kind", "baseManifestSha256", "index", "offset", "maxBytes"])
                self = .rasterCredit(baseManifestSHA256: try NativeOrdinaryBakeWire.digest(fields["baseManifestSha256"]),
                                     index: try NativeOrdinaryBakeWire.integer(fields["index"], in: 0...Int.max),
                                     offset: try NativeOrdinaryBakeWire.integer(fields["offset"], in: 0...Int.max),
                                     maxBytes: try NativeOrdinaryBakeWire.integer(fields["maxBytes"], in: 1...NativeOrdinaryBakeWire.chunkLimit))
            case "capture-returned":
                _ = try NativeOrdinaryBakeWire.object(capture, keys: ["kind", "baseManifestSha256"])
                self = .captureReturned(baseManifestSHA256: try NativeOrdinaryBakeWire.digest(fields["baseManifestSha256"]))
            default:
                throw NativeOrdinaryBakeWire.protocolFailure
            }
        }
    }
}

extension NativeOrdinaryBakeWire {
    struct CompletedReceipt: Equatable, Sendable {
        let export: NativeStaticExportReceipt
        let runtimeManifestSHA256: String
        let baseManifestSHA256: String
        let bodySHA256: String
        let rootDevice: UInt64
        let rootInode: UInt64

        init(_ value: DocumentValue, status: NativeStaticExportStatus) throws {
            let fields = try NativeOrdinaryBakeWire.object(value, keys: ["publicationId", "revisionSha256", "indexSha256", "manifestSha256",
                                                 "files", "bytes", "output", "ordinaryBake"])
            let proof = try NativeOrdinaryBakeWire.object(fields["ordinaryBake"] ?? .null,
                                   keys: ["kind", "settlement", "runtimeManifestSha256", "baseManifestSha256",
                                          "bodySha256", "rootIdentity"])
            let root = try NativeOrdinaryBakeWire.object(proof["rootIdentity"] ?? .null, keys: ["device", "inode"])
            guard proof["kind"]?.string == NativeOrdinaryBakeSelector.mode, proof["settlement"]?.string == "complete",
                  let device = Self.positiveDecimal(root["device"]), let inode = Self.positiveDecimal(root["inode"]),
                  let receipt = status.receipt, receipt.publicationId == status.publicationId,
                  receipt.revisionSha256 == status.revisionSha256, receipt.output == status.output,
                  receipt.files > 0, receipt.bytes > 0, receipt.indirectBake == nil,
                  NativeOrdinaryBakeWire.isSHA256(receipt.indexSha256), NativeOrdinaryBakeWire.isSHA256(receipt.manifestSha256) else { throw NativeOrdinaryBakeWire.protocolFailure }
            export = receipt
            runtimeManifestSHA256 = try NativeOrdinaryBakeWire.digest(proof["runtimeManifestSha256"])
            baseManifestSHA256 = try NativeOrdinaryBakeWire.digest(proof["baseManifestSha256"])
            bodySHA256 = try NativeOrdinaryBakeWire.digest(proof["bodySha256"])
            rootDevice = device
            rootInode = inode
        }

        private static func positiveDecimal(_ value: DocumentValue?) -> UInt64? {
            guard let text = value?.string, let number = UInt64(text), number > 0, String(number) == text else { return nil }
            return number
        }
    }

    enum StatusReply: Sendable {
        case notAllocated
        case admitted(NativeStaticExportStatus, retainedReceipt: CompletedReceipt?)
        case cancelled(NativeStaticExportStatus)
        case completed(NativeStaticExportStatus, CompletedReceipt)

        init(_ data: Data, selector: NativeOrdinaryBakeSelector) throws {
            let value = try JSONDecoder().decode(DocumentValue.self, from: data)
            guard selector.valid, case .object(let fields) = value, fields["format"]?.integer == 2,
                  fields["ordinaryBake"] == NativeOrdinaryBakeWire.scope(selector, hasJob: false) else { throw NativeOrdinaryBakeWire.protocolFailure }
            if fields["state"]?.string == "not-allocated" {
                _ = try NativeOrdinaryBakeWire.object(value, keys: ["format", "state", "ordinaryBake"])
                guard selector.jobId == nil else { throw NativeOrdinaryBakeWire.protocolFailure }
                self = .notAllocated
                return
            }
            let required: Set<String> = ["format", "jobId", "workspaceId", "tenantId", "principalId",
                                         "publicationId", "revisionSha256", "output", "state", "ordinaryBake"]
            let allowed = required.union(["outputParentIdentity", "privateEditor", "receipt", "errorCode"])
            let actual = Set(fields.keys)
            guard required.isSubset(of: actual), actual.isSubset(of: allowed) else {
                throw NativeOrdinaryBakeWire.protocolFailure
            }
            let status = try JSONDecoder().decode(NativeStaticExportStatus.self, from: data)
            guard NativeOrdinaryBakeSelector.isCanonicalID(status.jobId),
                  selector.jobId.map({ status.jobId == $0 }) ?? true,
                  NativeOrdinaryBakeSelector.isCanonicalID(status.publicationId), NativeOrdinaryBakeWire.isSHA256(status.revisionSha256),
                  status.output.hasPrefix("/"), status.privateEditor != true, status.roomIndirect == nil else { throw NativeOrdinaryBakeWire.protocolFailure }
            if status.state == "cancelled" {
                guard fields["receipt"] == .null, status.receipt == nil, status.errorCode == "NATIVE_STATIC_CANCELLED"
                else { throw NativeOrdinaryBakeWire.protocolFailure }
                self = .cancelled(status)
                return
            }
            if status.state == "completed" {
                guard status.errorCode == nil, let receipt = fields["receipt"] else { throw NativeOrdinaryBakeWire.protocolFailure }
                self = .completed(status, try CompletedReceipt(receipt, status: status))
                return
            }
            guard status.hasConsistentOutcome else { throw NativeOrdinaryBakeWire.protocolFailure }
            let retainedReceipt = try status.receipt.map { _ in try CompletedReceipt(fields["receipt"] ?? .null, status: status) }
            self = .admitted(status, retainedReceipt: retainedReceipt)
        }
    }

    enum LineOwner: Equatable {
        case selector
        case viewer(String)

        var permitsSelectorContinuation: Bool { self == .selector }

        func permitsViewerReplyDrain(identifier: String, written: Int, lineBytes: Int) -> Bool {
            self == .viewer(identifier) && lineBytes > 0 && written == lineBytes
        }
    }

    enum ViewerOperation {
        case open
        case close(viewerId: String)

        var command: String {
            switch self {
            case .open: "static_viewer_open"
            case .close: "static_viewer_close"
            }
        }

        func identifier(for selector: NativeOrdinaryBakeSelector) throws -> String {
            guard selector.valid, let job = selector.jobId else { throw NativeOrdinaryBakeWire.protocolFailure }
            switch self {
            case .open: return job
            case .close(let viewerId):
                guard NativeOrdinaryBakeSelector.isCanonicalID(viewerId) else { throw NativeOrdinaryBakeWire.protocolFailure }
                return viewerId
            }
        }
    }

    static func viewerEntry(_ value: DocumentValue, data: Data) throws -> NativeStaticViewerEntry {
        let fields = try object(value, keys: ["viewerId", "url", "authorization", "revisionSha256"])
        guard let id = fields["viewerId"]?.string, NativeOrdinaryBakeSelector.isCanonicalID(id),
              let revision = fields["revisionSha256"]?.string, isSHA256(revision),
              let authorization = fields["authorization"]?.string, authorization.hasPrefix("Bearer "),
              authorization.utf8.count == 39, authorization.utf8.dropFirst(7).allSatisfy({
                  (48...57).contains($0) || (97...102).contains($0)
              }),
              let string = fields["url"]?.string, let components = URLComponents(string: string),
              let port = components.port, (1024...65_535).contains(port),
              string == "http://127.0.0.1:\(port)/index.html" else { throw protocolFailure }
        return try JSONDecoder().decode(NativeStaticViewerEntry.self, from: data)
    }

    static func verifyViewerClose(_ value: DocumentValue) throws {
        let fields = try object(value, keys: ["closed"])
        guard fields["closed"] == .bool(true) else { throw protocolFailure }
    }

    enum Reply: Sendable {
        case status(StatusReply)
        case capture(CaptureReply)
        case viewerOpened(NativeStaticViewerEntry)
        case viewerClosed
    }

    static func replyEnvelope(_ bytes: Data, id: UInt64) throws -> [String: Any] {
        guard let text = String(data: bytes, encoding: .utf8),
              LocalAuthoringRequest.uniqueKeys(text, maximumDepth: 64, checkedObjectDepth: 64,
                                              canonicalTopLevelIntegers: ["version": 1, "id": id]),
              let reply = try JSONSerialization.jsonObject(with: bytes) as? [String: Any],
              (reply["version"] as? Int) == 1, (reply["id"] as? UInt64) == id else { throw protocolFailure }
        if Set(reply.keys) == ["version", "id", "result"] { return reply }
        guard Set(reply.keys) == ["version", "id", "error"],
              let error = reply["error"] as? [String: String], Set(error.keys) == ["code"],
              let code = error["code"], (1...96).contains(code.utf8.count),
              code.utf8.allSatisfy({ (65...90).contains($0) || (48...57).contains($0) || $0 == 95 })
        else { throw protocolFailure }
        return reply
    }
}
