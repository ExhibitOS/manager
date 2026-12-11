// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import AppKit
import ManagerCore

struct StaticExportOwner: Equatable {
    let workspaceId: String
    let tenantId: String
    let principalId: String

    func matches(_ status: NativeStaticExportStatus) -> Bool {
        workspaceId == status.workspaceId && tenantId == status.tenantId && principalId == status.principalId
    }
}

@MainActor
final class StaticExportModel: ObservableObject {
    private struct StartAttempt {
        let id = UUID()
        let connection: UUID
        let runtimeGeneration: String
        let owner: StaticExportOwner
        let publication: NativePublication
        let output: URL
        let privateEditor: Bool

        func matches(_ status: NativeStaticExportStatus) -> Bool {
            owner.matches(status) && status.matchesRequest(publication, output: output, privateEditor: privateEditor,
                                                          roomIndirect: nil)
        }
    }

    private struct ExportBinding {
        let connection: UUID
        let runtimeGeneration: String?
        let original: NativeStaticExportStatus
    }

    @Published private(set) var status: NativeStaticExportStatus?
    @Published private(set) var choosing = false
    @Published private(set) var failure: BridgeFailure?
    @Published private(set) var notice = ""
    @Published private(set) var starting = false
    @Published private(set) var inspectingBudget = false
    @Published private(set) var openingViewer = false
    @Published var viewer: NativeStaticViewerEntry?
    private var exportGeneration = UUID()
    private var connectionGeneration = UUID()
    private var viewerGeneration = UUID()
    @Published private var budgetInspection: (publication: NativePublication, report: DocumentValue?)?

    func budgetInspection(for publication: NativePublication) -> (report: DocumentValue?, attempted: Bool) {
        guard let budgetInspection, budgetInspection.publication == publication else { return (nil, false) }
        return (budgetInspection.report, true)
    }
    var running: Bool { status?.running == true }
    private var read: (() async throws -> NativeStaticExportStatus?)?
    private var connectionIsCurrent: (() -> Bool)?
    private var currentRuntimeGeneration: (() -> String?)?
    private var mayStart: (() -> Bool)?
    private var start: ((String, URL, Bool) async throws -> NativeStaticExportStatus)?
    private var cancel: (() async throws -> NativeStaticExportStatus?)?
    private var openPreview: ((String) async throws -> NativeStaticViewerEntry)?
    private var closePreview: ((String) async throws -> Void)?
    @Published private var viewerReservation: (id: String, binding: ExportBinding, close: (String) async throws -> Void)?
    private var closingViewer = false
    @Published private var draining = false
    @Published private var ordinaryBakeOwner: NativeOrdinaryBakeRun?
    @Published private var ordinaryBakeResult: (run: NativeOrdinaryBakeRun, receipt: NativeStaticExportReceipt)?
    @Published private(set) var baking = false
    @Published private(set) var cancellingBake = false
    private var ordinaryBakeTask: Task<NativeOrdinaryBakeRun.Disposition, Error>?
    var retainsOrdinaryBake: Bool { ordinaryBakeOwner != nil }
    var ordinaryBakeReceipt: NativeStaticExportReceipt? {
        guard let result = ordinaryBakeResult, result.run.completedResultIsCurrent else { return nil }
        return result.receipt
    }
    @Published private var ordinaryBakeViewerOwner: NativeOrdinaryBakeRun?
    @Published private var ordinaryBakeViewerPresentation: NativeOrdinaryBakeViewerPresentation?
    @Published private var ordinaryBakePresenterID: UUID?
    private var retainedBakeViewerPresentation: NativeOrdinaryBakeViewerPresentation?
    private var ordinaryBakeViewerCloseBudget: (local: Duration, helper: Duration)?
    var retainsOrdinaryBakeViewer: Bool { ordinaryBakeViewerOwner != nil }
    @Published private var pendingStart: StartAttempt?
    private var exportBinding: ExportBinding?
    private var nativeStartInFlight = false
    @Published private(set) var readingExportStatus = false
    @Published private(set) var cancellingExport = false
    var exportStatusUnconfirmed: Bool { (pendingStart != nil && !starting) || status?.hasUnconfirmedCommit == true }
    var hasUnsettledExport: Bool {
        starting || running || pendingStart != nil || status?.hasUnconfirmedCommit == true || cancellingExport || draining
            || retainsOrdinaryBake || cancellingBake || retainsOrdinaryBakeViewer
    }
    var settledStatus: NativeStaticExportStatus? {
        guard !hasUnsettledExport, let binding = exportBinding, isCurrent(binding) else { return nil }
        return status
    }
    var completedReceiptForHosting: NativeStaticExportReceipt? {
        guard let status = settledStatus, status.privateEditor != true, status.roomIndirect == nil,
              let receipt = status.receipt, status.hasMatchingReceipt(receipt) else { return nil }
        return receipt
    }
    var canOpenViewer: Bool {
        openPreview != nil && !hasUnsettledExport && !openingViewer && viewerReservation == nil
            && exportBinding.map(isCurrent) == true
    }
    var canChooseExport: Bool {
        start != nil && !choosing && !hasUnsettledExport && !readingExportStatus
            && !openingViewer && !closingViewer && viewerReservation == nil
    }
    var viewerClosePending: Bool { viewer == nil && viewerReservation != nil }
    private var poll: Task<Void, Never>?
    func connect(connectionIsCurrent: @escaping () -> Bool, runtimeGeneration: @escaping () -> String?,
                 mayStart: @escaping () -> Bool,
                 read: @escaping () async throws -> NativeStaticExportStatus?, start: @escaping (String, URL, Bool) async throws -> NativeStaticExportStatus, cancel: @escaping () async throws -> NativeStaticExportStatus?,
                 openPreview: @escaping (String) async throws -> NativeStaticViewerEntry, closePreview: @escaping (String) async throws -> Void) async {
        guard !hasUnsettledExport, !readingExportStatus, !openingViewer, !closingViewer else { return }
        // A live model cannot rebind the last result to a different helper.
        if exportBinding != nil {
            await readExportStatus()
            return
        }
        let connection = connectionGeneration
        await closeViewer()
        guard connection == connectionGeneration, !hasUnsettledExport, !readingExportStatus,
              !openingViewer, !closingViewer, viewerReservation == nil, exportBinding == nil else { return }
        connectionGeneration = UUID()
        exportGeneration = UUID()
        budgetInspection = nil
        self.connectionIsCurrent = connectionIsCurrent
        currentRuntimeGeneration = runtimeGeneration
        self.mayStart = mayStart
        self.read = read; self.start = start; self.cancel = cancel
        self.openPreview = openPreview; self.closePreview = closePreview
        await readExportStatus()
    }
    func showViewer(_ completed: NativeStaticExportStatus) async {
        guard canOpenViewer, let binding = exportBinding, isCurrent(binding),
              matchesOriginalExport(completed, binding.original),
              let current = status, current.jobId == completed.jobId,
              let receipt = current.receipt, current.hasMatchingReceipt(receipt),
              let openPreview, let closePreview else { return }
        let generation = viewerGeneration
        openingViewer = true; failure = nil
        defer { openingViewer = false }
        do {
            let entry = try await openPreview(completed.jobId)
            viewerReservation = (entry.id, binding, closePreview)
            guard !Task.isCancelled, !draining,
                  generation == viewerGeneration, isCurrent(binding), let latest = status,
                  latest.jobId == current.jobId, latest.receipt == receipt, latest.hasMatchingReceipt(receipt) else {
                await closeViewer()
                return
            }
            guard entry.revisionSha256 == receipt.revisionSha256,
                  let origin = URLComponents(url: entry.url, resolvingAgainstBaseURL: false),
                  origin.scheme == "http", origin.host == "127.0.0.1",
                  let port = origin.port, port >= 1024, origin.path == "/index.html",
                  origin.user == nil, origin.password == nil, origin.query == nil, origin.fragment == nil else {
                await closeViewer()
                throw BridgeFailure("NATIVE_STATIC_VIEWER_RECEIPT_INVALID")
            }
            viewer = entry
        } catch { failure = error as? BridgeFailure ?? BridgeFailure("NATIVE_STATIC_VIEWER_UNAVAILABLE") }
    }
    func closeViewer(id: String? = nil) async {
        guard id == nil || viewerReservation?.id == id else { return }
        viewerGeneration = UUID()
        viewer = nil
        guard !closingViewer, let reservation = viewerReservation else { return }
        guard isCurrent(reservation.binding) else {
            failure = BridgeFailure("NATIVE_STATIC_VIEWER_UNAVAILABLE")
            return
        }
        closingViewer = true
        defer { closingViewer = false }
        do {
            try await reservation.close(reservation.id)
            guard isCurrent(reservation.binding), viewerReservation?.id == reservation.id else {
                throw BridgeFailure("NATIVE_STATIC_VIEWER_UNAVAILABLE")
            }
            viewerReservation = nil
        }
        catch { failure = error as? BridgeFailure ?? BridgeFailure("NATIVE_STATIC_VIEWER_UNAVAILABLE") }
    }
    private func follow() {
        guard poll == nil else { return }
        poll = Task { [weak self] in
            defer { self?.poll = nil }
            while let self, !Task.isCancelled, self.running, !self.draining {
                do {
                    try await Task.sleep(for: .milliseconds(250))
                    guard !Task.isCancelled, !self.draining, !self.cancellingExport, let read = self.read else { return }
                    guard let binding = self.exportBinding, self.isCurrent(binding),
                          let observed = try await read(), self.isCurrent(binding),
                          self.matchesOriginalExport(observed, binding.original) else {
                        throw BridgeFailure("NATIVE_STATIC_STOP_PENDING")
                    }
                    guard !Task.isCancelled, self.running, !self.draining, !self.cancellingExport else { return }
                    self.status = observed
                } catch is CancellationError { return }
                catch { self.failure = error as? BridgeFailure ?? BridgeFailure("NATIVE_STATIC_EXPORT_FAILED"); return }
            }
        }
    }
    func chooseAndExport(_ completed: NativePublicationCompleted, owner: StaticExportOwner, privateEditor: Bool = false,
                         isCurrent: () -> Bool, inspectBudget: (() async throws -> DocumentValue)? = nil) async {
        guard canChooseExport, isCurrent(),
              let output = await chooseOutput(privateEditor: privateEditor), isCurrent() else { return }
        await export(completed.publication, to: output, owner: owner, privateEditor: privateEditor,
                     isCurrent: isCurrent, inspectBudget: inspectBudget)
    }

    func chooseAndBake(isCurrent: () -> Bool, start: (URL) async -> Void) async {
        guard canChooseExport, isCurrent(),
              let output = await chooseOutput(privateEditor: false), isCurrent() else { return }
        await start(output)
    }

    private func chooseOutput(privateEditor: Bool) async -> URL? {
        let generation = exportGeneration
        choosing = true; failure = nil; notice = ""
        defer { choosing = false }
        let panel = NSOpenPanel()
        panel.title = privateEditor ? "개인 사본 편집을 포함한 전시 저장 위치" : "정적 전시 저장 위치"
        panel.message = "선택한 위치에 새 전시 폴더를 만듭니다. 기존 파일은 그대로 보관됩니다."
        panel.prompt = "이 위치에 저장"
        panel.canChooseDirectories = true; panel.canChooseFiles = false; panel.allowsMultipleSelection = false; panel.canCreateDirectories = true
        guard let window = NSApp.keyWindow ?? NSApp.windows.first(where: { $0.identifier?.rawValue == "manager" }) else {
            failure = BridgeFailure("NATIVE_STATIC_OUTPUT_INVALID")
            return nil
        }
        let answer = await withCheckedContinuation { continuation in panel.beginSheetModal(for: window) { continuation.resume(returning: $0) } }
        guard answer == .OK, let parent = panel.url else { notice = "저장을 취소했습니다."; return nil }
        guard generation == exportGeneration, !Task.isCancelled else { return nil }
        let prefix = privateEditor ? "ExhibitOS-개인사본-" : "ExhibitOS-전시-"
        return parent.resolvingSymlinksInPath().appendingPathComponent(prefix + String(UUID().uuidString.lowercased().prefix(8)), isDirectory: true)
    }

    func export(_ publication: NativePublication, to output: URL, owner: StaticExportOwner, privateEditor: Bool,
                isCurrent: () -> Bool, inspectBudget: (() async throws -> DocumentValue)?) async {
        guard !hasUnsettledExport, !readingExportStatus, !openingViewer, !closingViewer,
              viewerReservation == nil, let start else { return }
        guard isCurrent() else { failure = BridgeFailure("NATIVE_PUBLICATION_STATE_CHANGED"); return }
        let generation = exportGeneration
        starting = true
        defer { starting = false }
        if !privateEditor, let inspectBudget {
            inspectingBudget = true
            budgetInspection = (publication, nil)
            let report = try? await inspectBudget()
            inspectingBudget = false
            guard generation == exportGeneration, !Task.isCancelled else { return }
            budgetInspection = (publication, report)
        }
        guard generation == exportGeneration, !Task.isCancelled, !draining else { return }
        guard isCurrent(), connectionIsCurrent?() == true, mayStart?() == true, let runtimeGeneration = currentRuntimeGeneration?() else {
            budgetInspection = nil
            failure = BridgeFailure("NATIVE_PUBLICATION_STATE_CHANGED")
            return
        }
        nativeStartInFlight = true
        let attempt = StartAttempt(connection: connectionGeneration, runtimeGeneration: runtimeGeneration,
                                   owner: owner, publication: publication,
                                   output: output, privateEditor: privateEditor)
        ordinaryBakeResult = nil
        pendingStart = attempt
        defer { nativeStartInFlight = false }
        do {
            let started = try await start(publication.publicationId, output, privateEditor)
            try resolveStart(attempt, observed: started)
            follow()
        }
        catch { failure = error as? BridgeFailure ?? BridgeFailure("NATIVE_STATIC_EXPORT_FAILED") }
    }
    private func resolveStart(_ attempt: StartAttempt, observed: NativeStaticExportStatus?) throws {
        guard connectionIsCurrent?() == true, connectionGeneration == attempt.connection, pendingStart?.id == attempt.id,
              currentRuntimeGeneration?() == attempt.runtimeGeneration,
              let observed, attempt.matches(observed) else {
            throw BridgeFailure("NATIVE_STATIC_EXPORT_FAILED")
        }
        exportBinding = ExportBinding(connection: attempt.connection, runtimeGeneration: attempt.runtimeGeneration,
                                      original: observed)
        status = observed
        pendingStart = nil
        failure = nil
    }

    private func readExportStatus() async {
        guard connectionIsCurrent?() == true, !nativeStartInFlight, !readingExportStatus, let read else { return }
        let connection = connectionGeneration
        let attempt = pendingStart
        let binding = exportBinding
        if let attempt {
            guard connection == attempt.connection, currentRuntimeGeneration?() == attempt.runtimeGeneration else { return }
        } else if let binding {
            guard isCurrent(binding) else { return }
        }
        let runtimeGeneration = currentRuntimeGeneration?()
        readingExportStatus = true
        defer { readingExportStatus = false }
        do {
            let observed = try await read()
            guard connectionIsCurrent?() == true, connection == connectionGeneration,
                  runtimeGeneration == currentRuntimeGeneration?() else { return }
            if let attempt {
                try resolveStart(attempt, observed: observed)
            } else if let binding {
                guard isCurrent(binding), let observed, matchesOriginalExport(observed, binding.original) else {
                    throw BridgeFailure("NATIVE_STATIC_STOP_PENDING")
                }
                status = observed
            } else {
                if let observed {
                    guard observed.format == 1, UUID(uuidString: observed.jobId) != nil, observed.hasConsistentOutcome else {
                        throw BridgeFailure("NATIVE_STATIC_EXPORT_FAILED")
                    }
                    exportBinding = ExportBinding(connection: connection, runtimeGeneration: runtimeGeneration, original: observed)
                }
                status = observed
            }
            if running { follow() }
        } catch { failure = error as? BridgeFailure ?? BridgeFailure("NATIVE_STATIC_EXPORT_FAILED") }
    }
    func recheckExportStatus() async {
        guard !draining else { return }
        await readExportStatus()
    }
    func cancelExport() async {
        guard !draining else { return }
        await requestCancelExport()
    }
    private func requestCancelExport() async {
        guard !cancellingExport, running else { return }
        guard let binding = exportBinding, isCurrent(binding), let cancel else {
            failure = BridgeFailure("NATIVE_STATIC_STOP_PENDING")
            return
        }
        cancellingExport = true
        defer { cancellingExport = false }
        do {
            guard let observed = try await cancel(), isCurrent(binding),
                  matchesOriginalExport(observed, binding.original) else {
                throw BridgeFailure("NATIVE_STATIC_STOP_PENDING")
            }
            status = observed
            if running && !draining { follow() }
        } catch { failure = error as? BridgeFailure ?? BridgeFailure("NATIVE_STATIC_EXPORT_FAILED") }
    }
    func performOrdinaryBake(_ run: NativeOrdinaryBakeRun) async {
        guard canChooseExport, ordinaryBakeOwner == nil else { return }
        ordinaryBakeOwner = run
        ordinaryBakeResult = nil
        status = nil
        exportBinding = nil
        failure = nil
        notice = ""
        baking = true
        let task = Task { try await run.perform() }
        ordinaryBakeTask = task
        do {
            recordBakeDisposition(try await task.value, run: run)
        } catch {
            if !cancellingBake { failure = error as? BridgeFailure ?? BridgeFailure("NATIVE_STATIC_STOP_PENDING") }
        }
        baking = false
        ordinaryBakeTask = nil
        if !run.holdsOriginalOwner { ordinaryBakeOwner = nil }
    }

    func cancelHeldOrdinaryBake() async {
        guard let run = ordinaryBakeOwner, !cancellingBake else { return }
        cancellingBake = true
        defer { cancellingBake = false }
        if let task = ordinaryBakeTask {
            task.cancel()
            _ = await task.result
        }
        guard ordinaryBakeOwner === run, run.holdsOriginalOwner else { return }
        do {
            recordBakeDisposition(try await run.cancelAfterLocalRetirement(), run: run)
            failure = nil
        } catch {
            failure = error as? BridgeFailure ?? BridgeFailure("NATIVE_STATIC_STOP_PENDING")
        }
        if !run.holdsOriginalOwner { ordinaryBakeOwner = nil }
    }

    private func recordBakeDisposition(_ disposition: NativeOrdinaryBakeRun.Disposition, run: NativeOrdinaryBakeRun) {
        switch disposition {
        case .notAllocated: notice = "그림자 베이크 작업이 시작되지 않았습니다."
        case .cancelled: notice = "그림자 베이크를 중단했습니다."
        case .completed(let receipt): ordinaryBakeResult = (run, receipt)
        }
    }

    func attachOrdinaryBakePresenter(_ id: UUID) {
        guard ordinaryBakePresenterID == nil else { return }
        ordinaryBakePresenterID = id
    }

    func detachOrdinaryBakePresenter(_ id: UUID) {
        guard ordinaryBakePresenterID == id else { return }
        ordinaryBakePresenterID = nil
        _ = ordinaryBakeViewerPresentation?.withdrawBeforeMount()
        // Detachment withdraws the sheet, not the original Viewer custody.
        ordinaryBakeViewerPresentation = nil
    }

    func visibleOrdinaryBakeViewer(for presenter: UUID) -> NativeOrdinaryBakeViewerPresentation? {
        guard ordinaryBakePresenterID == presenter else { return nil }
        return ordinaryBakeViewerPresentation
    }

    var canOpenOrdinaryBakeViewer: Bool {
        ordinaryBakePresenterID != nil && !choosing && !hasUnsettledExport && !readingExportStatus && !openingViewer && !closingViewer
            && viewerReservation == nil && ordinaryBakeResult?.run.canOpenVerifiedViewer == true
    }

    func showOrdinaryBakeViewer(cutoff: ContinuousClock.Instant,
                                localRetirementBudget: Duration, helperCloseBudget: Duration) async {
        guard canOpenOrdinaryBakeViewer, localRetirementBudget > .zero, helperCloseBudget > .zero,
              let presenter = ordinaryBakePresenterID, let result = ordinaryBakeResult else { return }
        let run = result.run
        ordinaryBakeViewerOwner = run
        ordinaryBakeViewerCloseBudget = (localRetirementBudget, helperCloseBudget)
        openingViewer = true
        failure = nil
        defer {
            openingViewer = false
            if !run.holdsOriginalViewer {
                ordinaryBakeViewerOwner = nil
                ordinaryBakeViewerCloseBudget = nil
            }
        }
        do {
            let entry = try await run.openVerifiedViewer(cutoff: cutoff)
            guard ordinaryBakePresenterID == presenter, run.verifiedViewerIsPresentable else {
                throw BridgeFailure("NATIVE_STATIC_VIEWER_UNAVAILABLE")
            }
            let presentation = NativeOrdinaryBakeViewerPresentation(entry: entry)
            retainedBakeViewerPresentation = presentation
            ordinaryBakeViewerPresentation = presentation
        } catch { failure = error as? BridgeFailure ?? BridgeFailure("NATIVE_STATIC_VIEWER_UNAVAILABLE") }
    }

    func closeOrdinaryBakeViewer(id: String) async {
        guard !openingViewer, !closingViewer, let run = ordinaryBakeViewerOwner, run.originalViewerID == id,
              let budget = ordinaryBakeViewerCloseBudget else { return }
        let localDeadline = ContinuousClock.now.advanced(by: budget.local)
        let presentation = retainedBakeViewerPresentation
        guard presentation == nil || presentation?.id == id else { return }
        closingViewer = true
        defer { closingViewer = false }
        do {
            try await run.closeVerifiedViewer(id: id, localRetirement: {
                if let presentation, !(await presentation.retire(until: localDeadline)) { return false }
                // A privately held presentation is never discarded for a mere
                // SwiftUI dismissal. With no presentation this Entry was never mounted.
                self.ordinaryBakeViewerPresentation = nil
                return true
            }, cutoff: { ContinuousClock.now.advanced(by: budget.helper) })
            ordinaryBakeViewerOwner = nil
            ordinaryBakeViewerCloseBudget = nil
            retainedBakeViewerPresentation = nil
            failure = nil
        } catch { failure = error as? BridgeFailure ?? BridgeFailure("NATIVE_STATIC_VIEWER_UNAVAILABLE") }
    }

    var canCloseUnpresentedOrdinaryBakeViewer: Bool {
        !openingViewer && !closingViewer && ordinaryBakeViewerPresentation == nil
            && (retainedBakeViewerPresentation == nil || retainedBakeViewerPresentation?.hasReturned == true)
            && ordinaryBakeViewerOwner?.closableViewerID != nil
    }

    // An explicit Close can return an Entry whose presentation
    // was refused. An unconfirmed Open has no ID and remains held.
    func closeUnpresentedOrdinaryBakeViewer() async {
        guard canCloseUnpresentedOrdinaryBakeViewer, let id = ordinaryBakeViewerOwner?.closableViewerID else { return }
        await closeOrdinaryBakeViewer(id: id)
    }

    func invalidateOrdinaryBake() {
        ordinaryBakeOwner?.invalidate()
        ordinaryBakeViewerOwner?.invalidate()
    }

    func revokeOrdinaryBakeViewerWriteIfSessionChanged() {
        ordinaryBakeViewerOwner?.revokeViewerWriteIfSessionChanged()
    }

    func cancelAndWait() async -> Bool {
        guard !draining, !retainsOrdinaryBake, !retainsOrdinaryBakeViewer else { return false }
        draining = true
        defer {
            draining = false
            if running { follow() }
        }
        exportGeneration = UUID()
        if inspectingBudget { budgetInspection = nil }
        let end = ContinuousClock.now.advanced(by: .seconds(15))
        do {
            // A start or Viewer open can return after Stop has invalidated its UI.
            while nativeStartInFlight || openingViewer || closingViewer || readingExportStatus || cancellingExport {
                guard ContinuousClock.now < end else { return false }
                try await Task.sleep(for: .milliseconds(100))
            }
            await closeViewer()
            guard viewerReservation == nil else { return false }
            if pendingStart != nil || status?.hasUnconfirmedCommit == true { await readExportStatus() }
            guard pendingStart == nil, status?.hasUnconfirmedCommit != true else { return false }
            guard running else { return true }
            guard let binding = exportBinding, isCurrent(binding) else { return false }
            await requestCancelExport()
            while running, ContinuousClock.now < end {
                try await Task.sleep(for: .milliseconds(100))
                guard isCurrent(binding), let read, let observed = try await read(), isCurrent(binding),
                      matchesOriginalExport(observed, binding.original) else { return false }
                status = observed
            }
            return isCurrent(binding) && !running && status?.hasUnconfirmedCommit != true
        } catch {
            failure = error as? BridgeFailure ?? BridgeFailure("NATIVE_STATIC_EXPORT_FAILED")
            return false
        }
    }

    private func isCurrent(_ binding: ExportBinding) -> Bool {
        connectionIsCurrent?() == true && binding.connection == connectionGeneration && binding.runtimeGeneration == currentRuntimeGeneration?()
            && exportBinding?.original.jobId == binding.original.jobId
    }

    private func matchesOriginalExport(_ observed: NativeStaticExportStatus, _ active: NativeStaticExportStatus) -> Bool {
        if let status, status.hasUnconfirmedCommit {
            guard observed.receipt == status.receipt else { return false }
        }
        return observed.format == active.format && observed.jobId == active.jobId && observed.workspaceId == active.workspaceId
            && observed.tenantId == active.tenantId && observed.principalId == active.principalId
            && observed.publicationId == active.publicationId && observed.revisionSha256 == active.revisionSha256
            && observed.output == active.output && (observed.privateEditor ?? false) == (active.privateEditor ?? false)
            && observed.roomIndirect?.rawValue == active.roomIndirect?.rawValue && observed.hasConsistentOutcome
    }
}

// The Manager window owns this presenter across all workspace steps.
@MainActor
struct NativeOrdinaryBakeViewerHost: ViewModifier {
    @ObservedObject var model: StaticExportModel
    @State private var attachment: (model: StaticExportModel, id: UUID)?

    private func attach() {
        guard attachment?.model !== model else { return }
        detach()
        let id = UUID()
        attachment = (model, id)
        model.attachOrdinaryBakePresenter(id)
    }

    private func detach() {
        guard let attachment else { return }
        attachment.model.detachOrdinaryBakePresenter(attachment.id)
        self.attachment = nil
    }

    func body(content: Content) -> some View {
        content
            .onAppear { attach() }
            .onDisappear { detach() }
            .onChange(of: ObjectIdentifier(model)) {
                if attachment != nil { attach() }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if model.retainsOrdinaryBakeViewer && model.openingViewer {
                    ProgressView("그림자를 베이크한 전시를 확인하고 있습니다…")
                        .padding()
                }
                if model.canCloseUnpresentedOrdinaryBakeViewer {
                    Button("그림자를 베이크한 전시 닫기") {
                        Task { await model.closeUnpresentedOrdinaryBakeViewer() }
                    }
                    .padding()
                }
            }
            .sheet(item: Binding<NativeOrdinaryBakeViewerPresentation?>(get: {
                guard let attachment, attachment.model === model else { return nil }
                return model.visibleOrdinaryBakeViewer(for: attachment.id)
            }, set: { _ in })) { presentation in
                NativeStaticViewerSheet(entry: presentation.entry, close: {
                    Task { await model.closeOrdinaryBakeViewer(id: presentation.id) }
                }, ordinaryBake: presentation)
                    .interactiveDismissDisabled()
            }
    }
}

struct NativeStaticExportView: View {
    @ObservedObject var model: StaticExportModel
    let completed: NativePublicationCompleted?
    let owner: StaticExportOwner?
    let ready: Bool
    let bake: (@MainActor (NativePublicationCompleted, StaticExportOwner, URL) async -> Void)?
    let openBakeViewer: (@MainActor () async -> Void)?
    let inspectBudget: (NativePublicationCompleted) async throws -> DocumentValue
    let isCurrent: (NativePublicationCompleted, StaticExportOwner) -> Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Divider()
            Text("정적 전시 파일 저장").font(.headline)
            Text("호스팅에 올릴 Viewer와 감상용 작품 파일을 새 폴더에 저장합니다.").foregroundStyle(.secondary)
            if let completed, let owner, completed.publication.status == "published" {
                let budget = model.budgetInspection(for: completed.publication)
                if budget.attempted {
                    PreparedViewerBudgetStatusView(analysis: budget.report, calculating: model.inspectingBudget)
                }
                Button("정적 전시 폴더 저장…") {
                    Task {
                        await model.chooseAndExport(completed, owner: owner, isCurrent: { isCurrent(completed, owner) },
                                                    inspectBudget: { try await inspectBudget(completed) })
                    }
                }.disabled(!ready || !model.canChooseExport)
                if let bake {
                    Button("그림자를 베이크하여 저장…") {
                        Task {
                            await model.chooseAndBake(isCurrent: { isCurrent(completed, owner) }) { output in
                                await bake(completed, owner, output)
                            }
                        }
                    }.disabled(!ready || !model.canChooseExport)
                }
                Button("개인 사본 편집을 포함해 저장…") {
                    Task { await model.chooseAndExport(completed, owner: owner, privateEditor: true, isCurrent: { isCurrent(completed, owner) }) }
                }
                    .disabled(!ready || !model.canChooseExport)
                Text("CC0 작품과 자료로 개인 사본을 편집할 수 있는 로컬 폴더를 만듭니다.").font(.callout).foregroundStyle(.secondary)
            } else { Text("먼저 위에서 공개용 저장본을 준비하세요.").foregroundStyle(.secondary) }
            if model.starting && !model.running && !model.inspectingBudget { ProgressView("정적 전시 파일 저장을 준비하고 있습니다…") }
            if model.running {
                if model.failure == nil { ProgressView("전시 파일을 저장하고 확인하고 있습니다…") }
                Button("파일 저장 중단") { Task { await model.cancelExport() } }
                    .disabled(model.cancellingExport)
            }
            if model.retainsOrdinaryBake {
                if model.baking && !model.cancellingBake { ProgressView("그림자를 베이크하고 있습니다…") }
                if model.cancellingBake { ProgressView("그림자 베이크의 중단을 확인하고 있습니다…") }
                Button("그림자 베이크 중단") { Task { await model.cancelHeldOrdinaryBake() } }
                    .disabled(model.cancellingBake)
            }
            if let receipt = model.ordinaryBakeReceipt {
                Label("그림자를 베이크한 전시 파일 저장 완료", systemImage: "checkmark.circle")
                Text("파일 \(receipt.files)개 · \(ByteCountFormatter.string(fromByteCount: Int64(receipt.bytes), countStyle: .file))")
                Text(receipt.output).textSelection(.enabled)
                if let openBakeViewer, model.canOpenOrdinaryBakeViewer {
                    Button("그림자를 베이크한 전시 열기") { Task { await openBakeViewer() } }
                }
            }
            if let value = model.settledStatus {
                if value.state == "completed", let receipt = value.receipt, value.hasMatchingReceipt(receipt) {
                    if completed?.publication.publicationId != receipt.publicationId { Text("이전에 준비한 전시의 저장 결과입니다.").foregroundStyle(.secondary) }
                    Label(value.privateEditor == true ? "개인 사본 편집을 포함한 전시 파일 저장 완료" : "정적 전시 파일 저장 완료", systemImage: "checkmark.circle")
                    Text("파일 \(receipt.files)개 · \(ByteCountFormatter.string(fromByteCount: Int64(receipt.bytes), countStyle: .file))")
                    Text(receipt.output).textSelection(.enabled)
                    Button("내보낸 전시 열기") { Task { await model.showViewer(value) } }
                        .disabled(!model.canOpenViewer)
                    if model.openingViewer { ProgressView("내보낸 전시 파일을 확인하고 있습니다…") }
                    Button("Finder에서 보기") {
                        guard let current = model.settledStatus, current.jobId == value.jobId,
                              current.receipt == receipt, current.hasMatchingReceipt(receipt) else { return }
                        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: receipt.output)])
                    }
                    if value.privateEditor != true { Text("인터넷 공개 결과는 아래 온라인 공개에서 확인하세요.").foregroundStyle(.secondary) }
                    DisclosureGroup("확인한 저장본") { Text(receipt.publicationId).textSelection(.enabled); Text(receipt.manifestSha256).textSelection(.enabled) }
                } else if !value.running {
                    Text(value.state == "cancelled" ? "파일 저장을 중단했습니다." : "파일 저장을 완료하지 못했습니다.")
                    if let code = value.errorCode { Text(BridgeFailure(code).localizedDescription).foregroundStyle(.secondary) }
                    Text("위 버튼으로 새 폴더에 다시 저장할 수 있습니다.").foregroundStyle(.secondary)
                    DisclosureGroup("오류 상세") { Text(value.errorCode ?? "NATIVE_STATIC_EXPORT_FAILED").textSelection(.enabled); Text(value.output).textSelection(.enabled) }
                }
            }
            if let failure = model.failure { Text(failure.localizedDescription); DisclosureGroup("오류 상세") { Text(failure.code).textSelection(.enabled) } }
            if model.exportStatusUnconfirmed {
                Text("파일 저장 결과가 아직 확인되지 않았습니다.").foregroundStyle(.secondary)
                Button("파일 저장 상태 다시 확인") { Task { await model.recheckExportStatus() } }
                    .disabled(model.readingExportStatus)
            }
            if model.viewerClosePending { Button("전시 닫기 다시 시도") { Task { await model.closeViewer() } } }
            if !model.notice.isEmpty { Text(model.notice).foregroundStyle(.secondary) }
        }
        .sheet(item: $model.viewer) { entry in
            NativeStaticViewerSheet(entry: entry) { Task { await model.closeViewer(id: entry.id) } }
                .onDisappear { Task { await model.closeViewer(id: entry.id) } }
        }
    }
}
