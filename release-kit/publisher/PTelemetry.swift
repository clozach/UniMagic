import Foundation
import Darwin

enum Telemetry {
    struct Step { let id: String; let label: String; let seconds: Double }

    static let plans: [String: [Step]] = [
        "prepare": [
            Step(id: "release-status", label: "Checking the latest public release", seconds: 3),
            Step(id: "freeze", label: "Freezing the source", seconds: 2),
            Step(id: "public-source", label: "Comparing with the public source", seconds: 6),
            Step(id: "test-core", label: "Running the regression checks", seconds: 150),
            Step(id: "test-install", label: "Checking a fresh install", seconds: 20),
            Step(id: "test-update", label: "Checking an update from the last release", seconds: 30),
            Step(id: "build", label: "Building the signed universal app", seconds: 65),
            Step(id: "verify-app", label: "Verifying the built app", seconds: 6),
            Step(id: "prior-signer", label: "Checking the signature matches the last release", seconds: 6),
            Step(id: "receipt", label: "Writing the release receipt", seconds: 1),
        ],
        "publish": [
            Step(id: "verify-candidate", label: "Verifying the approved candidate", seconds: 3),
            Step(id: "release-status", label: "Checking the latest public release", seconds: 3),
            Step(id: "sign", label: "Waiting for your approval to sign the release", seconds: 20),
            Step(id: "clone", label: "Downloading the public source", seconds: 4),
            Step(id: "stage", label: "Staging the new source", seconds: 3),
            Step(id: "push", label: "Pushing the source and tag", seconds: 5),
            Step(id: "upload", label: "Uploading the app", seconds: 20),
            Step(id: "release", label: "Releasing it as the latest version", seconds: 4),
            Step(id: "confirm", label: "Confirming the public release", seconds: 4),
        ],
    ]

    static func plan(_ name: String) -> [Step]? {
        plans[name]?.filter { $0.id != "sign" || PublisherProduct.current.signsReleases }
    }

    private static var command = ""
    private static var steps: [Step] = []
    private static var expected: [Double] = []
    private static var current: (index: Int, started: Date)?
    private static var descriptor: Int32 = -1
    private static var history: URL?
    private static var lastLine: Data?
    private static var lastWrite = Date.distantPast
    static var heartbeatSeconds = PublishLimits.heartbeatSeconds

    static func start(_ name: String, progressFile: String?, root: URL) {
        guard let plan = plan(name) else { return }
        command = name; steps = plan
        history = root.appendingPathComponent(".build/publisher/telemetry.json")
        let learned = (history.flatMap { try? jsonObject(Data(contentsOf: $0)) }?["durations"] as? [String: Any]) ?? [:]
        expected = plan.map { step in
            let samples = (learned["\(name)/\(step.id)"] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.doubleValue }
                .filter { $0.isFinite && (0...PublishLimits.ceilingSeconds).contains($0) }.suffix(5).sorted()
            guard !samples.isEmpty else { return step.seconds }
            let middle = samples.count / 2
            return samples.count % 2 == 1 ? samples[middle] : (samples[middle - 1] + samples[middle]) / 2
        }
        if let path = progressFile, valid(path) {
            let fd = open(path, O_WRONLY | O_APPEND | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
            var info = stat()
            if fd >= 0, fstat(fd, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG { descriptor = fd }
            else if fd >= 0 { close(fd) }
        }
        Command.onOutput = { heartbeat() }
        enter(0)
    }

    static func heartbeat(at now: Date = Date()) {
        guard current != nil, let line = lastLine, now.timeIntervalSince(lastWrite) >= heartbeatSeconds else { return }
        append(line, at: now)
    }

    static func begin(_ id: String) {
        guard let index = steps.firstIndex(where: { $0.id == id }), index > (current?.index ?? -1) else { return }
        complete()
        enter(index)
    }

    static func finish() {
        guard !steps.isEmpty else { return }
        complete()
        write(step: "done", label: "Done", index: steps.count, start: 1, end: 1, seconds: 0)
        if descriptor >= 0 { close(descriptor); descriptor = -1 }
        Command.onOutput = nil
        lastLine = nil
        steps = []
    }

    static func valid(_ path: String) -> Bool {
        path.hasPrefix("/") && path.utf8.count < 1024 && !path.contains("\0") &&
            !path.split(separator: "/", omittingEmptySubsequences: false).contains("..")
    }

    private static func enter(_ index: Int) {
        guard steps.indices.contains(index) else { return }
        current = (index, Date())
        let weights = expected.map { max($0, 0) }
        let total = weights.reduce(0, +)
        let share = { (count: Int) in total > 0 ? weights.prefix(count).reduce(0, +) / total : Double(count) / Double(weights.count) }
        write(step: steps[index].id, label: steps[index].label, index: index, start: share(index), end: share(index + 1), seconds: expected[index])
    }

    private static func complete() {
        guard let step = current, let history else { return }
        current = nil
        let seconds = Date().timeIntervalSince(step.started)
        guard seconds.isFinite, (0...PublishLimits.ceilingSeconds).contains(seconds) else { return }
        var store = (try? jsonObject(Data(contentsOf: history))) ?? [:]
        var durations = store["durations"] as? [String: Any] ?? [:]
        let key = "\(command)/\(steps[step.index].id)"
        durations[key] = Array(((durations[key] as? [Any] ?? []) + [decimal(rounded(seconds, 100))]).suffix(5))
        store["schema"] = 1; store["durations"] = durations
        try? FileManager.default.createDirectory(at: history.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? writeJSON(store, to: history)
    }

    private static func write(step: String, label: String, index: Int, start: Double, end: Double, seconds: Double) {
        guard descriptor >= 0 else { return }
        let first = min(max(rounded(start, 10_000), 0), 1)
        let object: [String: Any] = ["schema": 1, "command": command, "step": step, "label": label, "index": index,
                                     "count": steps.count, "start": decimal(first), "end": decimal(max(min(rounded(end, 10_000), 1), first)),
                                     "expectedSeconds": decimal(min(max(rounded(seconds, 100), 0), PublishLimits.ceilingSeconds))]
        guard var line = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]), line.count < 1024 else { return }
        line.append(10)
        lastLine = line
        append(line, at: Date())
    }

    private static func append(_ line: Data, at now: Date) {
        guard descriptor >= 0 else { return }
        lastWrite = now
        _ = line.withUnsafeBytes { Darwin.write(descriptor, $0.baseAddress, $0.count) }
    }

    private static func rounded(_ value: Double, _ scale: Double) -> Double { (value * scale).rounded() / scale }

    private static func decimal(_ value: Double) -> NSNumber { NSDecimalNumber(string: "\(value)") }
}
