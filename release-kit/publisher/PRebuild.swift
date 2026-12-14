import Foundation

enum Rebuild {
    static func run(root: URL, running: String) throws -> [String: Any] {
        let product = PublisherProduct.current
        guard let spec = product.rebuild else {
            throw PublisherError("\(product.name) cannot rebuild itself. Rebuild and reinstall it from its source folder.")
        }
        let local = try ContentIdentity.local(root)
        guard local != running else { throw PublisherError("This copy already matches its source. Nothing was rebuilt.") }
        let folder = root.appendingPathComponent(".build/publisher")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let log = folder.appendingPathComponent("rebuild.log")
        try Data().write(to: log)
        Command.logPath = log
        Command.log("Rebuilding \(product.name) from its source.")
        try Command.run("/bin/bash", [spec.build], at: root)
        let info = root.appendingPathComponent(spec.app).appendingPathComponent("Contents/Info.plist")
        let plist = NSDictionary(contentsOf: info) as? [String: Any] ?? [:]
        let built = plist[product.infoPrefix + "ContentFingerprint"] as? String
        guard built == local, try ContentIdentity.local(root) == local else {
            throw PublisherError("The rebuilt \(product.name) does not match its source, so nothing was installed. The source may have changed during the build; try again.")
        }
        if let problem = hidesPublisher(plist, product: product) { throw PublisherError(problem) }
        Command.logPath = nil
        let handle = try FileHandle(forWritingTo: log)
        try handle.seekToEnd(); handle.write(Data("Installing and reopening with \(spec.reinstall).\n".utf8)); try handle.close()
        try Command.run("/bin/bash", ["-c", "nohup /bin/bash \"$0\" >>\"$1\" 2>&1 </dev/null & exit 0", spec.reinstall, log.path], at: root)
        return ["kind": "reinstalling", "fingerprint": local, "logPath": log.path]
    }

    static func hidesPublisher(_ info: [String: Any], product: PublisherProduct) -> String? {
        guard info[product.infoPrefix + "PublisherEnabled"] as? Bool != true || info[product.infoPrefix + "UpdateFeed"] != nil else { return nil }
        let reason = info[product.infoPrefix + "PublisherEnabled"] as? Bool == true
            ? "its Info.plist also names a public update feed (\(product.infoPrefix)UpdateFeed)"
            : "its Info.plist does not turn the publisher on (\(product.infoPrefix)PublisherEnabled)"
        return "The rebuilt \(product.name) would hide Publish and Rebuild: \(reason). Nothing was installed. Check \(product.rebuild?.build ?? "the build script")."
    }
}
