// SPDX-License-Identifier: Apache-2.0
import Darwin
import Foundation
import ManagerCore

enum LocalAuthoringCLI {
    static func run(_ arguments: [String]) -> Int32 {
        let usage = "Usage: ExhibitOSManager --connected-authoring-cli --pid RUNNING_MANAGER_PID"
        if arguments == ["--help"] {
            print("""
                \(usage)
                Send one JSON line on stdin, then close stdin.
                Commands: read, artwork-placement-move, save.
                The running Manager must already own an authenticated editor.
                """)
            return 0
        }
        guard arguments.count == 2, arguments[0] == "--pid",
              let pid = Int32(arguments[1]), pid > 0, String(pid) == arguments[1] else {
            FileHandle.standardError.write(Data((usage + "\n").utf8))
            return 2
        }
        do {
            var input = NativeAutomationLineReader(descriptor: STDIN_FILENO,
                                                    maximumBytes: LocalAuthoringRequest.maximumBytes + 1)
            guard let line = try input.next(), try input.next() == nil else {
                throw BridgeFailure("AUTOMATION_PROTOCOL_INVALID")
            }
            let reply = try LocalAuthoringClient.send(json: Data(line.dropLast()), serverPID: pid)
            let value = try JSONDecoder().decode(DocumentValue.self, from: reply)
            try FileHandle.standardOutput.write(contentsOf: reply + Data([10]))
            return value["ok"] == .bool(true) ? 0 : 1
        } catch let error as BridgeFailure {
            FileHandle.standardError.write(Data((error.code + "\n").utf8))
        } catch {
            FileHandle.standardError.write(Data("AUTOMATION_CONNECTION_UNAVAILABLE\n".utf8))
        }
        return 1
    }
}
