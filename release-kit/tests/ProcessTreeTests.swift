import Foundation
import Darwin

@main enum ProcessTreeTests {
    static var checks = 0
    static let appKillGraceSeconds = 5.0
    static func check(_ condition: Bool, _ name: String) { precondition(condition, name); checks += 1; print("PASS \(name)") }

    static let tree = """
    [[ $2 == stubborn ]] && trap '' TERM
    /bin/sleep 300 &
    echo $! > "$1/grandchild.tmp"; mv "$1/grandchild.tmp" "$1/grandchild"
    echo $$ > "$1/child.tmp"; mv "$1/child.tmp" "$1/child"
    wait
    """

    static func main() throws {
        setvbuf(stdout, nil, _IOLBF, 0)
        let arguments = Array(CommandLine.arguments.dropFirst())
        if arguments.first == "helper" {
            Command.installCancellation()
            _ = try? Command.run("/bin/bash", ["-c", tree, "tree", arguments[1], arguments[2]])
            exit(0)
        }
        for kind in ["plain", "stubborn"] { try stop(kind) }
        print("Process tree tests passed: \(checks) assertions")
    }

    static func gone(_ pid: pid_t) -> Bool { kill(pid, 0) != 0 && errno == ESRCH }

    static func stop(_ kind: String) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("process-tree-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let helper = Process()
        helper.executableURL = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
        helper.arguments = ["helper", folder.path, kind]
        helper.standardInput = FileHandle.nullDevice
        try helper.run()
        let pidFile = { (name: String) -> pid_t? in
            (try? String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8)).flatMap { pid_t($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
        }
        var child: pid_t?, grandchild: pid_t?
        for _ in 0..<100 where child == nil || grandchild == nil {
            usleep(50_000); child = pidFile("child"); grandchild = pidFile("grandchild")
        }
        guard let child, let grandchild else { helper.terminate(); fatalError("\(kind): the helper's tree did not start") }
        check(!gone(child) && !gone(grandchild), "\(kind): the helper runs a child that runs a grandchild")
        let stopped = Date()
        helper.terminate()
        helper.waitUntilExit()
        for _ in 0..<100 where !(gone(child) && gone(grandchild)) { usleep(100_000) }
        let ended = gone(child) && gone(grandchild)
        if !ended { kill(child, SIGKILL); kill(grandchild, SIGKILL) }
        check(ended, "\(kind): stopping the helper stops its child and its grandchild")
        check(helper.terminationStatus == 143, "\(kind): the stopped helper exits 143 (exit \(helper.terminationStatus))")
        check(Date().timeIntervalSince(stopped) < appKillGraceSeconds,
              "\(kind): the tree is gone before the app's own kill grace ends")
    }
}
