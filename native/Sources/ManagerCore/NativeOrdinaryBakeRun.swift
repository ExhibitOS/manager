// SPDX-License-Identifier: Apache-2.0
import Darwin
import Foundation

struct NativeOrdinaryBakeObserverRetirement {
    private enum Phase { case exposed, requested, returned }
    let baseManifestSHA256: String
    private var phase = Phase.exposed

    init(baseManifestSHA256: String) {
        self.baseManifestSHA256 = baseManifestSHA256
    }

    var hasReturned: Bool { phase == .returned }
    var awaitsReturn: Bool { phase == .requested }

    mutating func begin() throws -> Bool {
        switch phase {
        case .returned: return false
        case .requested: throw BridgeFailure("NATIVE_STATIC_STOP_PENDING")
        case .exposed:
            phase = .requested
            return true
        }
    }

    mutating func accept(base: String) throws {
        guard phase == .requested, base == baseManifestSHA256 else { throw BridgeFailure("NATIVE_STATIC_STOP_PENDING") }
        phase = .returned
    }
}

/// One original App owner. The caller retains this object (and therefore the
/// original actor) whenever the operation cannot positively return.
@MainActor
public final class NativeOrdinaryBakeRun {
    public enum Disposition: Sendable {
        case notAllocated
        case cancelled
        case completed(NativeStaticExportReceipt)
    }

    private struct Raster {
        let slot: NativeOrdinaryBakeView.Slot
        let sha256: String
        var data: Data

        var metadata: DocumentValue {
            .object(["quality": .string(slot.quality), "light": .string(slot.light),
                     "width": .integer(Int64(slot.width)), "height": .integer(Int64(slot.height)),
                     "sha256": .string(sha256), "bytes": .integer(Int64(data.count))])
        }
    }

    private enum CaptureReturn: Equatable {
        case observerRetired(base: String)
        case rasterCredit(base: String, index: Int, offset: Int)
        case captureReturned(base: String)

        func accepts(_ reply: NativeOrdinaryBakeWire.CaptureReply) -> Bool {
            switch (self, reply) {
            case (.observerRetired(let base), .observerRetired(let returned)):
                return base == returned
            case (.rasterCredit(let base, let index, let offset), .rasterCredit(let returned, let row, let next, _)):
                return base == returned && index == row && offset == next
            case (.captureReturned(let base), .captureReturned(let returned)):
                return base == returned
            default:
                return false
            }
        }
    }

    private enum ViewerState {
        case idle
        case opening
        case reserved(NativeStaticViewerEntry)
        case closing(NativeStaticViewerEntry)
    }

    private let bridge: NativeBridge
    private let context: Context
    private let document: NativeDocumentState
    private let publication: NativePublication
    private let savedHead: DocumentValue
    private let output: URL
    private let parent: FileHandle
    private let parentIdentity: (device: dev_t, inode: ino_t)
    private let manifest: String
    private let attemptId = UUID()
    private let generation: UUID
    private let lifetime: NativeOrdinaryBakeLifetime
    private let current: @MainActor () -> Bool
    private let viewerSessionIsCurrent: @MainActor () -> Bool

    private var spent = false
    private var working = false
    private var cancellationSpent = false
    private var returned = false
    private var completed = false
    private var verifiedViewerReceipt: NativeOrdinaryBakeWire.CompletedReceipt?
    private var viewerState = ViewerState.idle
    private var viewerWritePermit: NativeOrdinaryBakeLifetime?
    private var jobId: UUID?
    private var originalOffer: NativeOrdinaryBakeWire.ObserverOffer?
    private var observerRetirement: NativeOrdinaryBakeObserverRetirement?
    private var localView: NativeOrdinaryBakeView?
    private var roster: [Raster] = []
    private var rasterCredit: NativeOrdinaryBakeWire.CaptureReply?
    private var pendingCaptureReturn: CaptureReturn?
    private var captureMutationAcknowledgedPending = false
    private var outstandingChunk: (index: Int, offset: Int, end: Int)?

    public init(bridge: NativeBridge, context: Context, runtime: NativeHostStatus, document: NativeDocumentState,
                completed: NativePublicationCompleted, output: URL, cutoff: ContinuousClock.Instant,
                viewerSessionIsCurrent: @escaping @MainActor () -> Bool = { false },
                current: @escaping @MainActor () -> Bool) throws {
        guard runtime.supportsOrdinaryBake,
              let id = runtime.runtime?.jobId, NativeOrdinaryBakeSelector.isCanonicalID(id),
              let generation = UUID(uuidString: id), let manifest = runtime.configuration?.manifestSha256,
              NativeOrdinaryBakeWire.isSHA256(manifest), let draft = document.draft, let etag = document.etag,
              completed.sourceExhibitionId == draft.id, completed.sourceEtag == etag,
              completed.publication.status == "published", current(),
              output.isFileURL, !["", ".", ".."].contains(output.lastPathComponent),
              output.deletingLastPathComponent().resolvingSymlinksInPath().path == output.deletingLastPathComponent().path
        else { throw Self.held }
        let savedHead = try NativeSavedHeadExportComparison.head(
            current: document, protecting: nil, requestId: completed.publishRequestId,
            revisionSHA256: completed.publication.revisionSha256
        )
        let parentPath = output.deletingLastPathComponent().path
        let fd = Darwin.open(parentPath, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else { throw Self.held }
        let parent = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_ino > 0 else { throw Self.held }
        self.bridge = bridge
        self.context = context
        self.document = document
        publication = completed.publication
        self.savedHead = savedHead
        self.output = output
        self.parent = parent
        parentIdentity = (info.st_dev, info.st_ino)
        self.manifest = manifest
        self.generation = generation
        lifetime = NativeOrdinaryBakeLifetime(writeCutoff: cutoff)
        self.current = current
        self.viewerSessionIsCurrent = viewerSessionIsCurrent
    }

    public var holdsOriginalOwner: Bool { spent && !returned }
    public var completedResultIsCurrent: Bool { completed && current() }

    public func invalidate() {
        lifetime.invalidate()
        viewerWritePermit?.invalidate()
    }

    public func revokeViewerWriteIfSessionChanged() {
        guard let viewerWritePermit, !viewerSessionIsCurrent() else { return }
        viewerWritePermit.invalidate()
    }

    public var holdsOriginalViewer: Bool {
        if case .idle = viewerState { return false }
        return true
    }

    public var originalViewerID: String? {
        switch viewerState {
        case .idle, .opening: nil
        case .reserved(let entry), .closing(let entry): entry.id
        }
    }

    public var closableViewerID: String? {
        guard case .reserved(let entry) = viewerState, viewerSessionIsCurrent() else { return nil }
        return entry.id
    }

    public var verifiedViewerIsPresentable: Bool {
        closableViewerID != nil && completedResultIsCurrent
    }

    /// The caller arms this only for the mounted, physically returning Host
    /// Viewer route. Until then no ordinary UI action invokes this method.
    public func openVerifiedViewer(cutoff: ContinuousClock.Instant) async throws -> NativeStaticViewerEntry {
        guard case .idle = viewerState, completedResultIsCurrent, viewerSessionIsCurrent(),
              let receipt = verifiedViewerReceipt, jobId != nil, matchesReturnedRoot(receipt),
              ContinuousClock.now < cutoff else { throw Self.held }
        try Task.checkCancellation()
        viewerState = .opening
        let permit = NativeOrdinaryBakeLifetime(writeCutoff: cutoff)
        viewerWritePermit = permit
        defer { viewerWritePermit = nil }
        guard case .viewerOpened(let entry) = try await bridge.requestOrdinaryBakeViewer(
            context, selector: selector, lifetime: permit, operation: .open
        ) else { throw Self.held }
        // An authenticated ID is retained even if this App can no longer
        // present it. A mute Open leaves .opening and supplies no Close ID.
        viewerState = .reserved(entry)
        guard permit.isCurrent, verifiedViewerIsPresentable, matchesReturnedRoot(receipt),
              entry.revisionSha256 == receipt.export.revisionSha256, !Task.isCancelled else { throw Self.held }
        return entry
    }

    public func closeVerifiedViewer(id: String, localRetirement: @MainActor () async -> Bool,
                                    cutoff: @MainActor () -> ContinuousClock.Instant) async throws {
        guard case .reserved(let entry) = viewerState, entry.id == id else { throw Self.held }
        // Reserve this operation before the local asynchronous retirement.
        // Retiring the exact view can proceed even if remote scope is stale.
        viewerState = .closing(entry)
        guard await localRetirement(), viewerSessionIsCurrent() else { throw Self.held }
        try Task.checkCancellation()
        let deadline = cutoff()
        guard ContinuousClock.now < deadline else { throw Self.held }
        let permit = NativeOrdinaryBakeLifetime(writeCutoff: deadline)
        viewerWritePermit = permit
        defer { viewerWritePermit = nil }
        guard case .viewerClosed = try await bridge.requestOrdinaryBakeViewer(
            context, selector: selector, lifetime: permit, operation: .close(viewerId: entry.id)
        ), viewerSessionIsCurrent() else { throw Self.held }
        viewerState = .idle
    }

    public func perform() async throws -> Disposition {
        guard !spent else { throw Self.held }
        try requireCurrent()
        spent = true
        working = true
        defer { working = false }
        let started = try await bridge.startOrdinaryBake(
            context, selector: selector, lifetime: lifetime, publicationId: publication.publicationId, output: output,
            outputParentIdentity: parentIdentity, savedHead: savedHead
        )
        try requireCurrent()
        switch started {
        case .notAllocated:
            return recordReturn(.notAllocated)
        case .admitted(let status, _) where status.running:
            try matchStatus(status)
            guard let job = UUID(uuidString: status.jobId) else { throw Self.held }
            jobId = job
        default:
            throw Self.held
        }

        let offer = try await awaitOffer()
        originalOffer = offer
        observerRetirement = NativeOrdinaryBakeObserverRetirement(baseManifestSHA256: offer.baseManifestSHA256)
        let local = try await readView(offer: offer)
        let plan = try qualifyPlan(worker: offer, local: local)
        for slot in plan.slots {
            let raster = try await readView(offer: offer, slot: slot)
            guard raster.bytes.count == 4 * slot.width * slot.height else { throw Self.held }
            roster.append(Raster(slot: slot, sha256: raster.digest, data: raster.bytes))
        }

        let base = offer.baseManifestSHA256
        try await retireOriginalObserverIfNeeded()
        let first = try await mutateCapture(
            .settled(baseManifestSHA256: base, source: plan.source, plan: plan.projection, captures: roster.map(\.metadata)),
            expecting: .rasterCredit(base: base, index: 0, offset: 0)
        )
        try await sendRasters(first: first, base: base)
        let result = try await awaitReceipt(offer: offer)
        return recordReturn(.completed(result))
    }

    /// One explicit follow-up after the local view positively returned (or no
    /// view was ever created). A held pipe admits no new request here.
    public func cancelAfterLocalRetirement() async throws -> Disposition {
        guard spent, !returned, !working, localView == nil else { throw Self.held }
        try requireCurrent()
        working = true
        defer { working = false }

        var status = try await readStatus()
        while true {
            switch status {
            case .notAllocated:
                guard jobId == nil, !cancellationSpent else { throw Self.held }
                return recordReturn(.notAllocated)
            case .cancelled(let observed):
                try matchStatus(observed)
                guard jobId != nil, originalOffer == nil || observerRetirement?.hasReturned == true
                else { throw Self.held }
                return recordReturn(.cancelled)
            case .completed(let observed, let receipt):
                guard let originalOffer else { throw Self.held }
                return recordReturn(.completed(try qualifiedReceipt(observed, receipt, offer: originalOffer)))
            case .admitted(let observed, _) where observed.running:
                try matchStatus(observed)
                if jobId == nil { jobId = UUID(uuidString: observed.jobId) }
                guard jobId != nil else { throw Self.held }
                if !cancellationSpent {
                    try await retireOriginalObserverIfNeeded()
                    try requireCurrent()
                    cancellationSpent = true
                    status = try await bridge.cancelOrdinaryBake(context, selector: selector, lifetime: lifetime)
                    try requireCurrent()
                } else {
                    try await Task.sleep(for: .milliseconds(200))
                    status = try await readStatus()
                }
            default:
                throw Self.held
            }
        }
    }

    private func recordReturn(_ disposition: Disposition) -> Disposition {
        for index in roster.indices {
            let count = roster[index].data.count
            roster[index].data.resetBytes(in: 0..<count)
        }
        roster.removeAll()
        originalOffer = nil
        observerRetirement = nil
        if case .completed = disposition { completed = true }
        returned = true
        return disposition
    }

    private var selector: NativeOrdinaryBakeSelector {
        NativeOrdinaryBakeSelector(attemptId: attemptId, runtimeGeneration: generation, jobId: jobId)
    }

    private static var held: BridgeFailure { BridgeFailure("NATIVE_STATIC_STOP_PENDING") }

    private func requireCurrent() throws {
        try Task.checkCancellation()
        try requireOwnedScope()
    }

    private func requireOwnedScope() throws {
        guard current(), lifetime.isCurrent, ContinuousClock.now < lifetime.writeCutoff else {
            lifetime.invalidate()
            throw Self.held
        }
    }

    private func matchStatus(_ status: NativeStaticExportStatus) throws {
        guard status.workspaceId == document.workspaceId, status.tenantId == document.tenantId,
              status.principalId == document.principalId, status.publicationId == publication.publicationId,
              status.revisionSha256 == publication.revisionSha256, status.output == output.path,
              jobId.map({ status.jobId == $0.uuidString.lowercased() }) ?? true else { throw Self.held }
    }

    private func capture(_ operation: NativeOrdinaryBakeWire.Capture) async throws -> NativeOrdinaryBakeWire.CaptureReply {
        try requireCurrent()
        let reply = try await bridge.exchangeOrdinaryBakeCapture(context, selector: selector, lifetime: lifetime,
                                                                 capture: operation)
        // Preserve the fact of a correlated reply even if the user's Cancel
        // stopped the task during its original read. No new send is admitted.
        try requireOwnedScope()
        return reply
    }

    private func mutateCapture(_ operation: NativeOrdinaryBakeWire.Capture,
                               expecting expected: CaptureReturn) async throws -> NativeOrdinaryBakeWire.CaptureReply {
        guard pendingCaptureReturn == nil else { throw Self.held }
        pendingCaptureReturn = expected
        let reply = try await capture(operation)
        return try await joinCaptureReturn(reply, expecting: expected)
    }

    private func joinCaptureReturn(_ original: NativeOrdinaryBakeWire.CaptureReply,
                                   expecting expected: CaptureReturn) async throws -> NativeOrdinaryBakeWire.CaptureReply {
        var reply = original
        while case .pending = reply {
            captureMutationAcknowledgedPending = true
            try await Task.sleep(for: .milliseconds(200))
            reply = try await capture(.offer)
        }
        captureMutationAcknowledgedPending = false
        guard expected.accepts(reply) else { throw Self.held }
        pendingCaptureReturn = nil
        return reply
    }

    private func retireOriginalObserverIfNeeded() async throws {
        guard let offer = originalOffer else { return }
        guard localView == nil, var retirement = observerRetirement,
              retirement.baseManifestSHA256 == offer.baseManifestSHA256 else { throw Self.held }
        let base = offer.baseManifestSHA256
        let expected = CaptureReturn.observerRetired(base: base)
        let reply: NativeOrdinaryBakeWire.CaptureReply
        if retirement.awaitsReturn {
            guard captureMutationAcknowledgedPending, pendingCaptureReturn == expected else { throw Self.held }
            reply = try await joinCaptureReturn(try await capture(.offer), expecting: expected)
        } else {
            guard try retirement.begin() else { return }
            observerRetirement = retirement
            reply = try await mutateCapture(.retireObserver(baseManifestSHA256: base), expecting: expected)
        }
        guard case .observerRetired(let returned) = reply else { throw Self.held }
        try retirement.accept(base: returned)
        observerRetirement = retirement
    }

    private func awaitOffer() async throws -> NativeOrdinaryBakeWire.ObserverOffer {
        while true {
            switch try await capture(.offer) {
            case .pending:
                try await Task.sleep(for: .milliseconds(150))
            case .observe(let offer):
                guard offer.source.publicationId == publication.publicationId,
                      offer.source.revisionSHA256 == publication.revisionSha256 else { throw Self.held }
                return offer
            default:
                throw Self.held
            }
        }
    }

    private func readView(offer: NativeOrdinaryBakeWire.ObserverOffer, slot: NativeOrdinaryBakeView.Slot? = nil)
        async throws -> NativeOrdinaryBakeView.Returned {
        try requireCurrent()
        guard localView == nil else { throw Self.held }
        let view = NativeOrdinaryBakeView(offer: offer, lifetime: lifetime, slot: slot) { [weak self] in
            self?.current() == true
        }
        localView = view
        defer { if view.retired { localView = nil } }
        let proof = try await view.readAndRetire()
        try requireCurrent()
        guard view.retired, localView === view else { throw Self.held }
        return proof
    }

    private func qualifyPlan(worker: NativeOrdinaryBakeWire.ObserverOffer, local: NativeOrdinaryBakeView.Returned)
        throws -> (projection: DocumentValue, source: DocumentValue, slots: [NativeOrdinaryBakeView.Slot]) {
        let raw = try NativeOrdinaryBakeWire.readPlan(local.bytes.base64EncodedString(), bytes: local.bytes.count,
                                                       sha256: local.digest)
        let decoder = JSONDecoder()
        let localPlan = try decoder.decode(DocumentValue.self, from: raw)
        let workerPlan = try decoder.decode(DocumentValue.self, from: worker.plan)
        let projectionKeys = ["baseManifestSha256", "inventory", "inventorySha256", "projectionPolicySha256", "sampling"]
        let fields = try NativeOrdinaryBakeWire.object(localPlan, keys: Set(projectionKeys + ["receiverNormals", "captures"]))
        let projection = DocumentValue.object(fields.filter { projectionKeys.contains($0.key) })
        guard case .object(let workerFields) = workerPlan, projectionKeys.allSatisfy({ workerFields[$0] != nil }),
              projection == .object(workerFields.filter { projectionKeys.contains($0.key) }),
              localPlan["baseManifestSha256"].string == worker.baseManifestSHA256,
              let rows = localPlan["sampling"].items, let captures = localPlan["captures"].items,
              (1...64).contains(rows.count), rows.count == captures.count else { throw Self.held }
        _ = try NativeOrdinaryBakeWire.digest(fields["inventorySha256"])
        _ = try NativeOrdinaryBakeWire.digest(fields["projectionPolicySha256"])
        let source = localPlan["inventory"]["source"]
        guard try NativeOrdinaryBakeWire.Source(source) == worker.source else { throw Self.held }
        let slots = try zip(rows, captures).map { row, capture in
            _ = try NativeOrdinaryBakeWire.object(capture, keys: ["baseManifestSha256", "roles", "artwork", "nonblocking", "depth"])
            let depth = capture["depth"]
            guard let quality = row["quality"].string, ["compact", "detailed"].contains(quality),
                  let light = row["light"].string, (1...200).contains(light.utf16.count),
                  capture["baseManifestSha256"] == localPlan["baseManifestSha256"],
                  depth["source"] == source, depth["quality"].string == quality, depth["spot"]["key"].string == light,
                  let width = row["width"].integer, let height = row["height"].integer,
                  width == (quality == "compact" ? 256 : 512), height == width,
                  depth["limits"]["width"].integer == width, depth["limits"]["height"].integer == height
            else { throw Self.held }
            let bytes = try JSONEncoder().encode(capture)
            guard bytes.count <= NativeOrdinaryBakeWire.planLimit else { throw Self.held }
            return NativeOrdinaryBakeView.Slot(quality: quality, light: light, width: Int(width), height: Int(height),
                                               planJSON: String(decoding: bytes, as: UTF8.self))
        }
        guard Set(slots.map { [$0.quality, $0.light] }).count == slots.count,
              slots.reduce(0, { $0 + 4 * $1.width * $1.height }) <= 100 * 1024 * 1024 else { throw Self.held }
        return (projection, source, slots)
    }

    private func sendRasters(first: NativeOrdinaryBakeWire.CaptureReply, base: String) async throws {
        rasterCredit = first
        for index in roster.indices {
            let count = roster[index].data.count
            var offset = 0
            while offset < count {
                guard outstandingChunk == nil,
                      case .some(.rasterCredit(let replyBase, let replyIndex, let replyOffset, let maxBytes)) = rasterCredit,
                      replyBase == base, replyIndex == index, replyOffset == offset else { throw Self.held }
                let end = offset + min(count - offset, maxBytes)
                let chunk = roster[index].data.subdata(in: offset..<end)
                let expected: CaptureReturn
                if end < count {
                    expected = .rasterCredit(base: base, index: index, offset: end)
                } else if index + 1 < roster.count {
                    expected = .rasterCredit(base: base, index: index + 1, offset: 0)
                } else {
                    expected = .captureReturned(base: base)
                }
                outstandingChunk = (index, offset, end)
                rasterCredit = try await mutateCapture(
                    .rasterChunk(baseManifestSHA256: base, index: index, offset: offset, data: chunk), expecting: expected
                )
                outstandingChunk = nil
                offset = end
            }
        }
        guard case .some(.captureReturned(let replyBase)) = rasterCredit, replyBase == base else { throw Self.held }
    }

    private func readStatus() async throws -> NativeOrdinaryBakeWire.StatusReply {
        try requireCurrent()
        let reply = try await bridge.ordinaryBakeStatus(context, selector: selector, lifetime: lifetime)
        try requireCurrent()
        return reply
    }

    private func awaitReceipt(offer: NativeOrdinaryBakeWire.ObserverOffer) async throws -> NativeStaticExportReceipt {
        while true {
            switch try await readStatus() {
            case .admitted(let status, _) where status.running:
                try matchStatus(status)
                try await Task.sleep(for: .milliseconds(250))
            case .completed(let status, let receipt):
                return try qualifiedReceipt(status, receipt, offer: offer)
            default:
                throw Self.held
            }
        }
    }

    private func qualifiedReceipt(_ status: NativeStaticExportStatus, _ receipt: NativeOrdinaryBakeWire.CompletedReceipt,
                                  offer: NativeOrdinaryBakeWire.ObserverOffer) throws -> NativeStaticExportReceipt {
        try matchStatus(status)
        guard jobId != nil, localView == nil, observerRetirement?.hasReturned == true,
              outstandingChunk == nil, pendingCaptureReturn == nil,
              case .some(.captureReturned(let base)) = rasterCredit, base == offer.baseManifestSHA256,
              originalOffer?.baseManifestSHA256 == base, receipt.runtimeManifestSHA256 == manifest,
              receipt.baseManifestSHA256 == base, receipt.export.manifestSha256 != base,
              receipt.bodySHA256 == offer.source.bodySHA256, receipt.export.indexSha256 == offer.source.indexSHA256,
              matchesReturnedRoot(receipt) else { throw Self.held }
        verifiedViewerReceipt = receipt
        return receipt.export
    }

    private func matchesReturnedRoot(_ receipt: NativeOrdinaryBakeWire.CompletedReceipt) -> Bool {
        let path = output.deletingLastPathComponent().path
        var namedParent = stat()
        guard lstat(path, &namedParent) == 0, namedParent.st_dev == parentIdentity.device,
              namedParent.st_ino == parentIdentity.inode else { return false }
        let name = output.lastPathComponent
        let fd = openat(parent.fileDescriptor, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else { return false }
        defer { Darwin.close(fd) }
        var held = stat(), named = stat()
        return fstat(fd, &held) == 0 && fstatat(parent.fileDescriptor, name, &named, AT_SYMLINK_NOFOLLOW) == 0
            && held.st_dev == named.st_dev && held.st_ino == named.st_ino && named.st_mode & S_IFMT == S_IFDIR
            && UInt64(bitPattern: Int64(held.st_dev)) == receipt.rootDevice && UInt64(held.st_ino) == receipt.rootInode
    }
}
