import Foundation

struct PublishedRelease {
    static var repository: String { PublisherProduct.current.repository }
    static var feedPath: String { "repos/\(repository)/releases" + (PublisherProduct.current.preserveLatestTag == nil ? "/latest" : UpdateFeed.listQuery) }
    static var feed: String { "https://api.github.com/" + feedPath }
    static var promotionFlag: String { PublisherProduct.current.preserveLatestTag == nil ? "--latest" : "--latest=false" }
    let version: String
    let tag: String
    let fingerprint: String
    let commit: String
    let tree: String
    let baseline: String
    let page: String
    let archiveSHA256: String?
    let archiveName: String
    var signed = false

    static func latest() throws -> PublishedRelease {
        let product = PublisherProduct.current
        if let protected = product.preserveLatestTag {
            let legacy = try jsonObject(Command.run("gh", ["api", "repos/\(repository)/releases/latest"], quiet: true))
            guard legacy["tag_name"] as? String == protected, legacy["draft"] as? Bool == false,
                  legacy["prerelease"] as? Bool == false else {
                throw PublisherError("The protected legacy release has changed. Check the public Latest tag before publishing.")
            }
        }
        let answer = try Command.attempt("gh", ["api", feedPath], quiet: true, outputLimit: UpdateFeed.metadataLimit)
        if answer.status != 0 {
            let error = (try? jsonObject(answer.output)) ?? [:]
            guard product.preserveLatestTag == nil, product.allowInitialRelease, error["status"] as? String == "404" || error["status"] as? Int == 404 else {
                throw PublisherError("The latest public release could not be verified.")
            }
            let head = try jsonObject(Command.run("gh", ["api", "repos/\(repository)/commits/main"], quiet: true))
            guard let commit = head["sha"] as? String, isObjectID(commit),
                  let tree = ((head["commit"] as? [String: Any])?["tree"] as? [String: Any])?["sha"] as? String, isObjectID(tree) else {
                throw PublisherError("The initial public source baseline could not be verified.")
            }
            return PublishedRelease(version: "0.0.0", tag: "", fingerprint: String(repeating: "0", count: 64), commit: commit,
                tree: tree, baseline: "unreleased:" + commit, page: "https://github.com/\(repository)", archiveSHA256: nil, archiveName: "")
        }
        let release: [String: Any]
        if product.preserveLatestTag != nil {
            let template = URL(fileURLWithPath: product.archiveTemplate).lastPathComponent
            release = try UpdateFeed.stableRelease(answer.output, archiveTemplate: template, repository: repository)
        } else { release = try jsonObject(answer.output) }
        guard let tag = release["tag_name"] as? String, safeIdentifier(tag),
              let id = release["id"] as? Int,
              let page = release["html_url"] as? String,
              release["draft"] as? Bool == false, release["prerelease"] as? Bool == false else {
            throw PublisherError("The latest public release could not be verified.")
        }
        let version = String(tag.hasPrefix("v") ? tag.dropFirst() : Substring(tag))
        _ = try VersionNumber(version)
        let tagged = try jsonObject(Command.run("gh", ["api", "repos/\(repository)/commits/\(tag)"], quiet: true))
        guard let commitSHA = tagged["sha"] as? String, isObjectID(commitSHA),
              let treeSHA = ((tagged["commit"] as? [String: Any])?["tree"] as? [String: Any])?["sha"] as? String,
              isObjectID(treeSHA) else { throw PublisherError("The public release's source commit could not be read.") }
        let tree = try jsonObject(Command.run("gh", ["api", "repos/\(repository)/git/trees/\(treeSHA)?recursive=1"], quiet: true))
        guard tree["truncated"] as? Bool == false, tree["sha"] as? String == treeSHA,
              let entries = tree["tree"] as? [[String: Any]] else { throw PublisherError("The public source listing was incomplete.") }
        var blobs: [String: String] = [:]
        for entry in entries {
            if entry["type"] as? String == "tree", entry["mode"] as? String == "040000" { continue }
            guard let path = entry["path"] as? String, ContentIdentity.included(path) else { continue }
            guard entry["type"] as? String == "blob", ["100644", "100755"].contains(entry["mode"] as? String ?? ""),
                  let sha = entry["sha"] as? String else { throw PublisherError("A public build input was not a regular file.") }
            blobs[path] = sha
        }
        let assets = (release["assets"] as? [[String: Any]] ?? []).map { asset in
            asset.filter { ["id", "name", "size", "digest", "updated_at"].contains($0.key) }
        }
        let baselineData: [String: Any] = ["release": id, "tag": tag, "commit": commitSHA, "tree": treeSHA,
                                         "publishedAt": release["published_at"] ?? "", "assets": assets]
        let baseline = ContentIdentity.sha256(try JSONSerialization.data(withJSONObject: baselineData, options: [.sortedKeys]))
        let releaseAssets = release["assets"] as? [[String: Any]] ?? []
        let archives = releaseAssets.filter { ($0["name"] as? String ?? "").hasPrefix(PublisherProduct.current.name) && ($0["name"] as? String ?? "").hasSuffix(".zip") }
        guard archives.count == 1, let archive = archives.first, (archive["size"] as? Int ?? 0) > 0 else {
            throw PublisherError("The public release must have exactly one complete app archive.")
        }
        let archiveDigest = archive["digest"] as? String
        let fingerprint = try ContentIdentity.fingerprint(blobs)
        var signed = false
        if releaseAssets.contains(where: { $0["name"] as? String == PublisherProduct.current.manifestName }) {
            let manifestBytes = try Command.run("gh", ["release", "download", tag, "--repo", repository,
                                                       "--pattern", PublisherProduct.current.manifestName, "--output", "-"], quiet: true)
            let manifest = try jsonObject(manifestBytes)
            let archiveName = URL(fileURLWithPath: PublisherProduct.current.archive(version)).lastPathComponent
            guard [1, ReleaseSignature.schema].contains(manifest["schema"] as? Int ?? 0), manifest["algorithm"] as? String == ContentIdentity.algorithm,
                  manifest["version"] as? String == version, manifest["fingerprint"] as? String == fingerprint,
                  let digest = manifest["archiveSHA256"] as? String, validFingerprint(digest),
                  archiveDigest == "sha256:\(digest)", archive["name"] as? String == archiveName,
                  manifest["schema"] as? Int == 1 || (manifest["product"] as? String == product.bundleIdentifier
                      && manifest["archiveName"] as? String == archiveName && manifest["archiveBytes"] as? Int == archive["size"] as? Int) else {
                throw PublisherError("The public release manifest, source and app archive do not agree.")
            }
            signed = try verifiedSignature(manifest: manifestBytes, tag: tag, assets: releaseAssets)
        } else {
            guard ["v2.0.0", "v2.1.0", "v2.3.0"].contains(tag) else {
                throw PublisherError("The public release has no content manifest. A match cannot be established.")
            }
        }
        return PublishedRelease(version: version, tag: tag, fingerprint: fingerprint,
                                commit: commitSHA, tree: treeSHA, baseline: baseline, page: page,
                                archiveSHA256: archiveDigest?.hasPrefix("sha256:") == true ? String(archiveDigest!.dropFirst(7)) : nil,
                                archiveName: archive["name"] as! String, signed: signed)
    }

    private static func verifiedSignature(manifest: Data, tag: String, assets: [[String: Any]]) throws -> Bool {
        let product = PublisherProduct.current
        guard assets.contains(where: { $0["name"] as? String == product.signatureName }) else { return false }
        guard let text = product.updateSigningKey, let key = Data(base64Encoded: text) else { return false }
        let signature = try Command.run("gh", ["release", "download", tag, "--repo", repository,
                                               "--pattern", product.signatureName, "--output", "-"], quiet: true)
        guard signature.count <= ReleaseSignature.signatureLimit, ReleaseSignature.isValid(signatureAsset: signature, for: manifest, key: key) else {
            throw PublisherError("The public release's signature does not match this product's publisher key.")
        }
        return true
    }

    func matchesInitialCandidate(preparedBaseline: String, tag candidateTag: String,
                                 commit candidateCommit: String, tree candidateTree: String) throws -> Bool {
        let prefix = "unreleased:"
        guard PublisherProduct.current.allowInitialRelease, tag.isEmpty,
              preparedBaseline.hasPrefix(prefix), isObjectID(String(preparedBaseline.dropFirst(prefix.count))),
              commit == candidateCommit, tree == candidateTree else { return false }
        let tagged = try jsonObject(Command.run("gh", ["api", "repos/\(Self.repository)/commits/\(candidateTag)"], quiet: true))
        return tagged["sha"] as? String == candidateCommit &&
            ((tagged["commit"] as? [String: Any])?["tree"] as? [String: Any])?["sha"] as? String == candidateTree
    }

    var json: [String: Any] {
        ["latestVersion": version, "latestFingerprint": fingerprint, "releaseURL": page, "baseline": baseline]
    }
}

struct VersionNumber: Comparable {
    let parts: [Int]
    init(_ text: String) throws {
        let values = text.split(separator: ".", omittingEmptySubsequences: false)
        guard (2...3).contains(values.count), values.allSatisfy({ !$0.isEmpty && $0.count <= 8 && $0.allSatisfy(\.isNumber) }),
              values.allSatisfy({ Int($0) != nil }) else { throw PublisherError("Version numbers must contain two or three numeric parts.") }
        parts = values.map { Int($0)! } + (values.count == 2 ? [0] : [])
    }
    static func < (left: Self, right: Self) -> Bool { left.parts.lexicographicallyPrecedes(right.parts) }
    var description: String { parts.map(String.init).joined(separator: ".") }
    var nextPatch: String { "\(parts[0]).\(parts[1]).\(parts[2] + 1)" }
}

func sourceStatus(root: URL, running: String) -> [String: Any] {
    do {
        let local = try ContentIdentity.local(root)
        let latest = try PublishedRelease.latest()
        var value = latest.json
        value["runningFingerprint"] = running
        value["sourceMatchesRunning"] = local == running
        value["kind"] = latest.fingerprint == running ? "equal" : (local == running ? "different" : "rebuildRequired")
        if value["kind"] as? String == "different", let next = try? releaseVersion(root: root, latest: latest.version) {
            value["nextVersion"] = next
        }
        if local != running {
            value["message"] = "The source changed after this app was built. Rebuild and try it before preparing a release."
            if PublisherProduct.current.rebuild != nil { value["canRebuild"] = true }
        }
        return value
    } catch {
        return ["kind": "unknown", "message": "The published version could not be checked. No match has been established.",
                "sourceMatchesRunning": (try? ContentIdentity.local(root)) == running]
    }
}

func releaseVersion(root: URL, latest: String) throws -> String {
    try releaseVersion(source: String(contentsOf: root.appendingPathComponent("VERSION"), encoding: .utf8), latest: latest)
}

func releaseVersion(source: String, latest: String) throws -> String {
    let current = try VersionNumber(source.trimmingCharacters(in: .whitespacesAndNewlines))
    let prior = try VersionNumber(latest)
    return current > prior ? current.description : prior.nextPatch
}

func isObjectID(_ value: String) -> Bool { value.count == 40 && value.allSatisfy { $0.isHexDigit && !$0.isUppercase } }
