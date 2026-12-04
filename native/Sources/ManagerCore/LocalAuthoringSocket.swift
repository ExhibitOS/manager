// SPDX-License-Identifier: Apache-2.0
import Darwin
import Dispatch
import Foundation

/// One authenticated local connection per request. The client never owns an editor or Helper.
public enum LocalAuthoringClient {
    public static func endpoint(serverPID: Int32) throws -> String {
        try LocalAuthoringSocket.path(pid: serverPID)
    }

    public static func send(json: Data, serverPID: Int32) throws -> Data {
        let request = try LocalAuthoringRequest(json: json)
        let path = try endpoint(serverPID: serverPID)
        let identity = try LocalAuthoringSocket.identity(at: path)
        let fd = try LocalAuthoringSocket.openSocket()
        defer { Darwin.close(fd) }
        let deadline = LocalAuthoringSocket.deadline(seconds: 5)
        try LocalAuthoringSocket.address(path) { address, size in
            if Darwin.connect(fd, address, size) != 0 {
                guard errno == EINPROGRESS else { throw LocalAuthoringSocket.unavailable }
                try LocalAuthoringSocket.wait(fd, event: Int16(POLLOUT), until: deadline)
                var error: Int32 = 0
                var count = socklen_t(MemoryLayout<Int32>.size)
                guard getsockopt(fd, SOL_SOCKET, SO_ERROR, &error, &count) == 0, error == 0 else {
                    throw LocalAuthoringSocket.unavailable
                }
            }
        }
        try LocalAuthoringSocket.checkPeer(fd, serverPID: serverPID)
        guard try LocalAuthoringSocket.identity(at: path) == identity else {
            throw LocalAuthoringSocket.unavailable
        }
        try LocalAuthoringSocket.writeLine(json, fd: fd, until: deadline)
        guard Darwin.shutdown(fd, SHUT_WR) == 0 else { throw LocalAuthoringSocket.unavailable }
        let reply = try LocalAuthoringSocket.readLine(fd, maximum: LocalAuthoringReply.maximumBytes,
                                                      until: LocalAuthoringSocket.deadline(seconds: 120))
        try LocalAuthoringReply.validate(reply, requestId: request.requestId)
        return reply
    }
}

public final class LocalAuthoringListener: Sendable {
    public typealias Handler = @MainActor @Sendable (LocalAuthoringRequest) async -> LocalAuthoringReply
    private let worker: Worker

    public static func start(handler: @escaping Handler) throws -> LocalAuthoringListener {
        try LocalAuthoringListener(handler: handler)
    }

    private init(handler: @escaping Handler) throws {
        worker = try Worker(handler: handler)
        worker.start()
    }

    /// Stops admitting new requests. A dispatched editor operation owns its own completion.
    public func stop() { worker.stop() }

    /// The callback also waits for the admitted handler's connection to return.
    public func stop(onRetired: @escaping @Sendable (Bool) -> Void) {
        worker.stop(onRetired: onRetired)
    }

    deinit { worker.stop() }

    // Only the queue changes accepting and active. The callback runs on the app's main actor.
    private final class Worker: @unchecked Sendable {
        private let queue = DispatchQueue(label: "org.exhibitos.manager.connected-authoring")
        private let fd: Int32
        private let path: String
        private let identity: LocalAuthoringSocket.Identity
        private let source: any DispatchSourceRead
        private let handler: Handler
        private let retirement = Retirement()
        private var accepting = true
        private var active = false

        init(handler: @escaping Handler) throws {
            self.handler = handler
            path = try LocalAuthoringSocket.path(pid: getpid())
            let socket = try LocalAuthoringSocket.openSocket()
            var boundIdentity: LocalAuthoringSocket.Identity?
            do {
                try LocalAuthoringSocket.address(path) { address, size in
                    guard Darwin.bind(socket, address, size) == 0 else {
                        throw LocalAuthoringSocket.unavailable
                    }
                }
                let identity = try LocalAuthoringSocket.identity(at: path, requirePrivate: false)
                boundIdentity = identity
                guard chmod(path, 0o600) == 0,
                      try LocalAuthoringSocket.identity(at: path) == identity,
                      Darwin.listen(socket, 4) == 0 else { throw LocalAuthoringSocket.unavailable }
                self.identity = identity
            } catch {
                Darwin.close(socket)
                if let boundIdentity { LocalAuthoringSocket.unlink(path, matching: boundIdentity) }
                throw error
            }
            fd = socket
            source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: queue)
        }

        func start() {
            source.setEventHandler { [weak self] in self?.accept() }
            source.setCancelHandler { [fd, path, identity, retirement] in
                let closed = Darwin.close(fd) == 0
                let absent = LocalAuthoringSocket.unlink(path, matching: identity)
                retirement.endpointDidReturn(closed && absent)
            }
            source.resume()
        }

        func stop(onRetired: (@Sendable (Bool) -> Void)? = nil) {
            queue.async { [self] in
                if let onRetired { retirement.observe(onRetired) }
                guard accepting else { return }
                accepting = false
                if active { source.resume() }
                source.cancel()
            }
        }

        private func accept() {
            guard accepting, !active else { return }
            let peer = Darwin.accept(fd, nil, nil)
            guard peer >= 0 else { return }
            do {
                try LocalAuthoringSocket.configure(peer)
                try LocalAuthoringSocket.checkPeer(peer)
                guard try LocalAuthoringSocket.identity(at: path) == identity else {
                    throw LocalAuthoringSocket.unavailable
                }
                active = true
                retirement.requestDidStart()
                source.suspend()
            } catch {
                Darwin.close(peer)
                return
            }

            // Serialize admission; never overlap writes just because a client disconnected.
            let request: LocalAuthoringRequest
            do {
                let data = try LocalAuthoringSocket.readLine(
                    peer, maximum: LocalAuthoringRequest.maximumBytes, until: LocalAuthoringSocket.deadline(seconds: 5)
                )
                request = try LocalAuthoringRequest(json: data)
            } catch let error as BridgeFailure {
                finish(peer, .failure(requestId: nil, code: error.code))
                return
            } catch {
                finish(peer, .failure(requestId: nil, code: "AUTOMATION_PROTOCOL_INVALID"))
                return
            }

            Task { @MainActor [self] in
                let reply = await handler(request)
                queue.async { [self] in finish(peer, reply) }
            }
        }

        private func finish(_ peer: Int32, _ reply: LocalAuthoringReply) {
            defer {
                let closed = Darwin.close(peer) == 0
                active = false
                retirement.requestDidReturn(closed)
                if accepting { source.resume() }
            }
            guard accepting, (try? LocalAuthoringSocket.checkPeer(peer)) != nil else { return }
            let data = try? reply.json()
            let output: Data?
            if let data, data.count <= LocalAuthoringReply.maximumBytes {
                output = data
            } else {
                output = try? LocalAuthoringReply.failure(
                    requestId: reply.requestId, code: "AUTOMATION_RESPONSE_TOO_LARGE"
                ).json()
            }
            if let output {
                try? LocalAuthoringSocket.writeLine(output, fd: peer, until: LocalAuthoringSocket.deadline(seconds: 5))
            }
        }
    }
}


// All accesses take place on the listener's queue. The cancellation handler
// retains this state independently of the listener owner.
private final class Retirement: @unchecked Sendable {
    private var endpointReturned: Bool?
    private var active = false
    private var requestsReturned = true
    private var callbacks: [@Sendable (Bool) -> Void] = []

    func observe(_ callback: @escaping @Sendable (Bool) -> Void) {
        callbacks.append(callback)
        notifyIfReturned()
    }

    func requestDidStart() { active = true }

    func requestDidReturn(_ closed: Bool) {
        active = false
        requestsReturned = requestsReturned && closed
        notifyIfReturned()
    }

    func endpointDidReturn(_ closed: Bool) {
        endpointReturned = closed
        notifyIfReturned()
    }

    private func notifyIfReturned() {
        guard !active, let endpointReturned else { return }
        let ready = callbacks
        callbacks.removeAll()
        for callback in ready { callback(endpointReturned && requestsReturned) }
    }
}

private enum LocalAuthoringSocket {
    struct Identity: Equatable {
        let device: dev_t
        let inode: ino_t
    }

    static var unavailable: BridgeFailure { BridgeFailure("AUTOMATION_CONNECTION_UNAVAILABLE") }

    static func path(pid: Int32) throws -> String {
        let count = confstr(_CS_DARWIN_USER_TEMP_DIR, nil, 0)
        guard pid > 0, geteuid() != 0, count > 1, count <= Int(PATH_MAX) else { throw unavailable }
        var storage = [CChar](repeating: 0, count: count)
        guard confstr(_CS_DARWIN_USER_TEMP_DIR, &storage, storage.count) == count,
              let name = String(bytes: storage.dropLast().map { UInt8(bitPattern: $0) }, encoding: .utf8) else {
            throw unavailable
        }
        let directory = URL(fileURLWithPath: name, isDirectory: true).resolvingSymlinksInPath().path
        var info = stat()
        guard lstat(directory, &info) == 0, info.st_uid == geteuid(),
              info.st_mode & S_IFMT == S_IFDIR, info.st_mode & 0o7777 == 0o700 else { throw unavailable }
        let path = directory + "/exhibitos-authoring-\(pid).sock"
        guard path.utf8.count < MemoryLayout.size(ofValue: sockaddr_un().sun_path) else { throw unavailable }
        return path
    }

    static func identity(at path: String, requirePrivate: Bool = true) throws -> Identity {
        var info = stat()
        guard lstat(path, &info) == 0, info.st_uid == geteuid(), info.st_nlink == 1,
              info.st_mode & S_IFMT == S_IFSOCK,
              !requirePrivate || info.st_mode & 0o7777 == 0o600 else { throw unavailable }
        return Identity(device: info.st_dev, inode: info.st_ino)
    }

    @discardableResult
    static func unlink(_ path: String, matching expected: Identity) -> Bool {
        if (try? identity(at: path, requirePrivate: false)) == expected, Darwin.unlink(path) != 0 { return false }
        var info = stat()
        return lstat(path, &info) == -1 && errno == ENOENT
    }

    static func address<T>(_ path: String, _ body: (UnsafePointer<sockaddr>, socklen_t) throws -> T) throws -> T {
        var address = sockaddr_un()
        address.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
        address.sun_family = sa_family_t(AF_UNIX)
        let bytes = Array(path.utf8CString)
        guard bytes.count <= MemoryLayout.size(ofValue: address.sun_path) else { throw unavailable }
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: bytes.map { UInt8(bitPattern: $0) }) }
        return try withUnsafePointer(to: &address) {
            try $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                try body($0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
    }

    static func openSocket() throws -> Int32 {
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw unavailable }
        do {
            try configure(fd)
            return fd
        } catch {
            Darwin.close(fd)
            throw error
        }
    }

    static func configure(_ fd: Int32) throws {
        var one: Int32 = 1
        guard fcntl(fd, F_SETFD, FD_CLOEXEC) == 0, fcntl(fd, F_SETFL, O_NONBLOCK) == 0,
              setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, socklen_t(MemoryLayout<Int32>.size)) == 0 else {
            throw unavailable
        }
    }

    static func checkPeer(_ fd: Int32, serverPID: Int32? = nil) throws {
        var uid: uid_t = 0
        var gid: gid_t = 0
        guard getpeereid(fd, &uid, &gid) == 0, uid != 0, uid == geteuid() else { throw unavailable }
        if let serverPID {
            var pid: pid_t = 0
            var count = socklen_t(MemoryLayout<pid_t>.size)
            guard getsockopt(fd, SOL_LOCAL, LOCAL_PEERPID, &pid, &count) == 0,
                  count == socklen_t(MemoryLayout<pid_t>.size), pid == serverPID else { throw unavailable }
        }
    }

    static func deadline(seconds: UInt64) -> UInt64 { DispatchTime.now().uptimeNanoseconds + seconds * 1_000_000_000 }

    static func wait(_ fd: Int32, event: Int16, until cutoff: UInt64) throws {
        while true {
            let now = DispatchTime.now().uptimeNanoseconds
            guard now < cutoff else { throw BridgeFailure("AUTOMATION_CONNECTION_TIMEOUT") }
            let duration = (cutoff - now + 999_999) / 1_000_000
            var descriptor = pollfd(fd: fd, events: event, revents: 0)
            let count = poll(&descriptor, 1, Int32(clamping: duration))
            if count < 0 && errno == EINTR { continue }
            if count == 0 { continue }
            let ready = descriptor.revents & event != 0
            let eof = event == Int16(POLLIN) && descriptor.revents & Int16(POLLHUP) != 0
            guard count == 1, descriptor.revents & Int16(POLLERR | POLLNVAL) == 0, ready || eof else {
                throw unavailable
            }
            try before(cutoff)
            return
        }
    }

    private static func before(_ cutoff: UInt64) throws {
        guard DispatchTime.now().uptimeNanoseconds < cutoff else {
            throw BridgeFailure("AUTOMATION_CONNECTION_TIMEOUT")
        }
    }

    // A sender closes its write side after the LF. Reject concatenated frames or truncated input.
    static func readLine(_ fd: Int32, maximum: Int, until cutoff: UInt64) throws -> Data {
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        var finished = false
        while true {
            try wait(fd, event: Int16(POLLIN), until: cutoff)
            let size = min(buffer.count, maximum + 2 - data.count)
            let count = try buffer.withUnsafeMutableBytes {
                try before(cutoff)
                return Darwin.recv(fd, $0.baseAddress, size, 0)
            }
            if count < 0 && (errno == EINTR || errno == EAGAIN) { continue }
            guard count >= 0 else { throw unavailable }
            if count == 0 {
                guard finished else { throw BridgeFailure("AUTOMATION_PROTOCOL_INVALID") }
                return data
            }
            if finished { throw BridgeFailure("AUTOMATION_PROTOCOL_INVALID") }
            let read = buffer.prefix(count)
            if let newline = read.firstIndex(of: 10) {
                guard newline == count - 1 else { throw BridgeFailure("AUTOMATION_PROTOCOL_INVALID") }
                data.append(contentsOf: read.prefix(newline))
                finished = true
            } else {
                data.append(contentsOf: read)
            }
            guard data.count <= maximum else { throw BridgeFailure("AUTOMATION_PROTOCOL_INVALID") }
        }
    }

    static func writeLine(_ json: Data, fd: Int32, until cutoff: UInt64) throws {
        guard !json.contains(10) else { throw BridgeFailure("AUTOMATION_PROTOCOL_INVALID") }
        var line = json
        line.append(10)
        try line.withUnsafeBytes { bytes in
            var offset = 0
            while offset < bytes.count {
                try wait(fd, event: Int16(POLLOUT), until: cutoff)
                try before(cutoff)
                let count = Darwin.send(fd, bytes.baseAddress?.advanced(by: offset), bytes.count - offset, 0)
                if count < 0 && (errno == EINTR || errno == EAGAIN) { continue }
                guard count > 0 else { throw unavailable }
                offset += count
            }
        }
    }
}
