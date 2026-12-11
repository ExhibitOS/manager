// SPDX-License-Identifier: Apache-2.0
import Foundation
import Darwin
#if DEBUG
import OSLog
#endif

public enum Mode: String, Codable, CaseIterable, Sendable { case beginner, expert }
public enum Step: String, Codable, CaseIterable, Sendable { case prepare, create, select, preview, publish }
public struct Presentation: Codable, Equatable, Sendable {
    public var format: Int
    public var revision: UInt64
    public var mode: Mode
    public var step: Step
    public var textScale: Int
    public init(format: Int = 1, revision: UInt64 = 0, mode: Mode = .beginner, step: Step = .prepare, textScale: Int = 100) {
        self.format = format; self.revision = revision; self.mode = mode; self.step = step; self.textScale = textScale
    }
}
public struct Installation: Decodable, Sendable, Identifiable {
    public let id: String
    public let kind: String
    public let path: String
    public let available: Bool
}
public struct Context: Decodable, Sendable {
    public let selectionToken: String
    public let activeId: String
    public let installations: [Installation]
}
public struct Job: Decodable, Sendable, Identifiable {
    public let id: String
    public let action: String
    public let state: String
    public let guidance: String?
}
public struct RuntimeStatus: Decodable, Sendable {
    public struct Readiness: Decodable, Sendable { public let ready: Bool }
    public let installed: Bool
    public let state: String
    public let version: String?
    public let readiness: Readiness
}
public struct NativePorts: Decodable, Sendable {
    public let web: UInt16
    public let api: UInt16
    public let database: UInt16
}
public struct NativeConfiguration: Decodable, Sendable {
    public let kind: String?
    public let tenantId: String?
    public let subject: String?
    public let ports: NativePorts
    public let manifestSha256: String
}
public struct NativeRuntime: Decodable, Sendable {
    public struct Readiness: Decodable, Sendable { public let ready: Bool }
    public let jobId: String?
    public let state: String
    public let ports: NativePorts
    public let readiness: Readiness
    public let errorCode: String?
    public let failureCode: String?
    public let postgresPid: UInt32?
    public let nodePid: UInt32?
    public let auxiliaryPid: UInt32?
    public let exits: [String: Int]
    public let logTruncated: Bool
    public var hasOwnedProcesses: Bool { postgresPid != nil || nodePid != nil || auxiliaryPid != nil }
}
public struct NativeOEXSaveOffer: Decodable, Sendable {
    public let attemptId: String
    public let exhibitionId: String
    public let etag: String
    public let requestId: String
}
public struct NativeHayesReceipt: Codable, Sendable {
    public let jobId: String
    public let receiptId: String
    public let receiptSha256: String
    public let completionFrameSha256: String
}

public struct NativeHostStatus: Decodable, Sendable {
    public struct Backup: Decodable, Sendable { public let id: String, backupId: String, manifestSha256: String, state: String }
    public struct Restoration: Decodable, Sendable { public let id: String, state: String; public let backupId: String? }
    public let busy: Bool
    public let operation: String
    public let configuration: NativeConfiguration?
    public let accountRequired: Bool
    public let runtime: NativeRuntime?
    public let errorCode: String?
    public let backup: Backup?
    public let restoration: Restoration?
    public let selectedOex: Bool?
    public let oex027Qualified: Bool?
    public let oex028Qualified: Bool?
    public let oexWorkspaceV6Qualified: Bool?
    public let oexWorkspaceV7Qualified: Bool?
    public let oexCurrentRailQualified: Bool?
    public let oexSaveOffer: NativeOEXSaveOffer?
    public let currentRailPublicationManifestSha256: String?
    public let freshImageReleaseConfigured: Bool?
    public let hayesOriginalReady: Bool?
    public let hayesReceipt: NativeHayesReceipt?
    let thumbnailPreviewTrace: DocumentValue?
    private let ordinaryBake: DocumentValue?

    public var supportsOrdinaryBake: Bool {
        guard !busy, operation != "activating_restore", selectedOex != true,
              errorCode == nil, configuration?.kind == "personal",
              let runtime, runtime.state == "ready", runtime.readiness.ready,
              runtime.errorCode == nil, runtime.failureCode == nil,
              let generation = runtime.jobId, NativeOrdinaryBakeSelector.isCanonicalID(generation),
              let manifest = configuration?.manifestSha256, NativeOrdinaryBakeWire.isSHA256(manifest),
              case .object(let fields)? = ordinaryBake,
              Set(fields.keys) == ["kind", "runtimeGeneration", "runtimeManifestSha256"]
        else { return false }
        return fields["kind"] == .string(NativeOrdinaryBakeSelector.mode)
            && fields["runtimeGeneration"] == .string(generation)
            && fields["runtimeManifestSha256"] == .string(manifest)
    }

    public var needsShutdown: Bool { busy || runtime?.hasOwnedProcesses == true }
}
public struct LocalAuthoringSession: Decodable, Sendable {
    public let tenantId: String
    public let principalId: String
    public let origin: String
    public let token: String
    var freshImageReleaseManifestSHA256: String? = nil
    /// Rotation is admitted only for the already selected local authority.
    /// A different account/origin or the same expired token cannot recover a host.
    public func isRenewal(of previous: LocalAuthoringSession) -> Bool {
        func canonicalToken(_ value: String) -> Bool {
            guard value.range(of: "^[A-Za-z0-9_-]{43}$", options: .regularExpression) != nil,
                  let bytes = Data(base64Encoded: value.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/") + "="), bytes.count == 32 else { return false }
            return bytes.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "") == value
        }
        return UUID(uuidString: tenantId) != nil && UUID(uuidString: principalId) != nil
            && tenantId.lowercased() == previous.tenantId.lowercased()
            && principalId.lowercased() == previous.principalId.lowercased()
            && origin == previous.origin && token != previous.token
            && canonicalToken(token) && canonicalToken(previous.token)
    }
}
public struct BridgeFailure: Error, LocalizedError, Sendable {
    public let code: String
    public init(_ code: String) { self.code = code }
    public var errorDescription: String? {
        switch code {
        case "NATIVE_HOSTING_RECONCILE_REQUIRED": "이전 공개 작업의 배포 상태부터 다시 확인하세요."
        case "NATIVE_HOSTING_UNAVAILABLE": "이 앱에는 온라인 공개 도구가 없습니다. 검증된 최신 앱을 설치하세요."
        case "HOSTED_KEYCHAIN_UNAVAILABLE": "macOS 키체인 접근을 확인하세요. 저장된 토큰은 그대로 보관됩니다."
        case "HOSTED_KEYCHAIN_STORE_FAILED": "토큰을 키체인에 저장하지 못했습니다. macOS 접근 허용을 확인하세요."
        case "HOSTED_TOKEN_INVALID", "HOSTED_TOKEN_REQUIRED": "Cloudflare 토큰과 필요한 권한을 확인하세요."
        case "HOSTED_PUBLIC_CONTENT_MISMATCH", "HOSTED_PUBLIC_CONTENT_UNAVAILABLE": "공개 주소에서 전시 파일을 아직 확인하지 못했습니다. 업로드를 반복하지 말고 배포 상태를 다시 확인하세요."
        case "HOSTED_PERMISSION_REQUIRED": "공개할 계정과 전시·비용 확인 항목을 확인하세요."
        case "HOSTED_OPERATION_UNCERTAIN", "HOSTED_RESULT_UNCERTAIN": "배포 결과를 확인해야 합니다. 같은 작업의 배포 상태를 다시 확인하세요."
        case "NATIVE_STATIC_OUTPUT_EXISTS": "이미 같은 위치에 파일이 있습니다. 기존 파일을 보관하고 다른 위치를 선택하세요."
        case "NATIVE_STATIC_OUTPUT_INVALID": "저장 위치를 사용할 수 없습니다. 접근할 수 있는 폴더를 선택하세요."
        case "NATIVE_STATIC_PRIVATE_EDITOR_UNAVAILABLE": "이 앱에는 개인 사본 편집을 포함하는 저장 도구가 없습니다."
        case "NATIVE_STATIC_PRIVATE_EDITOR_RIGHTS": "개인 사본을 제공하려면 포함된 작품과 자료에 CC0 표시·내보내기 권리가 필요합니다."
        case "NATIVE_STATIC_EXPORT_UNAVAILABLE": "이 앱에는 정적 전시 저장 도구가 없습니다. 검증된 최신 앱을 설치하세요."
        case "NATIVE_STATIC_STOP_PENDING": "전시 파일 저장을 정지하고 있습니다. 완료될 때까지 앱을 열어 두세요."
        case "NATIVE_STATIC_EXPORT_FAILED", "NATIVE_STATIC_EXPORT_INVALID": "전시 파일을 완성하지 못했습니다. 기존 파일을 보관하고 새 폴더에 다시 저장하세요."
        case "NATIVE_STATIC_VIEWER_RECEIPT_INVALID": "완료 기록과 내보낸 전시 파일이 일치하지 않습니다. 저장 폴더를 확인하세요."
        case "NATIVE_STATIC_VIEWER_UNAVAILABLE": "내보낸 전시를 열 수 없습니다. 잠시 후 다시 시도하세요."
        case "PROFILE_BUSY", "MANAGER_PROFILE_BUSY": "다른 Manager가 열려 있습니다. 해당 앱을 닫은 뒤 다시 확인하세요."
        case "NATIVE_HELPER_MISSING": "앱의 실행 파일을 찾을 수 없습니다. 앱을 다시 설치하세요."
        case "NATIVE_RUNTIME_PAYLOAD_INVALID": "로컬 제작 실행 패키지가 없거나 올바르지 않습니다. 제작 데이터와 백업을 삭제하지 말고 검증된 Manager 앱을 다시 설치하세요."
        case "NATIVE_UI_STATE_CHANGED": "설정이 바뀌었습니다. 다시 확인한 뒤 선택하세요."
        case "INITIAL_ACCOUNT_INVALID": "계정 형식과 비밀번호를 확인하세요. 영문·숫자 등으로 계정을 만들고 12자 이상의 비밀번호를 입력하세요."
        case "NATIVE_MIGRATION_REQUIRED": "기존 설치를 찾았습니다. 데이터 이전을 마친 뒤 네이티브 제작을 시작할 수 있습니다."
        case "NATIVE_RECOVERY_REQUIRED": "이전 로컬 작업이 남아 있습니다. 데이터를 보존한 채 복구 상태를 확인해야 합니다."
        case "NATIVE_STOP_REQUIRED": "로컬 제작을 정지한 뒤 다시 진행하세요."
        case "BACKUP_KEY_NEW_FILE_REQUIRED": "같은 이름의 파일이 있습니다. 키 파일을 덮어쓰지 않았습니다. 새 이름으로 저장하세요."
        case "BACKUP_KEY_PATH_INVALID": "키 파일은 작업 공간과 백업 폴더 밖의 안전한 위치에 저장하세요."
        case "BACKUP_KEY_WRITE_UNCERTAIN": "키 파일 저장을 확인하지 못했습니다. 생성된 파일을 보관하고 다시 확인하세요."
        case "NATIVE_RESTORE_TARGET_NOT_EMPTY": "이 작업 공간에는 데이터가 있습니다. 새 복구 작업 공간을 선택하세요."
        case "NATIVE_RESTORE_PENDING": "진행 중인 복원을 먼저 확인하세요. 기존 데이터와 복원 후보는 보관됩니다."
        case "NATIVE_RESTORE_CANDIDATE_CHANGED": "복원 후보나 백업이 이전 요청과 다릅니다. 원래 백업과 작업 공간을 다시 선택하세요."
        case "NATIVE_BACKUP_RESOURCE_BUDGET": "이 작업에 필요한 여유 공간이 부족합니다. 기존 백업을 보관하고 저장 위치를 확인하세요."
        case "NATIVE_OEX_IMPORT_PENDING": "OEX 가져오기 기록이 남아 있습니다. 기록을 확인하고 보관하세요."
        case "NATIVE_OEX_RELEASE_UNAVAILABLE": "현재 실행 패키지에서는 새 OEX 작업 공간을 사용할 수 없습니다. 기존 작업은 계속할 수 있습니다."
        case "NATIVE_OEX_WORKSPACE_BACKUP_UNAVAILABLE": "이 가져오기 작업 공간의 백업은 아직 지원되지 않습니다. 기존 작업 공간과 전시 파일을 보관하세요."
        case "NATIVE_OEX_CREATION_PENDING": "새 작업 공간의 생성 기록을 확인해야 합니다. 기존 작업과 생성 기록을 보관하세요."
        case "NATIVE_BOUNDED_IMPORT_PENDING": "완료되지 않은 OEX 가져오기 기록을 보관하고 확인하세요. 확인 전에는 로컬 제작을 시작할 수 없습니다."
        case "NATIVE_PORT_IN_USE": "다른 앱이 필요한 로컬 연결을 사용하고 있습니다. 해당 작업을 마친 뒤 다시 시작하세요."
        case "NATIVE_CANCELLED": "시작을 중단했습니다. 저장된 설정을 사용해 다시 시작할 수 있습니다."
        case "NATIVE_STOP_PENDING": "로컬 작업이 아직 정지 중입니다. 정지가 끝날 때까지 앱을 열어 두세요."
        case "NATIVE_PROCESS_EXITED": "로컬 제작 서비스가 종료되었습니다. 정지가 끝나면 다시 시작하세요."
        case "NATIVE_RUNTIME_DISTRIBUTION_PENDING": "이 실행 패키지는 배포 검증이 필요합니다. 검증된 앱을 설치하세요."
        case "NATIVE_TIMEOUT": "응답이 늦어지고 있습니다. 저장된 작업은 유지됩니다. 앱을 다시 열어 확인하세요."
        default: "상태를 확인하지 못했습니다. 기존 데이터를 보존하고 다시 확인하세요."
        }
    }
}

/// One inherited pipe session owns the existing Rust profile lock. There is no
/// network listener, shell, PATH lookup, or user-selected executable.
public actor NativeBridge {
    private let process: Process
    private let input: FileHandle
    private let output: FileHandle
    private let selectedOEXFormatValidation: (version: String, runtime: URL)?
    private var sequence: UInt64 = 0
    private var buffered = Data()
    private var ordinaryBakeLine: OrdinaryBakeLine?
    #if DEBUG
    private static let startupLog = Logger(subsystem: "org.exhibitos.manager.validation", category: "native-startup")
    private static let startupRPCs: Set<String> = [
        "context", "native_prepare", "native_start", "native_status", "native_authoring_session", "document_state"
    ]
    private static let startupStates: Set<String> = [
        "starting", "starting_database", "database_ready", "starting_services", "ready",
        "unavailable", "stopping", "stopped", "failed"
    ]
    private var lastStartupPhase = "no-status"
    private var lastStartupBusy = false

    private func observeStartupStatus(_ status: NativeHostStatus) {
        let phase = status.runtime.map { Self.startupStates.contains($0.state) ? $0.state : "other" } ?? "no-runtime"
        guard phase != lastStartupPhase || status.busy != lastStartupBusy else { return }
        lastStartupPhase = phase
        lastStartupBusy = status.busy
        Self.startupLog.notice("Native startup status phase=\(phase, privacy: .public) busy=\(status.busy, privacy: .public)")
    }
    #endif

    public init(helper: URL, profile: URL, freshSelectedOEX: Bool = false, freshWorkspacePorts: [String: UInt16]? = nil, temporaryDirectory: URL? = nil, workspaceV5ValidationRuntime: URL? = nil, workspaceV6ValidationRuntime: URL? = nil, workspaceV7ValidationRuntime: URL? = nil, requireExistingManagedProfile: Bool = false) throws {
        guard helper.isFileURL, profile.isFileURL,
              FileManager.default.isExecutableFile(atPath: helper.path) else {
            throw BridgeFailure("NATIVE_HELPER_MISSING")
        }
        let process = Process()
        let incoming = Pipe(), outgoing = Pipe()
        process.executableURL = helper
        process.arguments = ["--profile", profile.path] + (freshSelectedOEX ? ["--fresh-selected-oex"] : [])
        let validation = [("v5", workspaceV5ValidationRuntime), ("v6", workspaceV6ValidationRuntime),
                          ("v7", workspaceV7ValidationRuntime)].compactMap { version, runtime in
            runtime.map { (version, $0) }
        }
        guard validation.count <= 1 else { throw BridgeFailure("AUTOMATION_CONFIGURATION_INVALID") }
        if requireExistingManagedProfile {
            guard !freshSelectedOEX, freshWorkspacePorts == nil, validation.isEmpty else {
                throw BridgeFailure("AUTOMATION_CONFIGURATION_INVALID")
            }
            process.arguments?.append("--existing-managed-profile")
        }
        if let (validationVersion, runtime) = validation.first {
            #if DEBUG
            guard runtime.isFileURL, runtime.resolvingSymlinksInPath().path == runtime.path,
                  freshSelectedOEX == (freshWorkspacePorts != nil) else { throw BridgeFailure("AUTOMATION_PATH_INVALID") }
            if !freshSelectedOEX { process.arguments = ["--profile", profile.path, "--reopen-workspace-\(validationVersion)-validation", runtime.path] }
            #else
            throw BridgeFailure("AUTOMATION_CONFIGURATION_INVALID")
            #endif
        }
        if let ports = freshWorkspacePorts {
            guard Set(ports.keys) == ["web", "api", "database"], Set(ports.values).count == 3, ports.values.allSatisfy({ $0 >= 1024 }),
                  !FileManager.default.fileExists(atPath: profile.path) else { throw BridgeFailure("NATIVE_FRESH_WORKSPACE_REQUIRED") }
            let bytes = try JSONSerialization.data(withJSONObject: ports, options: [.sortedKeys])
            process.arguments = ["--profile", profile.path, "--fresh-workspace-ports", String(decoding: bytes, as: UTF8.self)]
            if let (validationVersion, runtime) = validation.first {
                process.arguments?.append(contentsOf: ["--selected-oex-\(validationVersion)-validation", runtime.path])
            } else if freshSelectedOEX {
                process.arguments?.append("--selected-oex9")
            }
        }
        // Legacy status may inspect system-installed engines, but never inherits
        // development PATH, credential environment, or a development checkout.
        process.environment = ["PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "HOME": NSHomeDirectory(), "LANG": "en_US.UTF-8"]
        if let temporaryDirectory {
            guard temporaryDirectory.isFileURL, temporaryDirectory.resolvingSymlinksInPath() == temporaryDirectory,
                  FileManager.default.fileExists(atPath: temporaryDirectory.path) else { throw BridgeFailure("AUTOMATION_PATH_INVALID") }
            process.environment?["TMPDIR"] = temporaryDirectory.path
        }
        process.standardInput = incoming
        process.standardOutput = outgoing
        process.standardError = FileHandle.nullDevice
        self.process = process
        self.input = incoming.fileHandleForWriting
        self.output = outgoing.fileHandleForReading
        self.selectedOEXFormatValidation = validation.first
        try process.run()
    }

    deinit {
        // EOF tells the helper to stop its owned native services before it
        // releases the profile. Closing a window keeps this bridge alive.
        try? input.close()
        try? output.close()
    }

    /// EOF requests owned shutdown; wait for the helper to release its profile
    /// before another native presentation reopens that same workspace.
    public func close() throws {
        guard ordinaryBakeLine == nil else { throw BridgeFailure("NATIVE_STATIC_STOP_PENDING") }
        try input.close()
        process.waitUntilExit()
        try output.close()
        guard process.terminationStatus == 0 else { throw BridgeFailure("NATIVE_HELPER_EXITED") }
    }
    /// A separate read-only helper receives only the held private snapshot FD.
    public func selectedOEXFormat(_ archive: NativeOEXArchive, currentRail: Bool = false) async throws -> String {
        guard let helper = process.executableURL else { throw BridgeFailure("NATIVE_HELPER_MISSING") }
        return try await archive.selectedFormat(helper: helper, validation: selectedOEXFormatValidation, currentRail: currentRail)
    }
    public func context() throws -> Context { try request("context") }
    public func presentation() throws -> Presentation { try request("presentation") }
    public func save(_ state: Presentation) throws -> Presentation {
        let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(state))
        return try request("save_presentation", fields: ["state": object])
    }
    public func status(_ context: Context) throws -> RuntimeStatus {
        try request("status", fields: ["selection_token": context.selectionToken])
    }
    public func jobs(_ context: Context) throws -> [Job] {
        try request("jobs", fields: ["selection_token": context.selectionToken])
    }

    public func authoringSession(_ context: Context) throws -> LocalAuthoringSession {
        try request("native_authoring_session", fields: ["selection_token": context.selectionToken])
    }
    public func publicationState(_ context: Context) throws -> NativePublicationState {
        try request("publication_state", fields: ["selection_token": context.selectionToken])
    }
    public func staticExportStatus(_ context: Context) throws -> NativeStaticExportStatus? {
        try request("static_export_status", fields: ["selection_token": context.selectionToken])
    }
    public func openStaticViewer(_ context: Context, jobId: String) throws -> NativeStaticViewerEntry {
        try request("static_viewer_open", fields: ["selection_token": context.selectionToken, "static_viewer_id": jobId])
    }
    public func closeStaticViewer(_ context: Context, viewerId: String) throws {
        let _: DocumentValue = try request("static_viewer_close", fields: ["selection_token": context.selectionToken, "static_viewer_id": viewerId])
    }
    public func startStaticExport(_ context: Context, publicationId: String, output: URL, privateEditor: Bool = false, nativeOriginalDetail: Bool = false,
                                  outputParentIdentity: (dev_t, ino_t)? = nil) throws -> NativeStaticExportStatus {
        try startStaticExport(context, publicationId: publicationId, output: output, privateEditor: privateEditor,
                              nativeOriginalDetail: nativeOriginalDetail, outputParentIdentity: outputParentIdentity, savedHead: nil)
    }
    func startStaticExport(_ context: Context, publicationId: String, output: URL, privateEditor: Bool, nativeOriginalDetail: Bool,
                           outputParentIdentity: (dev_t, ino_t)?, savedHead: DocumentValue?,
                           roomIndirect: NativeRoomIndirectRecipe? = nil) throws -> NativeStaticExportStatus {
        guard output.isFileURL else { throw BridgeFailure("NATIVE_STATIC_OUTPUT_INVALID") }
        var export: [String: Any] = ["publicationId": publicationId, "output": output.path]
        if privateEditor { export["privateEditor"] = true }
        if nativeOriginalDetail { export["detailMode"] = "native-detail-v1" }
        if let roomIndirect { export["roomIndirect"] = roomIndirect.rawValue }
        if let (device, inode) = outputParentIdentity {
            export["outputParentIdentity"] = ["device": UInt64(bitPattern: Int64(device)), "inode": UInt64(inode)]
        }
        if let savedHead { export["savedHead"] = try JSONSerialization.jsonObject(with: JSONEncoder().encode(savedHead)) }
        return try request("static_export", fields: ["selection_token": context.selectionToken, "export": export])
    }
    public func cancelStaticExport(_ context: Context) throws -> NativeStaticExportStatus? {
        try request("static_export_cancel", fields: ["selection_token": context.selectionToken])
    }
    public func hostingStatus(_ context: Context) throws -> NativeHostingStatus {
        try request("native_hosting_status", fields: ["selection_token": context.selectionToken])
    }
    public func hostingReview(_ context: Context) throws -> NativeHostingReview {
        try request("native_hosting_review", fields: ["selection_token": context.selectionToken])
    }
    public func hostingAccounts(_ context: Context, token: String) throws -> NativeHostingStatus {
        try request("native_hosting", fields: ["selection_token": context.selectionToken, "hosting": ["action": "accounts", "token": token]])
    }
    public func deployStatic(_ context: Context, token: String, accountId: String, review: NativeHostingReview, rightsConfirmed: Bool, costConfirmed: Bool) throws -> NativeHostingStatus {
        try request("native_hosting", fields: ["selection_token": context.selectionToken, "hosting": ["action": "deploy", "token": token, "account_id": accountId, "publication_id": review.source.publicationId, "expected_manifest_sha256": review.source.manifestSha256, "rights_confirmed": rightsConfirmed, "cost_confirmed": costConfirmed]])
    }
    public func reconcileHosting(_ context: Context, token: String) throws -> NativeHostingStatus {
        try request("native_hosting", fields: ["selection_token": context.selectionToken, "hosting": ["action": "reconcile", "token": token]])
    }
    public func cancelHosting(_ context: Context) throws -> NativeHostingStatus {
        try request("native_hosting_cancel", fields: ["selection_token": context.selectionToken])
    }
    public func savePublicationState(_ context: Context, state: NativePublicationState) throws -> NativePublicationState {
        let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(state))
        return try request("save_publication_state", fields: ["selection_token": context.selectionToken, "publication": object])
    }
    public func documentState(_ context: Context) throws -> NativeDocumentState {
        try request("document_state", fields: ["selection_token": context.selectionToken])
    }
    public func saveDocumentState(_ context: Context, state: NativeDocumentState) throws -> NativeDocumentState {
        let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(state))
        return try request("save_document_state", fields: ["selection_token": context.selectionToken, "document": object])
    }
    public func uploadState(_ context: Context) throws -> NativeUploadState {
        try request("upload_state", fields: ["selection_token": context.selectionToken])
    }
    public func gpuPreviewResources(_ context: Context, expectedManifestSHA256: String) throws -> Set<String> {
        let resources: NativeGPUPreviewResources = try request("native_gpu_preview_resources", fields: ["selection_token": context.selectionToken])
        return try resources.checked(expectedManifestSHA256: expectedManifestSHA256)
    }
    public func oexImportState(_ context: Context) throws -> NativeOEXImportState {
        try request("oex_import_state", fields: ["selection_token": context.selectionToken])
    }
    public func saveOEXImportState(_ context: Context, state: NativeOEXImportState) throws -> NativeOEXImportState {
        let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(state))
        return try request("save_oex_import_state", fields: ["selection_token": context.selectionToken, "oex_import": object])
    }
    public func saveUploadState(_ context: Context, state: NativeUploadState) throws -> NativeUploadState {
        let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(state))
        return try request("save_upload_state", fields: ["selection_token": context.selectionToken, "transfer": object])
    }
    public func furnishingThumbnailState(_ context: Context) throws -> NativeFurnishingThumbnailState {
        try request("furnishing_thumbnail_state", fields: ["selection_token": context.selectionToken])
    }
    public func saveFurnishingThumbnailState(_ context: Context, state: NativeFurnishingThumbnailState) throws -> NativeFurnishingThumbnailState {
        let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(state))
        return try request("save_furnishing_thumbnail_state", fields: ["selection_token": context.selectionToken, "thumbnail": object])
    }
    public func nativeStatus(_ context: Context) throws -> NativeHostStatus {
        try request("native_status", fields: ["selection_token": context.selectionToken])
    }
    public func prepare(_ context: Context, subject: String? = nil, password: String? = nil) throws -> NativeHostStatus {
        var fields: [String: Any] = ["selection_token": context.selectionToken]
        if let subject, let password { fields["account"] = ["subject": subject, "password": password] }
        return try request("native_prepare", fields: fields)
    }
    public func start(_ context: Context) throws -> NativeHostStatus {
        try start(context, thumbnailPreviewTraceID: nil)
    }
    func start(_ context: Context, thumbnailPreviewTraceID: String?) throws -> NativeHostStatus {
        var fields = ["selection_token": context.selectionToken]
        if let thumbnailPreviewTraceID { fields["thumbnail_preview_trace_id"] = thumbnailPreviewTraceID }
        return try request("native_start", fields: fields)
    }
    public func selectBoundedOEX(_ context: Context) throws {
        let _: DocumentValue = try request("native_oex_select", fields: ["selection_token": context.selectionToken])
    }
    public func executeHayesOriginal(_ context: Context, jobId: String, artworkId: String,
                                     artworkRevision: Int, workerRuntime: URL? = nil) throws -> NativeHostStatus {
        var input: [String: Any] = ["binding": ["jobId": jobId, "artworkId": artworkId, "artworkRevision": artworkRevision]]
        if let workerRuntime {
            guard workerRuntime.isFileURL else { throw BridgeFailure("HAYES_OPERATION_UNAVAILABLE") }
            input["workerRuntime"] = workerRuntime.path
        }
        return try request("native_hayes_execute", fields: ["selection_token": context.selectionToken, "hayes_execute": input])
    }
    public func hayesRelease(_ context: Context, jobId: String, currentArtworkRevision: Int? = nil) throws -> NativeHayesReceipt {
        var fields: [String: Any] = ["selection_token": context.selectionToken, "hayes_job_id": jobId]
        if let currentArtworkRevision { fields["hayes_current_artwork_revision"] = currentArtworkRevision }
        let receipt: NativeHayesReceipt = try request("native_hayes_release", fields: fields)
        guard receipt.jobId == jobId else { throw BridgeFailure("HAYES_RELEASE_UNCONFIRMED") }
        return receipt
    }
    func finishedHayesRelease(_ context: Context, jobId: String, artworkId: String, revision: Int,
                              displaySHA256: String) throws -> NativeHayesReceipt {
        let receipt: NativeHayesReceipt = try request("native_hayes_release", fields: [
            "selection_token": context.selectionToken, "hayes_job_id": jobId,
            "hayes_current_artwork_revision": revision, "hayes_finished_artwork_id": artworkId,
            "hayes_finished_display_sha256": displaySHA256
        ])
        guard receipt.jobId == jobId else { throw BridgeFailure("HAYES_RELEASE_UNCONFIRMED") }
        return receipt
    }
    public func executeHayesAndWait(_ context: Context, jobId: String, artworkId: String,
                                   artworkRevision: Int, workerRuntime: URL? = nil) async throws -> NativeHayesReceipt {
        let before = try nativeStatus(context)
        guard before.hayesOriginalReady == true, let generation = before.runtime?.jobId else {
            throw BridgeFailure("HAYES_OPERATION_UNAVAILABLE")
        }
        let started = try executeHayesOriginal(context, jobId: jobId, artworkId: artworkId,
                                               artworkRevision: artworkRevision, workerRuntime: workerRuntime)
        guard started.operation == "importing_hayes" else { throw BridgeFailure("HAYES_OPERATION_UNAVAILABLE") }
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: .seconds(195))
        while clock.now < deadline {
            let status = try nativeStatus(context)
            if !status.busy {
                if let code = status.errorCode { throw BridgeFailure(code) }
                guard status.runtime?.jobId == generation, let receipt = status.hayesReceipt,
                      receipt.jobId == jobId else { throw BridgeFailure("HAYES_OPERATION_UNAVAILABLE") }
                return receipt
            }
            try await Task.sleep(for: .milliseconds(350))
        }
        throw BridgeFailure("HAYES_OPERATION_UNAVAILABLE")
    }
    public func runBoundedOEX(_ context: Context) throws -> NativeHostStatus {
        try request("native_oex_run", fields: ["selection_token": context.selectionToken])
    }
    public func authorizeBoundedOEXSave(_ context: Context, offer: NativeOEXSaveOffer) throws {
        let _: DocumentValue = try request("native_oex_save_authorize", fields: ["selection_token": context.selectionToken,
            "oex_save": ["attemptId": offer.attemptId, "exhibitionId": offer.exhibitionId, "requestId": offer.requestId, "etag": offer.etag]])
    }
    public func reportBoundedOEXSave(_ context: Context, offer: NativeOEXSaveOffer, etag: String) throws {
        let _: DocumentValue = try request("native_oex_save_observed", fields: ["selection_token": context.selectionToken,
            "oex_save": ["attemptId": offer.attemptId, "exhibitionId": offer.exhibitionId, "requestId": offer.requestId, "etag": etag]])
    }
    public func stop(_ context: Context) throws -> NativeHostStatus {
        try request("native_stop", fields: ["selection_token": context.selectionToken])
    }
    public func createBackupKey(_ context: Context, at path: URL) throws {
        guard path.isFileURL else { throw BridgeFailure("NATIVE_BACKUP_INPUT_INVALID") }
        let _: DocumentValue = try request("native_maintenance", fields: ["selection_token": context.selectionToken, "maintenance": ["action": "create_key", "path": path.path]])
    }
    public func canCreateOEXWorkspace(_ context: Context) throws -> Bool {
        try request("native_maintenance", fields: ["selection_token": context.selectionToken, "maintenance": ["action": "check_oex_workspace"]])
    }
    public func createOEXWorkspace(_ context: Context) throws -> Context {
        try request("native_maintenance", fields: ["selection_token": context.selectionToken, "maintenance": ["action": "create_oex_workspace", "acknowledged": true]])
    }
    public func createRecoveryWorkspace(_ context: Context) throws -> Context {
        try request("native_maintenance", fields: ["selection_token": context.selectionToken, "maintenance": ["action": "create_recovery", "acknowledged": true]])
    }
    public func selectWorkspace(_ context: Context, id: String) throws -> Context {
        try request("native_maintenance", fields: ["selection_token": context.selectionToken, "maintenance": ["action": "select", "id": id, "acknowledged": true]])
    }
    public func backup(_ context: Context, key: URL, destination: URL) throws -> NativeHostStatus {
        guard key.isFileURL, destination.isFileURL else { throw BridgeFailure("NATIVE_BACKUP_INPUT_INVALID") }
        return try request("native_backup", fields: ["selection_token": context.selectionToken, "backup": ["keyFile": key.path, "destination": destination.path]])
    }
    public func restore(_ context: Context, key: URL, source: URL) throws -> NativeHostStatus {
        guard key.isFileURL, source.isFileURL else { throw BridgeFailure("NATIVE_BACKUP_INPUT_INVALID") }
        return try request("native_maintenance", fields: ["selection_token": context.selectionToken, "maintenance": ["action": "stage_restore", "source": source.path, "keyFile": key.path]])
    }
    public func activateRestoration(_ context: Context, id: String) throws -> NativeHostStatus {
        try request("native_maintenance", fields: ["selection_token": context.selectionToken, "maintenance": ["action": "activate_restore", "id": id]])
    }

    private func request<T: Decodable>(_ command: String, fields: [String: Any] = [:]) throws -> T {
        guard ordinaryBakeLine == nil else { throw BridgeFailure("NATIVE_STATIC_STOP_PENDING") }
        guard process.isRunning else { throw BridgeFailure("NATIVE_HELPER_EXITED") }
        try Task.checkCancellation()
        sequence += 1
        #if DEBUG
        let traceStartup = Self.startupRPCs.contains(command)
        if traceStartup && (command == "native_prepare" || command == "native_start") {
            Self.startupLog.notice("Native startup request rpc=\(command, privacy: .public) sequence=\(self.sequence, privacy: .public)")
        }
        #endif
        var frame = fields
        frame["version"] = 1; frame["id"] = sequence; frame["command"] = command
        var data = try JSONSerialization.data(withJSONObject: frame)
        guard data.count < 3_145_728 else { throw BridgeFailure("NATIVE_PROTOCOL_INVALID") }
        data.append(10)
        defer { data.resetBytes(in: data.startIndex..<data.endIndex) }
        try input.write(contentsOf: data)
        // Once a frame is sent, drain its reply even if the calling view
        // disappears. Cancelling one view must not terminate the shared helper
        // or leave the next transaction reading this response.
        let deadline = ContinuousClock.now.advanced(by: .seconds(60))
        while !buffered.contains(10) {
            if ContinuousClock.now >= deadline {
                #if DEBUG
                if traceStartup {
                    Self.startupLog.error("Native startup IPC reply deadline rpc=\(command, privacy: .public) sequence=\(self.sequence, privacy: .public) lastPhase=\(self.lastStartupPhase, privacy: .public) lastBusy=\(self.lastStartupBusy, privacy: .public)")
                }
                #endif
                #if DEBUG
                if traceStartup {
                    // Only fixed RPC names and bounded status metadata; never frame fields.
                    let diagnostic = "Native startup timeout kind=ipc-reply-deadline rpc=\(command) sequence=\(sequence) lastPhase=\(lastStartupPhase) lastBusy=\(lastStartupBusy)\n"
                    try? FileHandle.standardError.write(contentsOf: Data(diagnostic.utf8))
                }
                #endif
                process.terminate()
                throw BridgeFailure("NATIVE_TIMEOUT")
            }
            var descriptor = pollfd(fd: output.fileDescriptor, events: Int16(POLLIN), revents: 0)
            let ready = Darwin.poll(&descriptor, 1, 100)
            if ready < 0 && errno == EINTR { continue }
            guard ready >= 0 else { throw BridgeFailure("NATIVE_PROTOCOL_INVALID") }
            if ready == 0 { continue }
            // Foundation's read(upToCount:) can fill the requested length on
            // a pipe, waiting beyond our deadline after a short JSON response.
            // A single POSIX read returns the bytes currently available.
            var bytes = [UInt8](repeating: 0, count: 4096)
            let count = Darwin.read(output.fileDescriptor, &bytes, bytes.count)
            if count < 0 && errno == EINTR { continue }
            guard count > 0 else {
                throw BridgeFailure("NATIVE_HELPER_EXITED")
            }
            buffered.append(contentsOf: bytes.prefix(count))
            guard buffered.count <= 4 * 1024 * 1024 else {
                process.terminate(); throw BridgeFailure("NATIVE_PROTOCOL_INVALID")
            }
        }
        let newline = buffered.firstIndex(of: 10)!
        let response = buffered.prefix(upTo: newline)
        buffered.removeSubrange(...newline)
        guard let object = try JSONSerialization.jsonObject(with: response) as? [String: Any],
              (object["version"] as? Int) == 1,
              (object["id"] as? UInt64) == sequence else { throw BridgeFailure("NATIVE_PROTOCOL_INVALID") }
        if let error = object["error"] as? [String: Any] {
            throw BridgeFailure(error["code"] as? String ?? "NATIVE_PROTOCOL_INVALID")
        }
        guard var result = object["result"] else { throw BridgeFailure("NATIVE_PROTOCOL_INVALID") }
        if var status = result as? [String: Any], status["ordinaryBake"] != nil {
            if command != "native_status" || (try? NativeOrdinaryBakeWire.replyEnvelope(response, id: sequence)) == nil {
                status.removeValue(forKey: "ordinaryBake")
                result = status
            }
        }
        let decoded = try JSONDecoder().decode(T.self, from: JSONSerialization.data(withJSONObject: result, options: .fragmentsAllowed))
        #if DEBUG
        if traceStartup, let status = decoded as? NativeHostStatus {
            observeStartupStatus(status)
        }
        #endif
        return decoded
    }
}

extension NativeBridge {
    private final class OrdinaryBakeLine {
        let id: UInt64
        let command: String
        let owner: NativeOrdinaryBakeWire.LineOwner
        let selectionToken: String
        let activeId: String
        let selector: NativeOrdinaryBakeSelector
        let lifetime: NativeOrdinaryBakeLifetime
        var data: Data
        var written = 0
        var damaged = false

        init(id: UInt64, command: String, context: Context, selector: NativeOrdinaryBakeSelector,
             lifetime: NativeOrdinaryBakeLifetime, owner: NativeOrdinaryBakeWire.LineOwner, data: Data) {
            self.id = id
            self.command = command
            self.owner = owner
            selectionToken = context.selectionToken
            activeId = context.activeId
            self.selector = selector
            self.lifetime = lifetime
            self.data = data
        }

        func erase() {
            data.resetBytes(in: data.startIndex..<data.endIndex)
        }
    }

    func startOrdinaryBake(_ context: Context, selector: NativeOrdinaryBakeSelector, lifetime: NativeOrdinaryBakeLifetime,
                           publicationId: String,
                           output: URL, outputParentIdentity: (device: dev_t, inode: ino_t),
                           savedHead: DocumentValue) throws -> NativeOrdinaryBakeWire.StatusReply {
        guard selector.jobId == nil, NativeOrdinaryBakeSelector.isCanonicalID(publicationId), output.isFileURL,
              output.path.hasPrefix("/"), outputParentIdentity.inode != 0,
              case .object(let head) = savedHead,
              Set(head.keys) == ["exhibitionId", "etag", "revision", "editVersion", "requestId", "revisionSha256"]
        else { throw NativeOrdinaryBakeWire.protocolFailure }
        let export: [String: Any] = [
            "publicationId": publicationId, "output": output.path, "privateEditor": false,
            "savedHead": try NativeOrdinaryBakeWire.json(savedHead),
            "outputParentIdentity": ["device": UInt64(bitPattern: Int64(outputParentIdentity.device)),
                                     "inode": UInt64(outputParentIdentity.inode)],
            "ordinaryBake": try NativeOrdinaryBakeWire.json(selector),
        ]
        guard case .status(let status) = try beginOrdinaryBakeLine("static_export", context: context, selector: selector,
                                                                 lifetime: lifetime, fields: ["export": export]) else {
            throw NativeOrdinaryBakeWire.protocolFailure
        }
        return status
    }

    func ordinaryBakeStatus(_ context: Context, selector: NativeOrdinaryBakeSelector,
                            lifetime: NativeOrdinaryBakeLifetime) throws -> NativeOrdinaryBakeWire.StatusReply {
        guard case .status(let status) = try beginOrdinaryBakeSelectorLine("static_export_status", context: context,
                                                                         selector: selector, lifetime: lifetime)
        else { throw NativeOrdinaryBakeWire.protocolFailure }
        return status
    }

    func cancelOrdinaryBake(_ context: Context, selector: NativeOrdinaryBakeSelector,
                            lifetime: NativeOrdinaryBakeLifetime) throws -> NativeOrdinaryBakeWire.StatusReply {
        guard selector.jobId != nil else { throw NativeOrdinaryBakeWire.protocolFailure }
        guard case .status(let status) = try beginOrdinaryBakeSelectorLine("static_export_cancel", context: context,
                                                                         selector: selector, lifetime: lifetime)
        else { throw NativeOrdinaryBakeWire.protocolFailure }
        return status
    }

    func exchangeOrdinaryBakeCapture(_ context: Context, selector: NativeOrdinaryBakeSelector,
                                     lifetime: NativeOrdinaryBakeLifetime,
                                     capture: NativeOrdinaryBakeWire.Capture) throws -> NativeOrdinaryBakeWire.CaptureReply {
        guard selector.jobId != nil else { throw NativeOrdinaryBakeWire.protocolFailure }
        guard case .capture(let reply) = try beginOrdinaryBakeSelectorLine(
            "static_export_bake_capture", context: context, selector: selector, lifetime: lifetime,
            fields: ["capture": try capture.fields(selector: selector)]
        ) else { throw NativeOrdinaryBakeWire.protocolFailure }
        return reply
    }

    /// Reuse the closed existing Viewer wire on the exact original
    /// completed Bake owner. Only a fully sent original Viewer line may
    /// continue its reply drain; this path never starts a second request.
    func requestOrdinaryBakeViewer(_ context: Context, selector: NativeOrdinaryBakeSelector,
                                   lifetime: NativeOrdinaryBakeLifetime,
                                   operation: NativeOrdinaryBakeWire.ViewerOperation) throws -> NativeOrdinaryBakeWire.Reply {
        let identifier = try operation.identifier(for: selector)
        do {
            return try beginOrdinaryBakeLine(operation.command, context: context, selector: selector, lifetime: lifetime,
                                            fields: ["static_viewer_id": identifier])
        } catch {
            guard let line = ordinaryBakeLine, line.activeId == context.activeId,
                  line.selectionToken == context.selectionToken, line.selector == selector,
                  line.command == operation.command, line.owner == .viewer(identifier), line.lifetime === lifetime else { throw error }
            while !line.damaged,
                  line.owner.permitsViewerReplyDrain(identifier: identifier, written: line.written, lineBytes: line.data.count),
                  ContinuousClock.now < lifetime.drainCutoff {
                do { return try finishOrdinaryBakeLine(line) }
                catch {
                    guard ordinaryBakeLine === line, !line.damaged else { throw error }
                }
            }
            throw BridgeFailure("NATIVE_STATIC_STOP_PENDING")
        }
    }

    /// The caller must positively rejoin the original ready Session and operation before continuing a held line.
    /// No payload is accepted here: a continuation can only finish the exact original bytes and receive their reply.
    func continueOrdinaryBakeLine(_ context: Context, selector: NativeOrdinaryBakeSelector,
                                  lifetime: NativeOrdinaryBakeLifetime, command: String) throws -> NativeOrdinaryBakeWire.Reply {
        guard let line = ordinaryBakeLine, line.owner.permitsSelectorContinuation,
              line.activeId == context.activeId, line.selectionToken == context.selectionToken,
              line.command == command, line.selector == selector, line.lifetime === lifetime, !line.damaged else {
            throw BridgeFailure("NATIVE_STATIC_STOP_PENDING")
        }
        return try finishOrdinaryBakeLine(line)
    }

    private func beginOrdinaryBakeSelectorLine(_ command: String, context: Context, selector: NativeOrdinaryBakeSelector,
                                                lifetime: NativeOrdinaryBakeLifetime,
                                                fields: [String: Any] = [:]) throws -> NativeOrdinaryBakeWire.Reply {
        var fields = fields
        fields["ordinaryBake"] = try NativeOrdinaryBakeWire.json(selector)
        return try beginOrdinaryBakeLine(command, context: context, selector: selector, lifetime: lifetime, fields: fields)
    }

    private func beginOrdinaryBakeLine(_ command: String, context: Context, selector: NativeOrdinaryBakeSelector,
                                       lifetime: NativeOrdinaryBakeLifetime,
                                       fields: [String: Any]) throws -> NativeOrdinaryBakeWire.Reply {
        guard ordinaryBakeLine == nil else { throw BridgeFailure("NATIVE_STATIC_STOP_PENDING") }
        guard selector.valid, buffered.isEmpty, sequence < UInt64.max else { throw NativeOrdinaryBakeWire.protocolFailure }
        guard process.isRunning else { throw BridgeFailure("NATIVE_HELPER_EXITED") }
        try Task.checkCancellation()
        var fields = fields
        fields["selection_token"] = context.selectionToken
        let next = sequence + 1
        let data = try NativeOrdinaryBakeWire.line(command: command, id: next, fields: fields)
        let owner = (fields["static_viewer_id"] as? String).map(NativeOrdinaryBakeWire.LineOwner.viewer) ?? .selector
        let line = OrdinaryBakeLine(id: next, command: command, context: context, selector: selector,
                                    lifetime: lifetime, owner: owner, data: data)
        sequence = next
        ordinaryBakeLine = line
        return try finishOrdinaryBakeLine(line)
    }

    private func finishOrdinaryBakeLine(_ line: OrdinaryBakeLine) throws -> NativeOrdinaryBakeWire.Reply {
        let deadline = min(ContinuousClock.now.advanced(by: .seconds(5)), line.lifetime.drainCutoff)
        let reply: [String: Any]
        do {
            guard process.isRunning else {
                line.damaged = true
                throw BridgeFailure("NATIVE_HELPER_EXITED")
            }
            if line.written < line.data.count {
                try Task.checkCancellation()
                try writeOrdinaryBakeSuffix(line, until: min(deadline, line.lifetime.writeCutoff))
            }
            guard !line.damaged else { throw NativeOrdinaryBakeWire.protocolFailure }
            reply = try readOrdinaryBakeReply(line, until: deadline)
            guard ContinuousClock.now < line.lifetime.drainCutoff else {
                line.damaged = true
                throw BridgeFailure("NATIVE_TIMEOUT")
            }
        } catch {
            if line.written == 0, !line.damaged {
                sequence -= 1
                ordinaryBakeLine = nil
                line.erase()
                throw error
            }
            throw BridgeFailure("NATIVE_STATIC_STOP_PENDING")
        }

        if let error = reply["error"] as? [String: String], let code = error["code"] {
            releaseOrdinaryBakeLine(line)
            throw BridgeFailure(code)
        }
        do {
            guard let result = reply["result"] as? [String: Any] else { throw NativeOrdinaryBakeWire.protocolFailure }
            let bytes = try JSONSerialization.data(withJSONObject: result)
            let typed: NativeOrdinaryBakeWire.Reply
            switch line.command {
            case "static_export_bake_capture":
                let value = try JSONDecoder().decode(DocumentValue.self, from: bytes)
                typed = .capture(try NativeOrdinaryBakeWire.CaptureReply(value, selector: line.selector))
            case "static_viewer_open":
                let value = try JSONDecoder().decode(DocumentValue.self, from: bytes)
                typed = .viewerOpened(try NativeOrdinaryBakeWire.viewerEntry(value, data: bytes))
            case "static_viewer_close":
                let value = try JSONDecoder().decode(DocumentValue.self, from: bytes)
                try NativeOrdinaryBakeWire.verifyViewerClose(value)
                typed = .viewerClosed
            default:
                typed = .status(try NativeOrdinaryBakeWire.StatusReply(bytes, selector: line.selector))
            }
            guard ContinuousClock.now < line.lifetime.drainCutoff else { throw BridgeFailure("NATIVE_TIMEOUT") }
            releaseOrdinaryBakeLine(line)
            return typed
        } catch {
            line.damaged = true
            line.erase()
            throw BridgeFailure("NATIVE_STATIC_STOP_PENDING")
        }
    }

    private func releaseOrdinaryBakeLine(_ line: OrdinaryBakeLine) {
        buffered.resetBytes(in: buffered.startIndex..<buffered.endIndex)
        buffered.removeAll(keepingCapacity: true)
        line.erase()
        ordinaryBakeLine = nil
    }

    private func writeOrdinaryBakeSuffix(_ line: OrdinaryBakeLine, until deadline: ContinuousClock.Instant) throws {
        let fd = input.fileDescriptor
        let flags = fcntl(fd, F_GETFL)
        let noSignal = fcntl(fd, F_GETNOSIGPIPE)
        guard flags >= 0, noSignal >= 0, fcntl(fd, F_SETNOSIGPIPE, 1) == 0 else {
            throw NativeOrdinaryBakeWire.protocolFailure
        }
        defer {
            let restoredFlags = fcntl(fd, F_SETFL, flags)
            let restoredSignal = fcntl(fd, F_SETNOSIGPIPE, noSignal)
            if restoredFlags != 0 || restoredSignal != 0 { line.damaged = true }
        }
        guard fcntl(fd, F_SETFL, flags | O_NONBLOCK) == 0 else { throw NativeOrdinaryBakeWire.protocolFailure }
        while line.written < line.data.count {
            try waitForOrdinaryBakePipe(fd, events: Int16(POLLOUT), line: line, until: deadline)
            let offset = line.written
            let count = try line.data.withUnsafeBytes { bytes -> Int in
                guard let start = bytes.baseAddress else { return 0 }
                return try line.lifetime.writeBefore(deadline) {
                    Darwin.write(fd, start.advanced(by: offset), bytes.count - offset)
                }
            }
            if count < 0 && (errno == EINTR || errno == EAGAIN) { continue }
            guard count > 0 else {
                line.damaged = true
                throw NativeOrdinaryBakeWire.protocolFailure
            }
            line.written += count
        }
    }

    private func readOrdinaryBakeReply(_ line: OrdinaryBakeLine,
                                       until deadline: ContinuousClock.Instant) throws -> [String: Any] {
        while !buffered.contains(10) {
            try waitForOrdinaryBakePipe(output.fileDescriptor, events: Int16(POLLIN), line: line, until: deadline)
            var bytes = [UInt8](repeating: 0, count: 4096)
            let count = Darwin.read(output.fileDescriptor, &bytes, bytes.count)
            if count < 0 && errno == EINTR { continue }
            guard count > 0, buffered.count <= NativeOrdinaryBakeWire.lineLimit - count else {
                line.damaged = true
                throw NativeOrdinaryBakeWire.protocolFailure
            }
            buffered.append(contentsOf: bytes.prefix(count))
        }
        guard ContinuousClock.now < deadline else { throw BridgeFailure("NATIVE_TIMEOUT") }
        do {
            guard !line.damaged, buffered.last == 10,
                  buffered.firstIndex(of: 10) == buffered.index(before: buffered.endIndex)
            else { throw NativeOrdinaryBakeWire.protocolFailure }
            return try NativeOrdinaryBakeWire.replyEnvelope(buffered.dropLast(), id: line.id)
        } catch {
            line.damaged = true
            throw error
        }
    }

    private func waitForOrdinaryBakePipe(_ fd: Int32, events: Int16, line: OrdinaryBakeLine,
                                         until deadline: ContinuousClock.Instant) throws {
        while ContinuousClock.now < deadline {
            var descriptor = pollfd(fd: fd, events: events, revents: 0)
            let ready = Darwin.poll(&descriptor, 1, 25)
            if ready < 0 && errno == EINTR { continue }
            if ready > 0 && descriptor.revents & events != 0 {
                guard ContinuousClock.now < deadline else { throw BridgeFailure("NATIVE_TIMEOUT") }
                return
            }
            if ready == 0 { continue }
            line.damaged = true
            throw NativeOrdinaryBakeWire.protocolFailure
        }
        throw BridgeFailure("NATIVE_TIMEOUT")
    }
}
