// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import OSLog
import AppKit
import ManagerCore

@MainActor
final class ManagerModel: ObservableObject {
    @Published private var selection = PresentationSelection()
    var presentation: Presentation? { selection.value }
    private var presentationSave: Task<Void, Never>?
    private var presentationSaveFailure: BridgeFailure?
    var presentationPending: Bool { selection.hasPendingSave }
    @Published private(set) var context: Context? {
        didSet { if oldValue?.selectionToken != context?.selectionToken || oldValue?.activeId != context?.activeId { invalidateRetainedAuthoring() } }
    }
    @Published private(set) var native: NativeHostStatus? {
        didSet {
            staticExport.revokeOrdinaryBakeViewerWriteIfSessionChanged()
            if !ready || oldValue?.runtime?.jobId != native?.runtime?.jobId
                || oldValue?.configuration?.manifestSha256 != native?.configuration?.manifestSha256 {
                exhibitions.invalidateCatalogThumbnailAuthority()
            }
            if let binding = retainedAuthoring, let current = native, !current.busy,
               !binding.matches(context: context, status: current, requireReady: false) { invalidateRetainedAuthoring() }
            if retainedAuthoring != nil, !ready { authoringHealthPending = true }
            exhibitions.viewportController.runtimeAvailable = authoringReady
            exhibitions.configurePublicationWatermark(native?.configuration, ready: ready)
            exhibitions.configureFloorRuntime(native?.configuration, ready: ready || retainsAuthoringViewport)
            publication.configureWatermarkRuntime(native?.configuration, ready: ready,
                liveRailManifest: native?.currentRailPublicationManifestSha256, liveJobId: native?.runtime?.jobId)
            if oldValue?.runtime?.hasOwnedProcesses == true, native?.runtime?.hasOwnedProcesses == false,
               native?.needsShutdown == false, native?.busy == false,
               let manifest = native?.configuration?.manifestSha256, oldValue?.configuration?.manifestSha256 == manifest {
                let stoppedAuthoring = authoring
                Task { [weak self] in
                    guard let self, self.authoring === stoppedAuthoring, self.native?.configuration?.manifestSha256 == manifest,
                          self.native?.needsShutdown == false, self.native?.runtime?.hasOwnedProcesses == false else { return }
                    await stoppedAuthoring.ownedImportRuntimeDidStop(manifestSHA256: manifest)
                }
            }
        }
    }
    @Published var accountSubject = ""
    @Published var accountPassword = ""
    @Published private(set) var quitting = false {
        didSet { if quitting { statusGeneration = UUID(); invalidateRetainedAuthoring(); authoring.invalidateGPUPreview() } }
    }
    @Published private(set) var jobs: [Job] = []
    @Published private(set) var busy = false {
        didSet { if busy { statusGeneration = UUID() } }
    }
    private var statusGeneration = UUID()
    private var pollingStatus = false
    @Published private(set) var failure: BridgeFailure?
    @Published private(set) var authoring = AuthoringModel()
    @Published private(set) var exhibitions = ExhibitionModel()
    @Published private(set) var publication = PublicationModel()
    @Published private(set) var staticExport = StaticExportModel()
    @Published private(set) var hosting = HostingModel()
    @Published private(set) var maintenanceNotice = ""
    @Published private(set) var maintenanceProgress: String?
    @Published private(set) var backupLocation: URL?
    var pendingRestoration: Bool { native?.restoration.map { $0.state != "activated" } == true }
    var canMaintain: Bool { !connectedAuthoringRequestInFlight && !busy && !runtimeBusy && !quitting && !hasUnsavedAuthoring && !authoring.busy && !authoring.modelWorkerPending && !authoring.gpuPreviewPending && !exhibitions.busy && !exhibitions.oexImport.busy && !exhibitions.oexImport.hasPendingWork && !publication.busy && !staticExport.hasUnsettledExport && !hosting.running && !hosting.busy && context != nil }
    var hasUnsavedAuthoring: Bool { authoring.dirty || authoring.hasWaitingIntake || exhibitions.dirty || exhibitions.oexImport.hasFile }
    private var bridge: NativeBridge?
    private var pollTask: Task<Void, Never>?
    private var authoringConnection: (jobID: String?, task: Task<Void, Never>)?
    @Published private(set) var authoringConnectionStatus: String?
    struct RetainedAuthoring {
        let selectedOex: Bool
        let selectionToken: String
        let installationId: String
        let runtimeJobId: String
        let nodePid: UInt32
        let postgresPid: UInt32
        let auxiliaryPid: UInt32?
        let manifest: String
        let port: UInt16
        let apiPort: UInt16
        let databasePort: UInt16
        let credentials: LocalAuthoringSession
        let session: AuthoringSession
        let api: AuthoringAPI
        func matches(context: Context?, status: NativeHostStatus, requireReady: Bool = true, now: Date = Date()) -> Bool {
            guard let context, let config = status.configuration, let runtime = status.runtime,
                  !status.busy, status.selectedOex == selectedOex, config.kind == "personal",
                  (runtime.state == "ready" || (!requireReady && runtime.state == "unavailable")),
                  (!requireReady || runtime.readiness.ready), runtime.errorCode == nil, runtime.failureCode == nil,
                  runtime.nodePid == nodePid, runtime.postgresPid == postgresPid, runtime.auxiliaryPid == auxiliaryPid, nodePid > 0, postgresPid > 0,
                  config.ports.api == apiPort, config.ports.database == databasePort,
                  runtime.ports.web == config.ports.web, runtime.ports.api == config.ports.api, runtime.ports.database == config.ports.database,
                  context.selectionToken == selectionToken, context.activeId == installationId,
                  runtime.jobId == runtimeJobId, config.manifestSha256 == manifest, config.ports.web == port,
                  config.tenantId?.lowercased() == credentials.tenantId.lowercased(),
                  credentials.origin == "http://127.0.0.1:\(port)",
                  session.tenantId.lowercased() == credentials.tenantId.lowercased(),
                  session.userId.lowercased() == credentials.principalId.lowercased() else { return false }
            let formatter = ISO8601DateFormatter(); formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            guard let expiry = formatter.date(from: session.expiresAt) ?? ISO8601DateFormatter().date(from: session.expiresAt), expiry > now else { return false }
            return true
        }
        @MainActor
        func revalidate(context: () -> Context?, status: () async throws -> NativeHostStatus,
                        requireOrdinaryBake: Bool = false, current: () -> Bool) async throws {
            let before = try await status()
            guard current(), matches(context: context(), status: before),
                  !requireOrdinaryBake || before.supportsOrdinaryBake else { throw BridgeFailure("NATIVE_OEX_SESSION_BOUND") }
            let verified = try await api.verifyRetainedSession(session)
            let after = try await status()
            guard current(), verified == session, matches(context: context(), status: after),
                  !requireOrdinaryBake || after.supportsOrdinaryBake else { throw BridgeFailure("NATIVE_OEX_SESSION_BOUND") }
        }
    }
    @Published private(set) var authoringHealthPending = false
    var authoringReady: Bool { ready && !authoringHealthPending }
    var retainsAuthoringViewport: Bool {
        guard let binding = retainedAuthoring, !binding.selectedOex, let native else { return false }
        return binding.matches(context: context, status: native, requireReady: false)
    }
    private var retainedAuthoring: RetainedAuthoring?
    private var retainedAuthoringGeneration = UUID()
    private var connectedAuthoringListener: LocalAuthoringListener?
    private var connectedAuthoringListenerRetiring = false
    private(set) var connectedAuthoringRequestInFlight = false

    private func startConnectedAuthoringListener() {
        guard connectedAuthoringListener == nil, !connectedAuthoringListenerRetiring,
              !quitting, !pendingRestoration, authoringReady,
              let binding = retainedAuthoring, !binding.selectedOex, let native,
              binding.matches(context: context, status: native),
              authoring.exhibitionAPI === binding.api, authoring.session == binding.session,
              exhibitions.retainsAuthoring(api: binding.api, session: binding.session, credentials: binding.credentials)
        else { return }
        let generation = retainedAuthoringGeneration
        do {
            connectedAuthoringListener = try LocalAuthoringListener.start { [weak self] request in
                guard let self else {
                    return .failure(requestId: request.requestId, code: "AUTOMATION_SCOPE_CHANGED")
                }
                return await self.runConnectedAuthoring(request, generation: generation)
            }
        } catch {
            Logger(subsystem: "org.exhibitos.manager", category: "connected-authoring")
                .error("Could not start the connected authoring listener.")
        }
    }

    private func runConnectedAuthoring(_ request: LocalAuthoringRequest, generation: UUID) async -> LocalAuthoringReply {
        guard !connectedAuthoringRequestInFlight, !staticExport.retainsOrdinaryBake, !staticExport.retainsOrdinaryBakeViewer,
              !busy, !quitting, !pendingRestoration,
              generation == retainedAuthoringGeneration, authoringReady,
              let originalBridge = bridge, let originalContext = context, let binding = retainedAuthoring,
              !binding.selectedOex, let native, binding.matches(context: originalContext, status: native)
        else { return .failure(requestId: request.requestId, code: "AUTOMATION_EDITOR_UNAVAILABLE") }

        let editor = exhibitions
        func current() -> Bool {
            generation == retainedAuthoringGeneration && bridge === originalBridge
                && context?.selectionToken == originalContext.selectionToken && context?.activeId == originalContext.activeId
                && !busy && !quitting && !pendingRestoration && authoringReady
                && exhibitions === editor && authoring.exhibitionAPI === binding.api && authoring.session == binding.session
                && editor.retainsAuthoring(api: binding.api, session: binding.session, credentials: binding.credentials)
                && self.native.map { binding.matches(context: context, status: $0) } == true
        }

        connectedAuthoringRequestInFlight = true
        defer { connectedAuthoringRequestInFlight = false }
        do {
            guard current() else { throw AuthoringFailure("AUTOMATION_SCOPE_CHANGED") }
            let result = try await editor.runConnectedAuthoring(request.operation, api: binding.api, verifyOwner: {
                try await binding.revalidate(context: { self.context },
                                             status: { try await originalBridge.nativeStatus(originalContext) },
                                             current: current)
            }, currentOwner: current)
            guard current() else { throw AuthoringFailure("AUTOMATION_SCOPE_CHANGED") }
            return .success(requestId: request.requestId, result: result)
        } catch {
            let code = (error as? AuthoringFailure)?.code ?? (error as? BridgeFailure)?.code ?? "AUTOMATION_FAILED"
            return .failure(requestId: request.requestId, code: code)
        }
    }

    private func invalidateRetainedAuthoring() {
        staticExport.invalidateOrdinaryBake()
        if let binding = retainedAuthoring {
            if !binding.selectedOex { automaticAuthoringRecoveryBlocked = true }
            authoringHealthPending = true; exhibitions.viewportController.runtimeAvailable = false
        }
        retainedAuthoring = nil; retainedAuthoringGeneration = UUID()
        exhibitions.invalidateCatalogThumbnailAuthority()
        guard let listener = connectedAuthoringListener else { return }
        connectedAuthoringListener = nil
        connectedAuthoringListenerRetiring = true
        listener.stop(onRetired: { [weak self] returned in
            Task { @MainActor [weak self] in
                guard let self, returned else { return }
                self.connectedAuthoringListenerRetiring = false
                self.startConnectedAuthoringListener()
            }
        })
    }
    private var startAfterPrepare = false
    private var serviceRequested = false
    var mayHaveServices: Bool { serviceRequested || native?.needsShutdown == true || staticExport.hasUnsettledExport || hosting.running || hosting.busy }
    var runtimeBusy: Bool { native?.busy == true }
    var finalizingRestoration: Bool { runtimeBusy && native?.operation == "activating_restore" }
    var ready: Bool { native?.runtime?.readiness.ready == true }
    var canStart: Bool { !busy && !runtimeBusy && !quitting && !pendingRestoration && !ready && native?.runtime?.hasOwnedProcesses != true && native != nil && (native?.accountRequired != true || native?.configuration != nil || validInitialAccount) }
    var validInitialAccount: Bool {
        accountSubject.range(of: "^[A-Za-z0-9][A-Za-z0-9_.@-]{2,127}$", options: .regularExpression) != nil
            && accountPassword.count >= 12 && accountPassword.utf8.count <= 1024
            && accountPassword.unicodeScalars.allSatisfy { !CharacterSet.controlCharacters.contains($0) }
    }
    var canStop: Bool { !connectedAuthoringRequestInFlight && !staticExport.retainsOrdinaryBakeViewer && !busy && !quitting && !finalizingRestoration && !exhibitions.oexImport.busy && (runtimeBusy || native?.runtime?.hasOwnedProcesses == true) }

    init(preview: Presentation? = nil) { if let preview { selection.refresh(preview) } }

    func refresh() async {
        guard !busy else { return }
        busy = true; failure = nil
        defer { busy = false }
        do {
            if bridge == nil {
                let helper = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/exhibitos-native")
                let profile: URL
                #if DEBUG
                let validationProfile = Bundle.main.object(forInfoDictionaryKey: "ExhibitOSValidationProfile") as? String
                #else
                let validationProfile: String? = nil
                #endif
                if let path = validationProfile ?? ProcessInfo.processInfo.environment["EXHIBITOS_MANAGER_PROFILE"] {
                    guard path.hasPrefix("/") else { throw BridgeFailure("NATIVE_PROFILE_REQUIRED") }
                    profile = URL(fileURLWithPath: path, isDirectory: true)
                } else {
                    profile = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: false)
                        .appendingPathComponent("org.exhibitos.manager", isDirectory: true)
                }
                bridge = try NativeBridge(helper: helper, profile: profile)
            }
            guard let bridge else { throw BridgeFailure("NATIVE_HELPER_MISSING") }
            selection.refresh(try await bridge.presentation())
            exhibitions.viewportController.editingContextActive = presentation?.step == .select
            savePresentation()
            let selected = try await bridge.context()
            context = selected
            // Load durable jobs before runtime probe: stopped/unavailable legacy
            // engines must not hide the existing operation history.
            jobs = try await bridge.jobs(selected)
            native = try await bridge.nativeStatus(selected)
            await bindStaticExport()
            schedulePoll()
        } catch { failure = error as? BridgeFailure ?? BridgeFailure("NATIVE_CONNECTION_FAILED") }
    }

    private(set) var automaticAuthoringRecoveryBlocked = false
    func requireExplicitAuthoringReconnect() {
        automaticAuthoringRecoveryBlocked = true
        invalidateRetainedAuthoring()
    }
    func performPermittedAuthoringConnection(automatic: Bool, operation: () async -> Void) async {
        guard !automatic || !automaticAuthoringRecoveryBlocked else { return }
        await operation()
    }
    func connectPersonalAuthoring(revalidateExisting: Bool = false) async {
        await performPermittedAuthoringConnection(automatic: revalidateExisting) {
            await connectPersonalAuthoringAllowed(revalidateExisting: revalidateExisting)
        }
    }
    private func connectPersonalAuthoringAllowed(revalidateExisting: Bool) async {
        guard !staticExport.retainsOrdinaryBakeViewer, !exhibitions.oexImport.busy, !exhibitions.catalogThumbnailSaving else { return }
        let jobID = native?.runtime?.jobId
        while let connection = authoringConnection {
            await connection.task.value
            if connection.jobID == jobID { return }
        }
        guard !Task.isCancelled, native?.runtime?.jobId == jobID, !staticExport.retainsOrdinaryBakeViewer,
              !busy, !quitting, ready, !exhibitions.oexImport.busy else { return }
        // This shared workspace connection belongs to the model, not whichever
        // screen's .task first asked for it. New screens join the same operation.
        let connection = Task<Void, Never> { [weak self] in
            guard let self else { return }
            defer {
                self.authoringConnection = nil
                // The OEX picker also gates on this task, independently of published readiness.
                self.exhibitions.oexImport.objectWillChange.send()
            }
            await self.connectPersonalAuthoringOwned(runtimeJobID: jobID, revalidateExisting: revalidateExisting)
        }
        authoringConnection = (jobID, connection)
        await connection.value
    }
    private func connectPersonalAuthoringOwned(runtimeJobID: String?, revalidateExisting: Bool) async {
        guard !busy, !quitting, ready, native?.runtime?.jobId == runtimeJobID,
              !exhibitions.oexImport.busy, !exhibitions.catalogThumbnailSaving, let bridge, let context else { return }
        // A recovered health sample is not a new editor identity. Revalidate
        // the existing server session and both process/owner snapshots without
        // minting credentials or rebinding the document/renderer/Preview.
        if revalidateExisting, let binding = retainedAuthoring, !binding.selectedOex {
            let generation = retainedAuthoringGeneration
            busy = true
            defer { busy = false }
            do {
                try await binding.revalidate(context: { self.context }, status: { try await bridge.nativeStatus(context) }, current: {
                    !self.quitting && self.ready && generation == self.retainedAuthoringGeneration
                        && self.native.map { binding.matches(context: self.context, status: $0) } == true
                        && self.authoring.exhibitionAPI === binding.api && self.authoring.session == binding.session
                        && self.exhibitions.retainsAuthoring(api: binding.api, session: binding.session, credentials: binding.credentials)
                })
                authoringHealthPending = false
                exhibitions.viewportController.runtimeAvailable = authoringReady
                return
            } catch {
                requireExplicitAuthoringReconnect()
                failure = error as? BridgeFailure ?? BridgeFailure("NATIVE_CONNECTION_FAILED")
                return
            }
        }
        if native?.selectedOex == true, retainedAuthoring != nil, exhibitions.entrancePreviewActive {
            failure = BridgeFailure("NATIVE_OEX_SESSION_BOUND"); return
        }
        guard exhibitions.beginEntranceCredentialRenewal() else { return }
        exhibitions.invalidateCatalogThumbnailAuthority()
        busy = true
        authoringConnectionStatus = "로컬 제작 상태를 확인하고 있습니다…"
        defer { authoringConnectionStatus = nil; busy = false }
        do {
            await bindStaticExport()
            guard authoring.configure(native?.configuration, ready: ready, runtimeJobID: runtimeJobID),
                  await authoring.waitForConnectionTurn(runtimeJobID: runtimeJobID),
                  !quitting, native?.runtime?.jobId == runtimeJobID,
                  self.context?.selectionToken == context.selectionToken else {
                exhibitions.entranceCredentialRenewalFailed()
                return
            }
            authoring.bindImportStore(read: { try await bridge.uploadState(context) }, save: { state in try await bridge.saveUploadState(context, state: state) })
            authoring.bindGPUPreviewResources(read: { manifest in try await bridge.gpuPreviewResources(context, expectedManifestSHA256: manifest) })
            let status = try await bridge.nativeStatus(context)
            guard status.runtime?.jobId == runtimeJobID else { throw BridgeFailure("NATIVE_OEX_SESSION_BOUND") }
            authoring.bindHayesOriginal(ready: status.hayesOriginalReady == true, execute: { job, artwork, revision in
                try await bridge.executeHayesAndWait(context, jobId: job, artworkId: artwork, artworkRevision: revision)
            }, recover: { job, revision in
                try await bridge.hayesRelease(context, jobId: job, currentArtworkRevision: revision)
            })
            authoring.bindIntakeWorkspace(available: status.selectedOex == false,
                readDocument: {
                    let current = try await bridge.nativeStatus(context)
                    guard !current.busy, current.selectedOex == false, current.runtime?.jobId == runtimeJobID,
                          current.runtime?.readiness.ready == true else {
                        throw BridgeFailure("INTAKE_WORKSPACE_UNAVAILABLE")
                    }
                    return try await bridge.documentState(context)
                }) { [weak self] in
                guard let self, self.context?.selectionToken == context.selectionToken else { return false }
                let observed = try await bridge.nativeStatus(context)
                return self.context?.selectionToken == context.selectionToken && observed.selectedOex == false
                    && observed.runtime?.readiness.ready == true
            }
            authoringConnectionStatus = "작업 공간의 편집 권한을 확인하고 있습니다…"
            let credentials: LocalAuthoringSession
            if status.selectedOex == true, let binding = retainedAuthoring {
                guard binding.matches(context: self.context, status: status),
                      authoring.exhibitionAPI === binding.api, let held = authoring.session,
                      Self.sameSession(held, binding.session) else { throw BridgeFailure("NATIVE_OEX_SESSION_BOUND") }
                let generation = retainedAuthoringGeneration
                _ = try await binding.api.verifyRetainedSession(binding.session)
                let checked = try await bridge.nativeStatus(context)
                guard !quitting, generation == retainedAuthoringGeneration,
                      checked.selectedOex == true, binding.matches(context: self.context, status: checked),
                      authoring.exhibitionAPI === binding.api, let current = authoring.session,
                      Self.sameSession(current, binding.session) else { throw BridgeFailure("NATIVE_OEX_SESSION_BOUND") }
                credentials = binding.credentials
            } else {
                invalidateRetainedAuthoring()
                let generation = retainedAuthoringGeneration
                authoringConnectionStatus = "작업 공간 연결을 준비하고 있습니다…"
                let sessionStarted = ContinuousClock.now
                var sessionOutcome = "failed"
                do {
                    defer {
                        let elapsed = sessionStarted.duration(to: .now).components
                        let milliseconds = Double(elapsed.seconds) * 1_000 + Double(elapsed.attoseconds) / 1e15
                        Logger(subsystem: "org.exhibitos.manager.validation", category: "native-startup")
                            .notice("Authoring session outcome=\(sessionOutcome, privacy: .public) duration_ms=\(milliseconds, privacy: .public)")
                    }
                    do {
                        credentials = try await bridge.authoringSession(context)
                        sessionOutcome = Task.isCancelled ? "cancelled" : "succeeded"
                    } catch {
                        sessionOutcome = error is CancellationError || Task.isCancelled ? "cancelled" : "failed"
                        throw error
                    }
                }
                guard !quitting, generation == retainedAuthoringGeneration,
                      self.context?.selectionToken == context.selectionToken, self.context?.activeId == context.activeId else { throw BridgeFailure("NATIVE_OEX_SESSION_BOUND") }
                await authoring.connect(credentials) { [weak self] stage in
                    guard let self, !self.quitting, generation == self.retainedAuthoringGeneration,
                          self.context?.selectionToken == context.selectionToken,
                          self.context?.activeId == context.activeId,
                          self.native?.runtime?.jobId == runtimeJobID else { return }
                    self.authoringConnectionStatus = stage.message
                }
                let checked = try await bridge.nativeStatus(context)
                guard !quitting, generation == retainedAuthoringGeneration,
                      self.context?.selectionToken == context.selectionToken, self.context?.activeId == context.activeId else { throw BridgeFailure("NATIVE_OEX_SESSION_BOUND") }
                if checked.selectedOex == true {
                    guard let api = authoring.exhibitionAPI, let session = authoring.session,
                          let config = checked.configuration, let jobId = checked.runtime?.jobId,
                          let nodePid = checked.runtime?.nodePid, let postgresPid = checked.runtime?.postgresPid else { throw BridgeFailure("NATIVE_OEX_SESSION_BOUND") }
                    _ = try await api.verifyRetainedSession(session)
                    let verifiedStatus = try await bridge.nativeStatus(context)
                    guard !quitting, generation == retainedAuthoringGeneration,
                          self.context?.selectionToken == context.selectionToken, self.context?.activeId == context.activeId,
                          authoring.exhibitionAPI === api, let current = authoring.session,
                          Self.sameSession(current, session) else { throw BridgeFailure("NATIVE_OEX_SESSION_BOUND") }
                    let candidate = RetainedAuthoring(selectedOex: true, selectionToken: context.selectionToken, installationId: context.activeId,
                        runtimeJobId: jobId, nodePid: nodePid, postgresPid: postgresPid, auxiliaryPid: checked.runtime?.auxiliaryPid, manifest: config.manifestSha256, port: config.ports.web, apiPort: config.ports.api, databasePort: config.ports.database,
                        credentials: credentials, session: session, api: api)
                    guard verifiedStatus.selectedOex == true, candidate.matches(context: self.context, status: verifiedStatus) else { throw BridgeFailure("NATIVE_OEX_SESSION_BOUND") }
                    retainedAuthoring = candidate
                }
            }
            guard !exhibitions.oexImport.busy else { exhibitions.entranceCredentialRenewalFailed(); return }
            if let api = authoring.exhibitionAPI, let session = authoring.session {
                let connectionGeneration = retainedAuthoringGeneration
                let gate = try await bridge.nativeStatus(context)
                guard !quitting, self.context?.selectionToken == context.selectionToken, self.context?.activeId == context.activeId,
                      authoring.exhibitionAPI === api, let live = authoring.session,
                      live.tenantId == session.tenantId, live.userId == session.userId, live.role == session.role,
                      live.csrfToken == session.csrfToken, live.expiresAt == session.expiresAt,
                      gate.runtime?.readiness.ready == true, gate.runtime?.jobId == runtimeJobID, runtimeJobID != nil,
                      gate.runtime?.nodePid != nil, gate.runtime?.postgresPid != nil,
                      gate.configuration?.manifestSha256 == native?.configuration?.manifestSha256 else { throw BridgeFailure("NATIVE_OEX_SESSION_BOUND") }
                let selected = gate.selectedOex == true
                if selected {
                    guard connectionGeneration == retainedAuthoringGeneration, let binding = retainedAuthoring,
                          binding.matches(context: self.context, status: gate), binding.api === api,
                          Self.sameSession(binding.session, session) else { throw BridgeFailure("NATIVE_OEX_SESSION_BOUND") }
                }
                let boundedWorkspace = context.installations.first(where: { $0.id == context.activeId })?.kind == "oex-import"
                authoringConnectionStatus = "이 Mac에 보관한 전시 입력을 읽고 있습니다…"
                await exhibitions.connect(api: api, session: session, credentials: credentials,
                    selectedBoundedPolicy: selected, ordinaryBoundedRuntime: boundedWorkspace && !selected,
                    boundedRuntimeQualified: gate.oex027Qualified == true,
                    read: { try await bridge.documentState(context) }, write: { state in try await bridge.saveDocumentState(context, state: state) },
                    readThumbnailCheckpoint: { try await bridge.furnishingThumbnailState(context) },
                    writeThumbnailCheckpoint: { state in try await bridge.saveFurnishingThumbnailState(context, state: state) })
                guard !quitting, connectionGeneration == retainedAuthoringGeneration,
                      self.context?.selectionToken == context.selectionToken, self.context?.activeId == context.activeId,
                      authoring.exhibitionAPI === api, let current = authoring.session, Self.sameSession(current, session) else { throw BridgeFailure("NATIVE_OEX_SESSION_BOUND") }
                guard !exhibitions.oexImport.busy else { exhibitions.entranceCredentialRenewalFailed(); return }
                authoringConnectionStatus = "가져오기와 공개 작업의 이전 상태를 확인하고 있습니다…"
                await exhibitions.oexImport.connect(api: api, session: session, read: { try await bridge.oexImportState(context) }, save: { state in try await bridge.saveOEXImportState(context, state: state) },
                    freshBounded: native?.selectedOex == true && ready, bridge: bridge, context: context,
                    mayBeginBounded: { [weak self] in guard let self, let document = self.exhibitions.state else { return false }; return !self.busy && self.authoringConnection == nil && !self.authoring.busy && !self.exhibitions.dirty && !self.exhibitions.busy && document.draft == nil && document.pending == nil },
                    acceptBoundedPending: { [weak self] document in self?.exhibitions.acceptBoundedPending(document) == true },
                    acceptBoundedSaved: { [weak self] document, requestId in self?.exhibitions.acceptBoundedSaved(document, requestId: requestId) == true })
                guard !quitting, connectionGeneration == retainedAuthoringGeneration,
                      self.context?.selectionToken == context.selectionToken, self.context?.activeId == context.activeId,
                      authoring.exhibitionAPI === api, let refreshed = authoring.session,
                      refreshed.tenantId == session.tenantId, refreshed.userId == session.userId, refreshed.role == session.role,
                      refreshed.csrfToken == session.csrfToken, refreshed.expiresAt == session.expiresAt else { throw BridgeFailure("NATIVE_OEX_SESSION_BOUND") }
                if boundedWorkspace && !selected { await exhibitions.prepareOrdinaryBoundedPlacement() }
                guard !quitting, connectionGeneration == retainedAuthoringGeneration,
                      self.context?.selectionToken == context.selectionToken, self.context?.activeId == context.activeId,
                      authoring.exhibitionAPI === api, let finalSession = authoring.session,
                      Self.sameSession(finalSession, session) else { throw BridgeFailure("NATIVE_OEX_SESSION_BOUND") }
                await publication.connect(api: api, session: session, read: { try await bridge.publicationState(context) }, write: { state in try await bridge.savePublicationState(context, state: state) })
                if await api.hasCatalogThumbnailAuthority(session),
                   !quitting, ready, native?.runtime?.jobId == runtimeJobID,
                   connectionGeneration == retainedAuthoringGeneration, authoring.exhibitionAPI === api,
                   let current = authoring.session, Self.sameSession(current, session) {
                    exhibitions.confirmCatalogThumbnailAuthority(api: api, session: session, credentials: credentials,
                                                                  manifestSHA256: native?.configuration?.manifestSha256)
                }
                if !selected {
                    let verified = try await api.verifyRetainedSession(session)
                    let checked = try await bridge.nativeStatus(context)
                    guard let config = checked.configuration, let jobId = checked.runtime?.jobId,
                          let nodePid = checked.runtime?.nodePid, let postgresPid = checked.runtime?.postgresPid,
                          !quitting, connectionGeneration == retainedAuthoringGeneration, verified == session,
                          authoring.exhibitionAPI === api, authoring.session == session,
                          exhibitions.retainsAuthoring(api: api, session: session, credentials: credentials) else { throw BridgeFailure("NATIVE_OEX_SESSION_BOUND") }
                    let candidate = RetainedAuthoring(selectedOex: false, selectionToken: context.selectionToken, installationId: context.activeId,
                        runtimeJobId: jobId, nodePid: nodePid, postgresPid: postgresPid, auxiliaryPid: checked.runtime?.auxiliaryPid, manifest: config.manifestSha256, port: config.ports.web, apiPort: config.ports.api, databasePort: config.ports.database,
                        credentials: credentials, session: session, api: api)
                    guard candidate.matches(context: self.context, status: checked) else { throw BridgeFailure("NATIVE_OEX_SESSION_BOUND") }
                    retainedAuthoring = candidate
                }
                automaticAuthoringRecoveryBlocked = false
                authoringHealthPending = false
                exhibitions.viewportController.runtimeAvailable = authoringReady
                if !selected { startConnectedAuthoringListener() }
            } else { exhibitions.entranceCredentialRenewalFailed() }
        } catch {
            invalidateRetainedAuthoring()
            exhibitions.entranceCredentialRenewalFailed()
            failure = error as? BridgeFailure ?? BridgeFailure("NATIVE_CONNECTION_FAILED")
        }
    }
    private static func sameSession(_ a: AuthoringSession, _ b: AuthoringSession) -> Bool {
        a.userId == b.userId && a.tenantId == b.tenantId && a.role == b.role && a.csrfToken == b.csrfToken && a.expiresAt == b.expiresAt
    }
    private func bindStaticExport() async {
        guard !staticExport.retainsOrdinaryBake, !staticExport.retainsOrdinaryBakeViewer,
              native?.configuration?.kind == "personal", let bridge, let context else { return }
        await staticExport.connect(connectionIsCurrent: { [weak self] in
            guard let self else { return false }
            return self.bridge === bridge && self.context?.selectionToken == context.selectionToken
                && self.context?.activeId == context.activeId
        }, runtimeGeneration: { [weak self] in
            self?.native?.runtime?.jobId
        }, mayStart: { [weak self] in
            guard let self else { return false }
            return self.ready && !self.busy && !self.quitting && !self.pendingRestoration
        }, read: { try await bridge.staticExportStatus(context) },
            start: { id, output, privateEditor in try await bridge.startStaticExport(context, publicationId: id, output: output, privateEditor: privateEditor) },
            cancel: { try await bridge.cancelStaticExport(context) },
            openPreview: { try await bridge.openStaticViewer(context, jobId: $0) },
            closePreview: { try await bridge.closeStaticViewer(context, viewerId: $0) })
        await hosting.connect(read: { try await bridge.hostingStatus(context) }, inspect: { try await bridge.hostingReview(context) }, accounts: { token in try await bridge.hostingAccounts(context, token: token) }, deploy: { token, account, review, rights, cost in try await bridge.deployStatic(context, token: token, accountId: account, review: review, rightsConfirmed: rights, costConfirmed: cost) }, reconcile: { token in try await bridge.reconcileHosting(context, token: token) }, cancel: { try await bridge.cancelHosting(context) })
    }
    var offersOrdinaryBake: Bool {
        guard let native, native.supportsOrdinaryBake, let authoring = retainedAuthoring, !authoring.selectedOex else { return false }
        return authoring.matches(context: context, status: native)
    }

    func bakeCurrentStaticPublication(_ expected: NativePublicationCompleted, owner expectedOwner: StaticExportOwner,
                                      to output: URL, cutoff: ContinuousClock.Instant) async {
        guard let bridge, let context, let native, native.supportsOrdinaryBake,
              let authoring = retainedAuthoring, !authoring.selectedOex,
              authoring.matches(context: context, status: native), let document = exhibitions.state,
              let completed = publication.state?.completed, completed == expected,
              publication.completedMatches(completed, source: exhibitions),
              let owner = publication.staticExportOwner(source: exhibitions), owner == expectedOwner, staticExport.canChooseExport,
              !publication.busy, !busy, !quitting, !pollingStatus, !connectedAuthoringRequestInFlight,
              !presentationPending, !hosting.busy, !hosting.running else { return }
        let retainedGeneration = retainedAuthoringGeneration
        let model = staticExport
        let isCurrent: @MainActor () -> Bool = { [weak self, weak model] in
            guard let self, let model, let currentNative = self.native, let saved = self.exhibitions.state else { return false }
            return self.staticExport === model && self.bridge === bridge
                && self.retainedAuthoringGeneration == retainedGeneration
                && authoring.matches(context: self.context, status: currentNative)
                && self.publication.staticExportOwner(source: self.exhibitions) == owner
                && saved.revision == document.revision && saved.savedEditVersion == document.savedEditVersion
                && saved.etag == document.etag && saved.draft?.document == document.draft?.document
                && self.publication.completedMatches(completed, source: self.exhibitions)
                && !self.publication.busy && !self.busy && !self.quitting
                && !self.hosting.busy && !self.hosting.running
        }
        do {
            try await authoring.revalidate(context: { self.context }, status: { try await bridge.nativeStatus(context) },
                                           requireOrdinaryBake: true, current: isCurrent)
            guard isCurrent(), !pollingStatus, !connectedAuthoringRequestInFlight,
                  !presentationPending, model.canChooseExport else { return }
            let viewerSessionIsCurrent: @MainActor () -> Bool = { [weak self, weak model] in
                guard let self, let model, let currentNative = self.native else { return false }
                return self.staticExport === model && self.bridge === bridge
                    && self.retainedAuthoringGeneration == retainedGeneration
                    && authoring.matches(context: self.context, status: currentNative)
            }
            let run = try NativeOrdinaryBakeRun(bridge: bridge, context: context, runtime: native, document: document,
                                                completed: completed, output: output, cutoff: cutoff,
                                                viewerSessionIsCurrent: viewerSessionIsCurrent, current: isCurrent)
            await model.performOrdinaryBake(run)
        } catch { failure = error as? BridgeFailure ?? BridgeFailure("NATIVE_STATIC_EXPORT_FAILED") }
    }

    func openOrdinaryBakeViewer() async {
        guard offersOrdinaryBake, staticExport.canOpenOrdinaryBakeViewer, !authoringHealthPending,
              authoringConnection == nil, !pollingStatus, !connectedAuthoringRequestInFlight,
              !presentationPending, !pendingRestoration, !busy, !quitting, !publication.busy, !hosting.busy, !hosting.running else { return }
        // The helper may wait 30 seconds for its original listener's Ready,
        // after verifying the output. Local and Helper retirement are independent.
        await staticExport.showOrdinaryBakeViewer(cutoff: ContinuousClock.now.advanced(by: .seconds(45)),
                                                  localRetirementBudget: .seconds(10), helperCloseBudget: .seconds(10))
    }

    func prepareAndStart() async {
        guard canStart, let bridge, let context else { return }
        busy = true; failure = nil
        defer { busy = false }
        do {
            if native?.configuration == nil {
                let needsAccount = native?.accountRequired == true
                native = try await bridge.prepare(context, subject: needsAccount ? accountSubject : nil, password: needsAccount ? accountPassword : nil)
                accountPassword = ""
                startAfterPrepare = true
            } else {
                serviceRequested = true
                native = try await bridge.start(context)
            }
            schedulePoll()
        } catch { failure = error as? BridgeFailure ?? BridgeFailure("NATIVE_CONNECTION_FAILED") }
    }

    func stop() async {
        guard !connectedAuthoringRequestInFlight, !staticExport.retainsOrdinaryBakeViewer,
              !busy, !exhibitions.oexImport.busy, let bridge, let context else { return }
        invalidateRetainedAuthoring()
        busy = true; failure = nil; startAfterPrepare = false
        defer { busy = false }
        guard await authoring.closeGPUPreviewAndWait() else { failure = BridgeFailure("GPU_PREVIEW_DRAIN_PENDING"); return }
        await authoring.cancelImportAndWait()
        guard await staticExport.cancelAndWait() else { failure = BridgeFailure("NATIVE_STATIC_STOP_PENDING"); return }
        do { native = try await bridge.stop(context); schedulePoll() }
        catch { failure = error as? BridgeFailure ?? BridgeFailure("NATIVE_CONNECTION_FAILED") }
    }

    private func waitForMaintenanceIdle(_ bridge: NativeBridge, _ context: Context) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(120))
        while ContinuousClock.now < deadline {
            native = try await bridge.nativeStatus(context)
            if native?.busy == false {
                if let code = native?.errorCode { throw BridgeFailure(code) }
                return
            }
            try await Task.sleep(for: .milliseconds(200))
        }
        throw BridgeFailure("NATIVE_TIMEOUT")
    }
    private func stopForMaintenance(_ bridge: NativeBridge, _ context: Context) async throws {
        invalidateRetainedAuthoring()
        startAfterPrepare = false
        guard await authoring.closeGPUPreviewAndWait() else { throw BridgeFailure("GPU_PREVIEW_DRAIN_PENDING") }
        guard await staticExport.cancelAndWait() else { throw BridgeFailure("NATIVE_STATIC_STOP_PENDING") }
        native = try await bridge.stop(context)
        try await waitForMaintenanceIdle(bridge, context)
        guard native?.runtime?.hasOwnedProcesses != true else { throw BridgeFailure("NATIVE_STOP_PENDING") }
        serviceRequested = false
    }
    private func replaceWorkspaceModels() {
        invalidateRetainedAuthoring()
        // Explicit workspace replacement creates new models, not a recovery of
        // the old editor authority. Its first connection retains bootstrap.
        automaticAuthoringRecoveryBlocked = false; authoringHealthPending = false
        authoring = AuthoringModel(); exhibitions = ExhibitionModel()
        exhibitions.viewportController.editingContextActive = presentation?.step == .select
        publication = PublicationModel(); staticExport = StaticExportModel()
        hosting = HostingModel()
    }
    func createOEXWorkspace() async {
        guard canMaintain, !pendingRestoration, let bridge, let previous = context else { return }
        busy = true; failure = nil; maintenanceNotice = ""
        defer { busy = false }
        do {
            guard try await bridge.canCreateOEXWorkspace(previous) else { throw BridgeFailure("NATIVE_OEX_RELEASE_UNAVAILABLE") }
            try await stopForMaintenance(bridge, previous)
            let selected = try await bridge.createOEXWorkspace(previous)
            context = selected; replaceWorkspaceModels()
            serviceRequested = true
            native = try await bridge.start(selected)
            maintenanceNotice = "새 작업 공간을 준비하고 있습니다. 준비가 끝나면 OEX 파일을 선택하세요."
            schedulePoll()
        } catch {
            // A registry publication may have succeeded before an error. Read
            // the actual selection; never guess or delete the candidate.
            if let actual = try? await bridge.context(), actual.activeId != previous.activeId {
                context = actual; replaceWorkspaceModels(); native = try? await bridge.nativeStatus(actual)
            }
            failure = error as? BridgeFailure ?? BridgeFailure("NATIVE_OEX_CREATION_PENDING")
        }
    }
    func makeBackup(key: URL, destination: URL) async {
        guard canMaintain, !pendingRestoration, let bridge, let context else { return }
        busy = true; failure = nil; maintenanceNotice = ""; backupLocation = nil
        defer { maintenanceProgress = nil; busy = false }
        do {
            maintenanceProgress = "백업을 위해 로컬 제작을 정지하고 있습니다…"
            try await stopForMaintenance(bridge, context)
            maintenanceProgress = "백업 키 파일을 준비하고 있습니다…"
            try await bridge.createBackupKey(context, at: key)
            maintenanceProgress = "백업을 저장하고 무결성을 확인하고 있습니다…"
            native = try await bridge.backup(context, key: key, destination: destination)
            backupLocation = destination
            maintenanceNotice = "백업과 키 파일을 서로 다른 장소에 보관하세요. 완료 후 로컬 제작을 다시 시작할 수 있습니다."
            schedulePoll()
        } catch { failure = error as? BridgeFailure ?? BridgeFailure("NATIVE_BACKUP_FAILED") }
    }
    func restoreBackup(source: URL, key: URL, createWorkspace: Bool) async {
        guard canMaintain, let bridge, var selected = context else { return }
        busy = true; failure = nil; maintenanceNotice = ""
        defer { maintenanceProgress = nil; busy = false }
        do {
            maintenanceProgress = "복원을 위해 로컬 제작을 정지하고 있습니다…"
            try await stopForMaintenance(bridge, selected)
            if createWorkspace {
                maintenanceProgress = "복원할 새 작업 공간을 만들고 있습니다…"
                selected = try await bridge.createRecoveryWorkspace(selected)
                context = selected
                replaceWorkspaceModels()
                native = try await bridge.nativeStatus(selected)
            }
            if native?.configuration == nil && !pendingRestoration {
                maintenanceProgress = "복원 환경을 준비하고 있습니다…"
                native = try await bridge.prepare(selected)
                try await waitForMaintenanceIdle(bridge, selected)
            }
            maintenanceProgress = "백업을 확인하고 새 작업 공간에 복원하고 있습니다…"
            native = try await bridge.restore(selected, key: key, source: source)
            maintenanceNotice = "백업을 새 작업 공간에서 확인하고 있습니다. 원래 작업 공간은 보관됩니다."
            schedulePoll()
        } catch { failure = error as? BridgeFailure ?? BridgeFailure("NATIVE_RESTORE_INVALID") }
    }
    func activateRestoration() async {
        guard canMaintain, let bridge, let context, let restoration = native?.restoration, restoration.state == "staged" else { return }
        busy = true; failure = nil; maintenanceNotice = ""
        defer { maintenanceProgress = nil; busy = false }
        do {
            maintenanceProgress = "복원한 파일과 작업 공간을 다시 확인하고 있습니다…"
            native = try await bridge.activateRestoration(context, id: restoration.id)
            replaceWorkspaceModels()
            maintenanceNotice = "복원한 파일과 작업 공간을 다시 확인하고 있습니다."
            schedulePoll()
        } catch { failure = error as? BridgeFailure ?? BridgeFailure("NATIVE_RESTORE_INVALID") }
    }
    func selectWorkspace(_ id: String) async {
        guard canMaintain, let bridge, let context, id != context.activeId else { return }
        busy = true; failure = nil; maintenanceNotice = ""
        defer { busy = false }
        do {
            try await stopForMaintenance(bridge, context)
            let selected = try await bridge.selectWorkspace(context, id: id)
            self.context = selected
            replaceWorkspaceModels()
            jobs = try await bridge.jobs(selected)
            native = try await bridge.nativeStatus(selected)
            maintenanceNotice = "선택한 작업 공간을 열었습니다. 로컬 제작을 시작할 수 있습니다."
        } catch { failure = error as? BridgeFailure ?? BridgeFailure("NATIVE_CONNECTION_FAILED") }
    }

    private func schedulePoll() {
        guard pollTask == nil, native?.needsShutdown == true || startAfterPrepare else { return }
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(1)) } catch { break }
                guard let self else { break }
                if self.busy { continue }
                await self.pollRuntime()
                if self.native?.needsShutdown != true && !self.startAfterPrepare { break }
            }
            self?.pollTask = nil
        }
    }

    private func pollRuntime() async {
        guard let bridge, let context, !busy, !quitting, !pollingStatus,
              !staticExport.retainsOrdinaryBake, !staticExport.retainsOrdinaryBakeViewer else { return }
        // Passive observations must not move content or toggle action controls.
        // NativeBridge serializes the pipe; the ticket rejects observations
        // superseded by a foreground operation while the actor was awaiting I/O.
        pollingStatus = true
        defer { pollingStatus = false }
        let generation = statusGeneration
        do {
            let observed = try await bridge.nativeStatus(context)
            guard generation == statusGeneration, !busy, !quitting else { return }
            native = observed
            if native?.busy == false {
                if let code = native?.errorCode { failure = BridgeFailure(code); startAfterPrepare = false }
                if startAfterPrepare && native?.configuration != nil && !quitting {
                    startAfterPrepare = false; serviceRequested = true
                    busy = true
                    defer { busy = false }
                    do { native = try await bridge.start(context) }
                    catch { failure = error as? BridgeFailure ?? BridgeFailure("NATIVE_CONNECTION_FAILED") }
                }
                if native?.needsShutdown == false { serviceRequested = false }
            }
        } catch {
            guard generation == statusGeneration, !busy, !quitting else { return }
            failure = error as? BridgeFailure ?? BridgeFailure("NATIVE_CONNECTION_FAILED")
        }
    }

    func stopForQuit() async -> Bool {
        guard !connectedAuthoringRequestInFlight else { return false }
        guard !staticExport.retainsOrdinaryBakeViewer else {
            failure = BridgeFailure("NATIVE_STATIC_STOP_PENDING")
            return false
        }
        quitting = true; startAfterPrepare = false
        defer { quitting = false }
        while busy || exhibitions.oexImport.busy { try? await Task.sleep(for: .milliseconds(100)) }
        guard await authoring.closeGPUPreviewAndWait() else { failure = BridgeFailure("GPU_PREVIEW_DRAIN_PENDING"); return false }
        await authoring.cancelImportAndWait()
        await presentationSave?.value
        guard !presentationPending else {
            failure = presentationSaveFailure ?? BridgeFailure("NATIVE_SAVE_FAILED")
            return false
        }
        guard let bridge, let context else { return !serviceRequested }
        while hosting.busy { try? await Task.sleep(for: .milliseconds(100)) }
        guard await hosting.cancelAndWait() else { failure = BridgeFailure("HOSTED_OPERATION_UNCERTAIN"); return false }
        guard await staticExport.cancelAndWait() else { failure = BridgeFailure("NATIVE_STATIC_STOP_PENDING"); return false }
        do {
            native = try await bridge.stop(context)
            let deadline = ContinuousClock.now.advanced(by: .seconds(90))
            while ContinuousClock.now < deadline || finalizingRestoration {
                native = try await bridge.nativeStatus(context)
                if native?.needsShutdown == false {
                    if let manifest = native?.configuration?.manifestSha256, native?.runtime?.hasOwnedProcesses == false {
                        await authoring.ownedImportRuntimeDidStop(manifestSHA256: manifest)
                    }
                    serviceRequested = false; return true
                }
                try await Task.sleep(for: .milliseconds(250))
            }
            failure = BridgeFailure("NATIVE_STOP_PENDING")
        } catch { failure = error as? BridgeFailure ?? BridgeFailure("NATIVE_CONNECTION_FAILED") }
        return false
    }

    func change(mode: Mode? = nil, step: Step? = nil, scale: Int? = nil) {
        guard !quitting, bridge != nil else { return }
        // SwiftUI's selection binding and detail view change in the same turn.
        // Runtime work and disk persistence must not disable or revert navigation.
        if selection.select(mode: mode, step: step, scale: scale) {
            exhibitions.viewportController.editingContextActive = presentation?.step == .select
            savePresentation()
        }
    }
    private func savePresentation() {
        guard presentationSave == nil, presentationPending, let bridge else { return }
        presentationSaveFailure = nil
        presentationSave = Task { [weak self] in
            guard let self else { return }
            defer { self.presentationSave = nil }
            let clock = ContinuousClock()
            var retryUntil = clock.now.advanced(by: .seconds(120))
            while let request = self.selection.nextSave() {
                do {
                    try self.selection.acknowledge(request, stored: await bridge.save(request.value))
                    retryUntil = clock.now.advanced(by: .seconds(120))
                } catch {
                    self.selection.failed(request)
                    let failure = error as? BridgeFailure ?? BridgeFailure("NATIVE_SAVE_FAILED")
                    // The runtime can hold the profile lock during startup.
                    // BUSY rejects the save before writing. Retry the newest
                    // selection with its current revision once the lock drains.
                    if failure.code == "BUSY", clock.now < retryUntil {
                        do { try await clock.sleep(until: min(retryUntil, clock.now.advanced(by: .milliseconds(500)))) }
                        catch { return }
                        continue
                    }
                    self.presentationSaveFailure = failure
                    self.failure = failure
                    return
                }
            }
        }
    }

}

extension Step {
    var title: String {
        switch self { case .prepare: "작업 환경"; case .create: "작품 관리"; case .select: "전시 편집"; case .preview: "전시 미리보기"; case .publish: "내보내기·공개" }
    }
    var symbol: String {
        switch self { case .prepare: "desktopcomputer"; case .create: "paintbrush"; case .select: "square.grid.2x2"; case .preview: "eye"; case .publish: "globe" }
    }
}

/// Approved resources in the existing app bundle. The system sidebar symbols
/// remain small; the brand roles appear at >=32pt in the existing screen header.
@MainActor
private enum NativeBrandImages {
    private static func load(_ name: String, suffix: String, template: Bool) -> NSImage? {
        guard let url = Bundle.main.url(forResource: name, withExtension: suffix, subdirectory: "Brand"),
              let image = NSImage(contentsOf: url) else { return nil }
        image.size = NSSize(width: 32, height: 32)
        image.isTemplate = template
        return image
    }
    private static let manager = load("manager", suffix: "png", template: false)
    private static let studio = load("studio", suffix: "svg", template: true)
    private static let cms = load("cms", suffix: "svg", template: true)
    static func image(for step: Step?) -> NSImage? {
        switch step { case .some(.prepare): manager; case .some(.create): cms; case .some(.select): studio; default: nil }
    }
}

@MainActor
final class ManagerDelegate: NSObject, NSApplicationDelegate {
    weak var model: ManagerModel?
    weak var capture: NativeSceneCaptureRunner?
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        if let capture, capture.requested { capture.cancel() }
        return false
    }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if model?.connectedAuthoringRequestInFlight == true { return .terminateCancel }
        if let capture, capture.requested {
            if capture.mayTerminate { return .terminateNow }
            capture.cancel(); return .terminateCancel
        }
        guard let model, model.mayHaveServices || model.hasUnsavedAuthoring || model.presentationPending || model.authoring.gpuPreviewPending else { return .terminateNow }
        if model.quitting { return .terminateCancel }
        if model.mayHaveServices || model.hasUnsavedAuthoring {
        let alert = NSAlert()
        alert.messageText = "로컬 작업을 정지하고 종료할까요?"
        alert.informativeText = model.hasUnsavedAuthoring ? "저장본에 반영하지 않은 입력이 있습니다. 이 Mac에 보관한 전시는 다시 열 수 있지만, 아직 보관하지 않은 입력은 사라집니다. 계속 편집하려면 취소하세요." : "이 Mac의 제작 서비스가 정지됩니다. 저장된 작품과 인터넷에 공개한 전시는 유지됩니다."
        alert.addButton(withTitle: "정지하고 종료")
        alert.addButton(withTitle: "취소")
        guard alert.runModal() == .alertFirstButtonReturn else { return .terminateCancel }
        }
        Task {
            let stopped = await model.stopForQuit()
            sender.reply(toApplicationShouldTerminate: stopped)
        }
        return .terminateLater
    }
}

struct ManagerApp: App {
    @NSApplicationDelegateAdaptor(ManagerDelegate.self) private var delegate
    @StateObject private var model = ManagerModel()
    @StateObject private var capture = NativeSceneCaptureRunner()
    private var legalIndexURL: URL? {
        Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "NativeRuntime-Legal")
    }
    var body: some Scene {
        Window("ExhibitOS Manager", id: "manager") {
            if capture.requested {
                NativeSceneCaptureView(runner: capture).onAppear { delegate.capture = capture; capture.start() }
            } else {
                ManagerView(model: model).task { delegate.model = model; await model.refresh() }
            }
        }
        .defaultSize(width: 960, height: 680)
        .commands {
            CommandMenu("작업") {
                Button("상태 다시 확인") { Task { await model.refresh() } }
                    .keyboardShortcut("r").disabled(capture.requested || model.busy)
                Button("로컬 제작 시작") { Task { await model.prepareAndStart() } }.disabled(capture.requested || !model.canStart)
                Button("로컬 제작 정지") { Task { await model.stop() } }.disabled(capture.requested || !model.canStop)
                Divider()
                ForEach(Step.allCases, id: \.self) { step in
                    Button(step.title) { model.change(step: step) }
                        .disabled(model.quitting || model.presentation == nil)
                }
            }
            CommandMenu("보기") {
                Button("일반 모드") { model.change(mode: .beginner) }.disabled(capture.requested)
                Button("전문가 모드") { model.change(mode: .expert) }.disabled(capture.requested)
            }
            CommandGroup(after: .help) {
                Button("라이선스 및 소스 보기") {
                    if let url = legalIndexURL { NSWorkspace.shared.open(url) }
                }.disabled(legalIndexURL == nil)
            }
        }
        Settings {
            Form {
                Picker("글자 크기", selection: Binding(get: { model.presentation?.textScale ?? 100 }, set: { value in model.change(scale: value) })) {
                    ForEach([100, 125, 150, 175, 200], id: \.self) { Text("\($0)%").tag($0) }
                }.disabled(model.quitting || model.presentation == nil)
                    Text("창을 닫아도 로컬 제작은 계속됩니다. 앱을 종료하면 로컬 제작을 정지합니다.").foregroundStyle(.secondary)
            }.padding().frame(width: 420)
        }
    }
}

struct ManagerView: View {
    @ObservedObject var model: ManagerModel
    @State private var navigationVisibility = NavigationSplitViewVisibility.automatic
    @FocusState private var accountField: AccountField?
    private enum AccountField { case subject, password }
    @ScaledMetric(relativeTo: .body) private var bodySize = 13.0
    @ScaledMetric(relativeTo: .title2) private var headingSize = 24.0
    private var scale: CGFloat { CGFloat(model.presentation?.textScale ?? 100) / 100 }
    private func bakeStaticPublication(_ completed: NativePublicationCompleted, _ owner: StaticExportOwner,
                                       _ output: URL) async {
        let cutoff = ContinuousClock.now.advanced(by: .seconds(720))
        await model.bakeCurrentStaticPublication(completed, owner: owner, to: output, cutoff: cutoff)
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $navigationVisibility) {
            List(selection: Binding<Step?>(get: { model.presentation?.step }, set: { step in
                if let step { model.change(step: step) }
            })) {
                ForEach(Step.allCases, id: \.self) { step in Label(step.title, systemImage: step.symbol).tag(step) }
            }.disabled(model.quitting || model.presentation == nil)
                .navigationSplitViewColumnWidth(min: 180, ideal: 210, max: 320)
        } detail: {
            VStack(spacing: 0) {
                workbenchStatus
            ZStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 12) {
                        if let image = NativeBrandImages.image(for: model.presentation?.step) {
                            Image(nsImage: image).resizable().renderingMode(image.isTemplate ? .template : .original).scaledToFit()
                                .frame(width: 32 * scale, height: 32 * scale).accessibilityHidden(true)
                        }
                        Text(model.presentation?.step.title ?? "작업 환경").font(.system(size: headingSize * scale, weight: .semibold)).accessibilityAddTraits(.isHeader)
                    }
                    if model.quitting { ProgressView(model.finalizingRestoration ? "복원 최종 확인을 마친 뒤 종료합니다…" : "로컬 작업을 정지한 뒤 종료합니다…") }
                    else if model.runtimeBusy { ProgressView(operationTitle) }
                    else if model.busy { ProgressView(model.maintenanceProgress ?? model.authoringConnectionStatus ?? "상태를 확인하고 있습니다…") }
                    if let failure = model.failure {
                        VStack(alignment: .leading, spacing: 8) {
                            Label(failure.localizedDescription, systemImage: "exclamationmark.triangle")
                            Button("다시 확인") { Task { await model.refresh() } }.disabled(model.busy)
                            DisclosureGroup("오류 상세") { Text(failure.code).textSelection(.enabled) }
                        }
                    }
                    if model.presentation != nil { content }
                    if model.presentation?.mode == .expert { details }
                    Spacer(minLength: 0)
                }.font(.system(size: bodySize * scale)).padding(28).frame(maxWidth: 800, alignment: .leading)
            }
            .opacity(workbenchActive ? 0 : 1)
            .allowsHitTesting(!workbenchActive)
            .accessibilityHidden(workbenchActive)
            NativeExhibitionView(model: model.exhibitions, authoring: model.authoring, controller: model.exhibitions.viewportController,
                                 oexImport: model.exhibitions.oexImport, ready: model.authoringReady,
                                 runtimeReady: model.ready, retainViewport: model.retainsAuthoringViewport,
                                 resume: { await model.connectPersonalAuthoring(revalidateExisting: true) },
                                 freshOEXOperationActive: model.native?.busy == true && model.native?.selectedOex == true && model.native?.operation == "importing_oex",
                                 mode: model.presentation?.mode ?? .beginner,
                                 connect: { await model.connectPersonalAuthoring() }, authoringConfiguration: model.native?.configuration,
                                 authoringRuntimeJobID: model.native?.runtime?.jobId, active: workbenchActive,
                                 readOnly: model.presentation?.step == .preview,
                                 canCreateOEXWorkspace: model.canMaintain && !model.pendingRestoration,
                                 createOEXWorkspace: { await model.createOEXWorkspace() },
                                 connectionAllowed: !model.busy && !model.quitting,
                                 edit: { model.change(step: .select) }, publish: { model.change(step: .publish) })
                .disabled(model.exhibitions.oexImport.busy)
                .opacity(workbenchActive ? 1 : 0)
                .allowsHitTesting(workbenchActive && !model.quitting)
                .accessibilityHidden(!workbenchActive)
                .font(.system(size: bodySize * scale))
            }
            }
        }
        .frame(minWidth: 680, minHeight: 480)
        .background {
            GeometryReader { geometry in
                Color.clear.onChange(of: geometry.size.width, initial: true) { _, width in
                    if width < 900 && workbenchActive { navigationVisibility = .detailOnly }
                }
                .onChange(of: workbenchActive) { _, active in
                    if active && geometry.size.width < 900 { navigationVisibility = .detailOnly }
                }
            }
        }
        .toolbar {
            ToolbarItem {
                Picker("사용 모드", selection: Binding(get: { model.presentation?.mode ?? .beginner }, set: { mode in model.change(mode: mode) })) {
                    Text("일반 모드").tag(Mode.beginner)
                    Text("전문가 모드").tag(Mode.expert)
                }.disabled(model.quitting || model.presentation == nil).help("같은 전시와 작업을 두 모드에서 사용합니다.")
            }
            ToolbarItem { Button("다시 확인", systemImage: "arrow.clockwise") { Task { await model.refresh() } }.disabled(model.busy) }
        }
        .modifier(NativeOrdinaryBakeViewerHost(model: model.staticExport))
    }
    @ViewBuilder private var workbenchStatus: some View {
        if workbenchActive && (model.quitting || model.runtimeBusy || model.busy || model.failure != nil) {
            VStack(alignment: .leading, spacing: 8) {
                if model.quitting || model.runtimeBusy || model.busy {
                    ProgressView(model.quitting ? "로컬 작업을 정지하고 있습니다…" : model.runtimeBusy ? operationTitle : model.maintenanceProgress ?? model.authoringConnectionStatus ?? "상태를 확인하고 있습니다…")
                        .controlSize(.small)
                }
                if let failure = model.failure {
                    HStack(alignment: .top, spacing: 8) {
                        Label(failure.localizedDescription, systemImage: "exclamationmark.triangle")
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Button("작업 공간 다시 연결") { Task { await model.connectPersonalAuthoring() } }
                            .controlSize(.small).fixedSize()
                            .disabled(!model.ready || model.busy || model.quitting)
                    }
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(nsColor: .windowBackgroundColor))
        }
    }
    private var workbenchActive: Bool { model.presentation?.step == .select || model.presentation?.step == .preview }
    private var publicationPane: NativePublicationView {
        let bake: (@MainActor (NativePublicationCompleted, StaticExportOwner, URL) async -> Void)?
        let openBakeViewer: (@MainActor () async -> Void)?
        if model.offersOrdinaryBake {
            openBakeViewer = { await model.openOrdinaryBakeViewer() }
            bake = { completed, owner, output in
                await bakeStaticPublication(completed, owner, output)
            }
        } else {
            bake = nil
            openBakeViewer = nil
        }
        return NativePublicationView(model: model.publication, source: model.exhibitions, staticExport: model.staticExport,
                                     hosting: model.hosting, ready: model.ready, mode: model.presentation?.mode ?? .beginner,
                                     bake: bake, openBakeViewer: openBakeViewer, preview: { model.change(step: .preview) },
                                     connect: { await model.connectPersonalAuthoring() })
    }

    @ViewBuilder private var content: some View {
        switch model.presentation?.step ?? .prepare {
        case .prepare:
            Label(model.ready ? "이 Mac에서 제작할 준비가 되었습니다." : "작품과 전시를 만들 준비를 하세요.", systemImage: model.ready ? "checkmark.circle" : "desktopcomputer")
            Text("작품은 이 Mac에 저장됩니다. 인터넷 공개는 나중에 선택합니다.").foregroundStyle(.secondary)
            if model.native?.accountRequired == true && model.native?.configuration == nil {
                Form {
                    TextField("처음 사용할 계정", text: $model.accountSubject)
                        .focused($accountField, equals: .subject)
                        .textContentType(.username)
                        .onSubmit { accountField = .password }
                    SecureField("비밀번호", text: $model.accountPassword)
                        .focused($accountField, equals: .password)
                        .textContentType(.newPassword)
                    Text("계정은 영문·숫자 등 3–128자, 비밀번호는 12자 이상을 사용하세요.").foregroundStyle(.secondary)
                }.formStyle(.grouped).fixedSize(horizontal: false, vertical: true)
                    .disabled(model.runtimeBusy || model.quitting)
            }
            HStack {
                if !model.ready {
                    Button(model.native?.configuration == nil ? "이 Mac에서 시작하기" : "로컬 제작 시작") { Task { await model.prepareAndStart() } }
                        .buttonStyle(.borderedProminent)
                        .disabled(!model.canStart)
                } else {
                    Button("작품 관리 열기") { model.change(step: .create) }.buttonStyle(.borderedProminent)
                }
                if model.canStop {
                    Button(model.runtimeBusy ? "작업 정지 요청" : "로컬 제작 정지") { Task { await model.stop() } }
                }
            }
            if let runtime = model.native?.runtime, runtime.state == "stopping" {
                Text("로컬 작업이 정지되기를 기다리고 있습니다. 데이터는 유지됩니다.").foregroundStyle(.secondary)
            }
            if let code = model.native?.runtime?.errorCode, model.failure == nil {
                Text(BridgeFailure(code).localizedDescription).foregroundStyle(.secondary)
            }
            NativeMaintenanceView(model: model)
        case .create:
            NativeAuthoringView(model: model.authoring, configuration: model.native?.configuration, ready: model.ready,
                                runtimeJobID: model.native?.runtime?.jobId, mode: model.presentation?.mode ?? .beginner,
                                connect: { await model.connectPersonalAuthoring() })
        case .select, .preview:
            EmptyView() // The same mounted workbench above owns both purposes.
        case .publish:
            publicationPane
        }
        if !model.jobs.isEmpty {
            GroupBox("작업 기록") {
                ForEach(model.jobs) { job in
                    VStack(alignment: .leading) {
                        Text("\(job.action) · \(job.state)")
                        if let guidance = job.guidance { Text(guidance).foregroundStyle(.secondary) }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }
    private var operationTitle: String {
        switch model.native?.operation {
        case "preparing": "제작 환경을 준비하고 있습니다…"
        case "starting":
            switch model.native?.runtime?.state {
            case "starting_database": "로컬 데이터베이스를 시작하고 있습니다…"
            case "starting_services": "로컬 제작 서비스의 준비 상태를 확인하고 있습니다…"
            default: "로컬 제작을 시작하고 있습니다…"
            }
        case "importing_oex": "OEX를 검증하고 전시를 가져오고 있습니다…"
        case "stopping": "로컬 작업을 정지하고 있습니다…"
        case "backing_up": "백업을 저장하고 무결성을 확인하고 있습니다…"
        case "restoring": "새 작업 공간에 백업을 복원하고 있습니다…"
        case "activating_restore": "복원한 작업 공간을 다시 확인하고 있습니다…"
        default: "상태를 확인하고 있습니다…"
        }
    }
    private var details: some View {
        GroupBox("상세 상태") {
            VStack(alignment: .leading, spacing: 8) {
                Text("실행 상태: \(model.native?.runtime?.state ?? (model.runtimeBusy ? operationTitle : "정지됨"))")
                if let context = model.context,
                   let selected = context.installations.first(where: { $0.id == context.activeId }) {
                    Text("저장 위치: \(selected.path)").textSelection(.enabled)
                }
                if let runtime = model.native?.runtime {
                    Text("작업: \(runtime.jobId ?? "없음")").textSelection(.enabled)
                    Text("로컬 포트: \(runtime.ports.web) · API \(runtime.ports.api) · DB \(runtime.ports.database)")
                }
                Text("창 닫기는 제작을 유지합니다. 앱 종료는 로컬 제작을 정지하며 인터넷에 공개한 전시는 유지합니다.")
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

#Preview("일반 모드 · Light") {
    ManagerView(model: ManagerModel(preview: Presentation())).preferredColorScheme(.light)
}
#Preview("전문가 모드 · Dark") {
    ManagerView(model: ManagerModel(preview: Presentation(mode: .expert))).preferredColorScheme(.dark)
}
#Preview("200% · 좁은 창") {
    ManagerView(model: ManagerModel(preview: Presentation(textScale: 200)))
        .frame(width: 680, height: 480)
}
