// SPDX-License-Identifier: Apache-2.0
import Foundation

public struct DefaultCatalogueUpdateCheck: Decodable, Sendable {
    public struct Snapshot: Decodable, Equatable, Sendable {
        public let bundleVersion: String
        public let manifestSha256: String

        var valid: Bool {
            !bundleVersion.isEmpty && bundleVersion.utf8.count <= 64 && nativeImportDigest(manifestSha256)
        }
    }

    public struct Change: Decodable, Identifiable, Sendable {
        public let id: String
        public let version: Int

        var valid: Bool {
            id.range(of: "^[a-z0-9-]{1,128}$", options: .regularExpression) != nil && version > 0
        }
    }

    public struct Plan: Decodable, Sendable {
        public let bundleVersion: String
        public let manifestSha256: String
        public let planSha256: String
        public let added: [Change]
        public let changed: [Change]
        public let downloadBytes: Int64

        var snapshot: Snapshot { .init(bundleVersion: bundleVersion, manifestSha256: manifestSha256) }

        var valid: Bool {
            let items = added + changed
            return snapshot.valid && nativeImportDigest(planSha256) && downloadBytes >= 0
                && items.allSatisfy(\.valid) && Set(items.map(\.id)).count == items.count
        }
    }

    public static let capability = "default-catalogue-update-v1"
    public let profile: String
    public let active: Snapshot
    public let update: Plan?

    private enum CodingKeys: String, CodingKey { case profile, active, update }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        profile = try fields.decode(String.self, forKey: .profile)
        active = try fields.decode(Snapshot.self, forKey: .active)
        guard fields.contains(.update) else { throw AuthoringFailure("DEFAULT_CATALOGUE_INTEGRITY") }
        update = try fields.decodeIfPresent(Plan.self, forKey: .update)
    }

    func checked() throws -> Self {
        guard profile == Self.capability, active.valid,
              update.map({ $0.valid && $0.manifestSha256 != active.manifestSha256 }) ?? true else {
            throw AuthoringFailure("DEFAULT_CATALOGUE_INTEGRITY")
        }
        return self
    }
}

public struct DefaultCatalogueUpdateReceipt: Decodable, Sendable {
    public let profile: String
    public let active: DefaultCatalogueUpdateCheck.Snapshot
    public let previous: DefaultCatalogueUpdateCheck.Snapshot
    public let downloadedBytes: Int64

    func checked(previous expected: DefaultCatalogueUpdateCheck.Snapshot,
                 plan: DefaultCatalogueUpdateCheck.Plan) throws -> Self {
        guard profile == DefaultCatalogueUpdateCheck.capability, previous == expected, active == plan.snapshot,
              (0...plan.downloadBytes).contains(downloadedBytes) else {
            throw AuthoringFailure("DEFAULT_CATALOGUE_INTEGRITY")
        }
        return self
    }
}

/// The floor release has its own active generation and requires an exact tag.
public struct FloorCatalogueUpdateCheck: Decodable, Sendable {
    public static let capability = "quiet-oak-floor-release-v1"
    public let profile: String
    public let tag: String
    public let active: DefaultCatalogueUpdateCheck.Snapshot
    public let update: DefaultCatalogueUpdateCheck.Plan?

    private enum CodingKeys: String, CodingKey { case profile, tag, active, update }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        profile = try fields.decode(String.self, forKey: .profile)
        tag = try fields.decode(String.self, forKey: .tag)
        active = try fields.decode(DefaultCatalogueUpdateCheck.Snapshot.self, forKey: .active)
        guard fields.contains(.update) else { throw AuthoringFailure("FLOOR_RELEASE_INVALID") }
        update = try fields.decodeIfPresent(DefaultCatalogueUpdateCheck.Plan.self, forKey: .update)
    }

    private static func validVersion(_ version: String) -> Bool {
        version.range(of: #"\A(?:0|[1-9][0-9]{0,7})(?:\.(?:0|[1-9][0-9]{0,7})){2}\z"#,
                      options: .regularExpression) != nil
    }

    public static func acceptsTag(_ tag: String) -> Bool {
        tag.hasPrefix("floor-v") && validVersion(String(tag.dropFirst("floor-v".count)))
    }

    func checked(tag expected: String) throws -> Self {
        guard profile == Self.capability, tag == expected, Self.acceptsTag(tag),
              active.valid, Self.validVersion(active.bundleVersion) else {
            throw AuthoringFailure("FLOOR_RELEASE_INVALID")
        }
        if let update {
            guard update.valid, "floor-v" + update.bundleVersion == tag,
                  update.manifestSha256 != active.manifestSha256,
                  (update.added + update.changed).allSatisfy({
                      $0.id == NativePrivateFloorCatalog.id && $0.version == NativePrivateFloorCatalog.version
                  }) else { throw AuthoringFailure("FLOOR_RELEASE_INVALID") }
        }
        return self
    }
}

public struct FloorCatalogueUpdateReceipt: Decodable, Sendable {
    public let profile: String
    public let tag: String
    public let active: DefaultCatalogueUpdateCheck.Snapshot
    public let previous: DefaultCatalogueUpdateCheck.Snapshot
    public let downloadedBytes: Int64

    public var state: FloorCatalogueUpdateState {
        .init(profile: profile, active: active.manifestSha256, previous: previous.manifestSha256)
    }

    func checked(check: FloorCatalogueUpdateCheck, plan: DefaultCatalogueUpdateCheck.Plan) throws -> Self {
        guard profile == FloorCatalogueUpdateCheck.capability, tag == check.tag,
              previous == check.active, active == plan.snapshot,
              downloadedBytes == plan.downloadBytes else {
            throw AuthoringFailure("FLOOR_RELEASE_INVALID")
        }
        return self
    }
}

public struct FloorCatalogueUpdateState: Decodable, Equatable, Sendable {
    public enum MutationReadback: Equatable, Sendable { case applied, unchanged, unresolved }
    public let profile: String
    public let activeManifestSha256: String
    public let previousManifestSha256: String?

    private enum CodingKeys: String, CodingKey { case profile, activeManifestSha256, previousManifestSha256 }

    fileprivate init(profile: String, active: String, previous: String) {
        self.profile = profile
        activeManifestSha256 = active
        previousManifestSha256 = previous
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        profile = try fields.decode(String.self, forKey: .profile)
        activeManifestSha256 = try fields.decode(String.self, forKey: .activeManifestSha256)
        guard fields.contains(.previousManifestSha256) else { throw AuthoringFailure("FLOOR_RELEASE_INVALID") }
        previousManifestSha256 = try fields.decodeIfPresent(String.self, forKey: .previousManifestSha256)
    }

    func checked() throws -> Self {
        guard profile == FloorCatalogueUpdateCheck.capability, nativeImportDigest(activeManifestSha256),
              previousManifestSha256.map({ nativeImportDigest($0) && $0 != activeManifestSha256 }) ?? true else {
            throw AuthoringFailure("FLOOR_RELEASE_INVALID")
        }
        return self
    }

    public func mutationReadback(before: Self, expectedActive: String, expectedPrevious: String) -> MutationReadback {
        if activeManifestSha256 == expectedActive && previousManifestSha256 == expectedPrevious { return .applied }
        return self == before ? .unchanged : .unresolved
    }
}
