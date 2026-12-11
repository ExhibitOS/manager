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

        func fields() throws -> [String: Any] {
            switch self {
            case .offer:
                return ["kind": "offer"]
            case .retireObserver(let digest):
                guard NativeOrdinaryBakeWire.isSHA256(digest) else { throw NativeOrdinaryBakeWire.protocolFailure }
                return ["kind": "retire-observer", "baseManifestSha256": digest]
            case .settled(let digest, let source, let plan, let captures):
                guard NativeOrdinaryBakeWire.isSHA256(digest) else { throw NativeOrdinaryBakeWire.protocolFailure }
                var metadata = try NativeOrdinaryBakeWire.json(["source": source, "plan": plan, "captures": .array(captures)])
                guard try JSONSerialization.data(withJSONObject: metadata, options: [.withoutEscapingSlashes]).count <= NativeOrdinaryBakeWire.planLimit
                else { throw NativeOrdinaryBakeWire.protocolFailure }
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
              SHA256.hash(data: data).map({ String(format: "%02x", $0) }).joined() == sha256 else { throw protocolFailure }
        return data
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
