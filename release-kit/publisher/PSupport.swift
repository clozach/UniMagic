import Foundation
import Darwin

struct PublisherError: Error, CustomStringConvertible {
    let description: String
    let recovery: String?
    init(_ message: String, recovery: String? = nil) { description = message; self.recovery = recovery }
}

private var publisherChildPID: pid_t = 0
private var publisherChildGroup: pid_t = 0
private var publisherStopping: Int32 = 0

private func stopChildren(exitCode: Int32) -> Never {
    publisherStopping = 1
    let group = publisherChildGroup
    if group > 0 {
        killpg(group, SIGTERM)
        var pause = timespec(tv_sec: 0, tv_nsec: 100_000_000)
        for _ in 0..<30 {
            while waitpid(-group, nil, WNOHANG) > 0 {}
            if killpg(group, 0) != 0 && errno == ESRCH { _exit(exitCode) }
            nanosleep(&pause, nil)
        }
        killpg(group, SIGKILL)
    } else if publisherChildPID > 0 {
        kill(publisherChildPID, SIGTERM)
    }
    _exit(exitCode)
}

enum Command {
    static var logPath: URL?
    static func installCancellation() {
        signal(SIGTERM) { _ in stopChildren(exitCode: 143) }
        signal(SIGINT) { _ in stopChildren(exitCode: 130) }
    }

    private static func holdWhileStopping() {
        while publisherStopping != 0 { sleep(60) }
    }

    private static func spawn(_ argv: [String], at root: URL?, output: Int32, errors: Int32?, ownGroup: Bool) throws -> pid_t {
        var attributes: posix_spawnattr_t? = nil
        var actions: posix_spawn_file_actions_t? = nil
        posix_spawnattr_init(&attributes); posix_spawn_file_actions_init(&actions)
        defer { posix_spawnattr_destroy(&attributes); posix_spawn_file_actions_destroy(&actions) }
        var flags = Int32(POSIX_SPAWN_CLOEXEC_DEFAULT | POSIX_SPAWN_SETSIGMASK | POSIX_SPAWN_SETSIGDEF)
        if ownGroup { flags |= Int32(POSIX_SPAWN_SETPGROUP); posix_spawnattr_setpgroup(&attributes, 0) }
        posix_spawnattr_setflags(&attributes, Int16(flags))
        var mask = sigset_t(); sigemptyset(&mask); posix_spawnattr_setsigmask(&attributes, &mask)
        var defaults = sigset_t(); sigemptyset(&defaults)
        for signal in [SIGPIPE, SIGINT, SIGTERM, SIGHUP, SIGQUIT] { sigaddset(&defaults, signal) }
        posix_spawnattr_setsigdefault(&attributes, &defaults)
        posix_spawn_file_actions_addinherit_np(&actions, STDIN_FILENO)
        posix_spawn_file_actions_adddup2(&actions, output, STDOUT_FILENO)
        if let errors { posix_spawn_file_actions_adddup2(&actions, errors, STDERR_FILENO) }
        else { posix_spawn_file_actions_addopen(&actions, STDERR_FILENO, "/dev/null", O_WRONLY, 0) }
        if let root { posix_spawn_file_actions_addchdir(&actions, root.path) }
        let cArguments = argv.map { strdup($0) } + [nil]
        defer { for argument in cArguments { free(argument) } }
        var pid: pid_t = 0
        let result = posix_spawn(&pid, argv[0], &actions, &attributes, cArguments, environ)
        guard result == 0 else { throw PublisherError("\(argv.dropFirst().first ?? argv[0]) could not start (\(String(cString: strerror(result)))).") }
        return pid
    }

    @discardableResult
    static func run(_ executable: String, _ arguments: [String], at root: URL? = nil,
                    quiet: Bool = false) throws -> Data {
        let (status, data) = try attempt(executable, arguments, at: root, quiet: quiet)
        guard status == 0 else {
            let step = arguments.last { $0.hasSuffix(".sh") } ?? URL(fileURLWithPath: executable).lastPathComponent
            let reason = lastFailure.map { " It stopped with: \($0)" } ?? " It left no error message (exit \(status))."
            throw PublisherError("\(step) failed, so no release was made.\(reason)")
        }
        return data
    }

    private static var lastFailure: String?

    /// The line a person needs from a failed step: its last line that reads as an error, else its last line.
    /// A script's final line is often a footer (a runtime's version, a stack frame), which explains nothing.
    static func tellingLine(_ data: Data) -> String? {
        let lines = String(decoding: data, as: UTF8.self).split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty && !$0.contains("setpgid") }
        let marks = ["error", "failed", "must be", "not found", "cannot", "could not", "unbound", "denied", "no such", "missing"]
        let telling = lines.last { line in
            let lower = line.lowercased()
            return !lower.hasPrefix("at ") && !lower.contains("throw new error") && marks.contains { lower.contains($0) }
        } ?? lines.last
        return telling.map {
            var line = String($0.filter { !$0.isASCII || $0.asciiValue! >= 32 })
            for prefix in ["Error: ", "error: "] where line.hasPrefix(prefix) { line.removeFirst(prefix.count) }
            line = String(line.prefix(240))
            return line.last.map { ".!?".contains($0) } == true ? line : line + "."
        }
    }

    static func lastLine(_ data: Data) -> String? {
        let line = String(decoding: data, as: UTF8.self).split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }.last { !$0.isEmpty && !$0.contains("setpgid") }
        return line.map { String($0.filter { !$0.isASCII || $0.asciiValue! >= 32 }.prefix(240)) }
    }

    static var onOutput: (() -> Void)?
    static let outputPollSeconds = 1.0

    static func attempt(_ executable: String, _ arguments: [String], at root: URL? = nil,
                        quiet: Bool = false, outputLimit: Int? = nil) throws -> (status: Int32, output: Data) {
        let output = FileManager.default.temporaryDirectory.appendingPathComponent("clipedge-command-\(UUID().uuidString)")
        FileManager.default.createFile(atPath: output.path, contents: nil, attributes: [.posixPermissions: 0o600])
        let handle = try FileHandle(forWritingTo: output)
        let errors = output.appendingPathExtension("stderr")
        FileManager.default.createFile(atPath: errors.path, contents: nil, attributes: [.posixPermissions: 0o600])
        let errorHandle = try FileHandle(forWritingTo: errors)
        let log = quiet ? nil : logPath.flatMap(appending)
        let readers = [try FileHandle(forReadingFrom: output), try FileHandle(forReadingFrom: errors)]
        defer {
            try? handle.close(); try? errorHandle.close(); try? log?.close()
            for reader in readers { try? reader.close() }
            try? FileManager.default.removeItem(at: output); try? FileManager.default.removeItem(at: errors)
        }
        let exited = DispatchSemaphore(value: 0)
        try? log?.write(contentsOf: Data((executable + " " + arguments.joined(separator: " ") + "\n").utf8))
        holdWhileStopping()
        let ownGroup = isatty(STDIN_FILENO) == 0
        let pid = try spawn(["/usr/bin/env", executable] + arguments, at: root, output: handle.fileDescriptor,
                            errors: quiet ? nil : errorHandle.fileDescriptor, ownGroup: ownGroup)
        publisherChildPID = pid
        publisherChildGroup = ownGroup ? pid : 0
        var waitStatus: Int32 = 0
        Thread.detachNewThread {
            var status: Int32 = 0
            while waitpid(pid, &status, 0) == -1 && errno == EINTR {}
            waitStatus = status
            exited.signal()
        }
        func relay() {
            var grew = false
            for (index, reader) in readers.enumerated() {
                guard let chunk = try? reader.readToEnd(), !chunk.isEmpty else { continue }
                grew = true
                try? log?.write(contentsOf: chunk)
                if index == 1 { FileHandle.standardError.write(chunk) }
            }
            if grew { onOutput?() }
        }
        while exited.wait(timeout: .now() + outputPollSeconds) == .timedOut { relay() }
        holdWhileStopping()
        publisherChildPID = 0
        publisherChildGroup = 0
        let terminationStatus = waitStatus & 0x7f == 0 ? (waitStatus >> 8) & 0xff : waitStatus & 0x7f
        relay()
        if let limit = outputLimit, let size = try output.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > limit {
            throw PublisherError("The public release metadata exceeded the size limit.")
        }
        let data = try Data(contentsOf: output)
        if !quiet {
            let errorData = (try? Data(contentsOf: errors)) ?? Data()
            lastFailure = terminationStatus == 0 ? nil : tellingLine(errorData) ?? tellingLine(data)
        }
        return (terminationStatus, data)
    }

    private static func appending(_ url: URL) -> FileHandle? {
        if !FileManager.default.fileExists(atPath: url.path) { FileManager.default.createFile(atPath: url.path, contents: nil) }
        guard let handle = try? FileHandle(forWritingTo: url) else { return nil }
        _ = try? handle.seekToEnd()
        return handle
    }

    static func text(_ executable: String, _ arguments: [String], at root: URL? = nil, quiet: Bool = false) throws -> String {
        String(decoding: try run(executable, arguments, at: root, quiet: quiet), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func log(_ text: String) { FileHandle.standardError.write(Data((text + "\n").utf8)) }
}

func jsonObject(_ data: Data) throws -> [String: Any] {
    guard let value = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw PublisherError("The reply was not a JSON object.") }
    return value
}

func writeJSON(_ object: [String: Any], to url: URL) throws {
    try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]).write(to: url, options: .atomic)
}

func emit(_ object: [String: Any]) {
    let data = (try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])) ?? Data("{\"kind\":\"error\",\"message\":\"Invalid response.\"}".utf8)
    FileHandle.standardOutput.write(data + Data([10]))
}

func digest(_ url: URL) throws -> String { ContentIdentity.sha256(try Data(contentsOf: url)) }

func safeIdentifier(_ value: String) -> Bool {
    !value.isEmpty && value.count < 120 && value.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "." || $0 == "-" || $0 == "_") }
}

func validFingerprint(_ value: String) -> Bool { value.count == 64 && value.allSatisfy { $0.isHexDigit && !$0.isUppercase } }
