// SPDX-License-Identifier: Apache-2.0
import Foundation

/// Narrow v1 ingress to the Manager's already authenticated editor.
public struct LocalAuthoringRequest: Sendable {
    public struct Scope: Sendable {
        public let workspaceId: String
        public let tenantId: String
        public let principalId: String
        public let expectedExhibitionId: String
        public let expectedRevision: UInt64
        public let expectedEditVersion: Int64
        public let expectedETag: String
    }

    public enum Operation: Sendable {
        case read
        case move(scope: Scope, placementId: String, position: [Double])
        case save(scope: Scope)
    }

    public static let maximumBytes = 16_384
    public let requestId: String
    public let operation: Operation

    public init(json: Data) throws {
        guard (1...Self.maximumBytes).contains(json.count),
              let text = String(data: json, encoding: .utf8), Self.uniqueKeys(text, maximumDepth: 3, checkedObjectDepth: 3),
              let value = try? JSONDecoder().decode(DocumentValue.self, from: json),
              case .object(let fields) = value, value["version"] == .integer(1),
              let id = value["requestId"].string, Self.canonicalUUID(id),
              let name = value["operation"].string else { throw Self.invalid }
        requestId = id
        let common: Set<String> = ["version", "requestId", "operation"]
        if name == "read" {
            guard Set(fields.keys) == common else { throw Self.invalid }
            operation = .read
            return
        }

        let writeFields = common.union(["workspaceId", "tenantId", "principalId",
                                       "expectedExhibitionId", "expectedRevision", "expectedEditVersion"])
        let etag: String
        var move: (placementId: String, position: [Double])?
        switch name {
        case "artwork-placement-move":
            let command = value["command"]
            guard Set(fields.keys) == writeFields.union(["command"]),
                  case .object(let members) = command, Set(members.keys) == ["placementId", "position", "etag"],
                  let placementId = command["placementId"].string, Self.canonicalUUID(placementId),
                  let components = command["position"].items, components.count == 3,
                  let tag = command["etag"].string else { throw Self.invalid }
            let position = components.compactMap(\.double)
            guard position.count == 3, position.allSatisfy({ $0.isFinite && abs($0) <= 1_000_000 }) else {
                throw Self.invalid
            }
            etag = tag
            move = (placementId, position)
        case "save":
            guard Set(fields.keys) == writeFields.union(["expectedETag"]),
                  let tag = value["expectedETag"].string else { throw Self.invalid }
            etag = tag
        default:
            throw BridgeFailure("AUTOMATION_OPERATION_UNSUPPORTED")
        }
        guard let workspaceId = Self.identifier(value["workspaceId"]),
              let tenantId = Self.identifier(value["tenantId"]),
              let principalId = Self.identifier(value["principalId"]),
              let exhibitionId = value["expectedExhibitionId"].string, Self.canonicalUUID(exhibitionId),
              let revision = value["expectedRevision"].integer, revision > 0,
              let edit = value["expectedEditVersion"].integer, (1...2_147_483_647).contains(edit),
              Self.strongETag(etag) else { throw Self.invalid }
        let scope = Scope(workspaceId: workspaceId, tenantId: tenantId, principalId: principalId,
                          expectedExhibitionId: exhibitionId, expectedRevision: UInt64(revision),
                          expectedEditVersion: edit, expectedETag: etag)
        if let move {
            operation = .move(scope: scope, placementId: move.placementId, position: move.position)
        } else {
            operation = .save(scope: scope)
        }
    }

    private static var invalid: BridgeFailure { BridgeFailure("AUTOMATION_PROTOCOL_INVALID") }

    fileprivate static func canonicalUUID(_ value: String) -> Bool {
        UUID(uuidString: value)?.uuidString.lowercased() == value
    }

    fileprivate static func identifier(_ value: DocumentValue) -> String? {
        guard let text = value.string, (1...256).contains(text.utf8.count),
              !text.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) else { return nil }
        return text
    }

    fileprivate static func strongETag(_ value: String) -> Bool {
        let bytes = value.utf8
        return (3...256).contains(bytes.count) && bytes.first == 34 && bytes.last == 34
            && bytes.dropFirst().dropLast().allSatisfy { $0 == 33 || (35...126).contains($0) }
    }

    // Foundation checks JSON grammar; check names first, before duplicates collapse.
    static func uniqueKeys(_ text: String, maximumDepth: Int, checkedObjectDepth: Int,
                           canonicalTopLevelIntegers: [String: UInt64] = [:]) -> Bool {
        enum Container { case object(Set<String>), array }
        let bytes = Array(text.utf8)
        var containers: [Container] = []
        var keyExpected = false
        var index = 0
        while index < bytes.count {
            switch bytes[index] {
            case 123:
                guard containers.count < maximumDepth else { return false }
                containers.append(.object([])); keyExpected = true
            case 91:
                guard containers.count < maximumDepth else { return false }
                containers.append(.array); keyExpected = false
            case 125, 93:
                guard containers.popLast() != nil else { return false }
                keyExpected = false
            case 44:
                if case .object = containers.last { keyExpected = true }
            case 34:
                let start = index
                index += 1
                while index < bytes.count, bytes[index] != 34 {
                    index += bytes[index] == 92 ? 2 : 1
                }
                guard index < bytes.count else { return false }
                if keyExpected, containers.count <= checkedObjectDepth,
                   case .object(var keys) = containers.last {
                    guard let key = try? JSONDecoder().decode(String.self, from: Data(bytes[start...index])),
                          keys.insert(key).inserted else { return false }
                    if containers.count == 1, let expected = canonicalTopLevelIntegers[key] {
                        var cursor = index + 1
                        func skipWhitespace() {
                            while cursor < bytes.count, [9, 10, 13, 32].contains(bytes[cursor]) { cursor += 1 }
                        }
                        skipWhitespace()
                        guard cursor < bytes.count, bytes[cursor] == 58 else { return false }
                        cursor += 1
                        skipWhitespace()
                        let number = Array(String(expected).utf8)
                        guard cursor + number.count < bytes.count,
                              bytes[cursor..<(cursor + number.count)].elementsEqual(number) else { return false }
                        cursor += number.count
                        skipWhitespace()
                        guard cursor < bytes.count, bytes[cursor] == 44 || bytes[cursor] == 125 else { return false }
                    }
                    containers[containers.count - 1] = .object(keys)
                    keyExpected = false
                }
            default:
                break
            }
            index += 1
        }
        return containers.isEmpty
    }
}

public struct LocalAuthoringReply: Sendable {
    public static let maximumBytes = 3_145_728
    public let requestId: String?
    private let content: DocumentValue
    private let ok: Bool

    public static func success(requestId: String, result: DocumentValue) -> Self {
        Self(requestId: requestId, content: result, ok: true)
    }

    public static func failure(requestId: String?, code: String) -> Self {
        Self(requestId: requestId, content: .object([
            "code": .string(validCode(code) ? code : "AUTOMATION_FAILED")
        ]), ok: false)
    }

    static func validate(_ json: Data, requestId: String) throws {
        let invalid = BridgeFailure("AUTOMATION_PROTOCOL_INVALID")
        guard (1...maximumBytes).contains(json.count), let text = String(data: json, encoding: .utf8),
              LocalAuthoringRequest.uniqueKeys(text, maximumDepth: 512, checkedObjectDepth: 2),
              let value = try? JSONDecoder().decode(DocumentValue.self, from: json),
              case .object(let fields) = value, case .bool(let ok) = value["ok"],
              Set(fields.keys) == ["version", "requestId", "ok", ok ? "result" : "error"],
              value["version"] == .integer(1),
              value["requestId"] == .string(requestId) || (!ok && value["requestId"] == .null) else { throw invalid }
        if ok {
            guard validResult(value["result"]) else { throw invalid }
        } else {
            guard case .object(let error) = value["error"], Set(error.keys) == ["code"],
                  let code = error["code"]?.string, validCode(code) else { throw invalid }
        }
    }

    private static func validCode(_ code: String) -> Bool {
        (1...96).contains(code.utf8.count)
            && code.utf8.allSatisfy { (65...90).contains($0) || (48...57).contains($0) || $0 == 95 }
    }

    // Only the envelope and immediate result fields are this protocol's schema.
    // The full authored document belongs to the existing editor contract.
    private static func validResult(_ value: DocumentValue) -> Bool {
        guard case .object(let result) = value,
              Set(result.keys) == ["workspaceId", "tenantId", "principalId", "exhibitionId",
                                   "revision", "editVersion", "studioRevision", "etag", "dirty", "pending", "document"],
              LocalAuthoringRequest.identifier(value["workspaceId"]) != nil,
              LocalAuthoringRequest.identifier(value["tenantId"]) != nil,
              LocalAuthoringRequest.identifier(value["principalId"]) != nil,
              let id = value["exhibitionId"].string, LocalAuthoringRequest.canonicalUUID(id),
              let revision = value["revision"].integer, revision > 0,
              let edit = value["editVersion"].integer, (1...2_147_483_647).contains(edit),
              let studioRevision = value["studioRevision"].integer, studioRevision > 0,
              let etag = value["etag"].string, LocalAuthoringRequest.strongETag(etag),
              case .bool = value["dirty"], case .bool = value["pending"],
              case .object = value["document"], value["document"]["exhibitionId"] == .string(id),
              value["document"]["editVersion"] == .integer(edit) else { return false }
        return true
    }

    func json() throws -> Data {
        let value: DocumentValue = .object([
            "version": .integer(1), "requestId": requestId.map(DocumentValue.string) ?? .null,
            "ok": .bool(ok), ok ? "result" : "error": content
        ])
        return try JSONEncoder().encode(value)
    }
}
