import Foundation
import CryptoKit

@main enum SignatureTests {
    static var assertions = 0
    static func check(_ condition: Bool, _ name: String) {
        assertions += 1
        guard condition else { fatalError("FAIL: \(name)") }
    }

    static let product = "ClipEdge"
    static let bundleIdentifier = "local.codex.ClipEdge"
    static let bundleName = "ClipEdge.app"
    static let digest = String(repeating: "d", count: 64)

    struct Fixture {
        let root: URL
        let key = Curve25519.Signing.PrivateKey()
        var publicKey: Data { key.publicKey.rawRepresentation }
        var trust: ReleaseTrust { ReleaseTrust(key: .key(publicKey), bundleIdentifier: bundleIdentifier) }
    }

    static func main() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("release-signature-tests-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let fixture = Fixture(root: root)
        let zip = try archive(named: "a", in: root, marker: "first")
        let other = try archive(named: "b", in: root, marker: "second, a different build")
        keys(fixture)
        try await signedReleases(fixture, zip: zip)
        try await refusals(fixture, zip: zip)
        try await downloads(fixture, zip: zip, other: other)
        assetSelection()
        try persistence()
        print("Release signature tests passed: \(assertions) assertions")
    }

    static func keys(_ fixture: Fixture) {
        check(PublisherKey.parse(nil) == .absent, "no embedded key means the copy works as before")
        check(PublisherKey.parse(fixture.publicKey.base64EncodedString()) == .key(fixture.publicKey), "a 32-byte key in base64 is read")
        for bad: Any in ["", "not base64!", Data(count: 31).base64EncodedString(), Data(count: 33).base64EncodedString(), 42, true] {
            check(PublisherKey.parse(bad) == .damaged, "a present but malformed key is damaged: \(bad)")
        }
    }

    static func archive(named name: String, in root: URL, marker: String) throws -> Data {
        let folder = root.appendingPathComponent("build-\(name)")
        let contents = folder.appendingPathComponent("\(bundleName)/Contents")
        try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
        try Data(marker.utf8).write(to: contents.appendingPathComponent("Info.plist"))
        let output = root.appendingPathComponent("\(name).zip")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        process.arguments = ["-c", "-k", "--keepParent", folder.appendingPathComponent(bundleName).path, output.path]
        try process.run(); process.waitUntilExit()
        precondition(process.terminationStatus == 0, "ditto made the fixture archive")
        return try Data(contentsOf: output)
    }

    static func manifest(version: String = "2.1.0", product: String = bundleIdentifier, archiveName: String = "ClipEdge-2.1.0-macOS-universal.zip",
                         bytes: Int, sha: String) throws -> Data {
        let object: [String: Any] = ["schema": ReleaseSignature.schema, "algorithm": "clipedge-content-v1", "product": product, "version": version,
                                     "archiveName": archiveName, "archiveBytes": bytes, "fingerprint": digest,
                                     "archiveSHA256": sha, "sourceDigest": digest]
        return try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
    }

    static func sign(_ data: Data, with key: Curve25519.Signing.PrivateKey) throws -> Data {
        Data((try key.signature(for: data).base64EncodedString() + "\n").utf8)
    }

    struct Release {
        var tag = "v2.1.0"
        var archive: Data
        var archiveSize: Int? = nil
        var manifest: Data?
        var signature: Data?
        var signatureFirst = false
    }

    static func publish(_ release: Release, in root: URL) throws -> URL {
        let folder = root.appendingPathComponent("feed-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let zipName = "ClipEdge-2.1.0-macOS-universal.zip"
        try release.archive.write(to: folder.appendingPathComponent(zipName))
        var assets: [[String: Any]] = [["name": zipName, "size": release.archiveSize ?? release.archive.count,
                                        "browser_download_url": folder.appendingPathComponent(zipName).absoluteString]]
        for (name, data) in [(ReleaseSignature.manifestName(product), release.manifest), (ReleaseSignature.signatureName(product), release.signature)] {
            guard let data else { continue }
            try data.write(to: folder.appendingPathComponent(name))
            let asset: [String: Any] = ["name": name, "size": data.count, "browser_download_url": folder.appendingPathComponent(name).absoluteString]
            if release.signatureFirst { assets.insert(asset, at: 0) } else { assets.append(asset) }
        }
        let feed = folder.appendingPathComponent("latest.json")
        try JSONSerialization.data(withJSONObject: ["tag_name": release.tag, "html_url": "https://github.com/clozach/ClipEdge/releases/tag/\(release.tag)",
                                                    "assets": assets]).write(to: feed)
        return feed
    }

    static func fetch(_ release: Release, _ fixture: Fixture, trust: ReleaseTrust? = nil, running: String = "2.0") async -> Result<UpdateRelease, UpdateFailure> {
        do {
            let feed = try publish(release, in: fixture.root)
            return .success(try await UpdateFetcher.release(feed: feed, runningVersion: running, session: .shared,
                                                            productName: product, trust: trust ?? fixture.trust))
        } catch { return .failure(error as? UpdateFailure ?? .offline("\(error)")) }
    }

    static func signed(_ fixture: Fixture, zip: Data, version: String = "2.1.0", product: String = bundleIdentifier,
                       archiveName: String = "ClipEdge-2.1.0-macOS-universal.zip", by key: Curve25519.Signing.PrivateKey? = nil) throws -> Release {
        let described = try manifest(version: version, product: product, archiveName: archiveName, bytes: zip.count, sha: ReleaseSignature.sha256(zip))
        return Release(archive: zip, manifest: described, signature: try sign(described, with: key ?? fixture.key))
    }

    static func signedReleases(_ fixture: Fixture, zip: Data) async throws {
        let release = try signed(fixture, zip: zip)
        guard case .success(let found) = await fetch(release, fixture) else { fatalError("FAIL: a signed release is accepted") }
        check(found.signed == SignedRelease(archiveBytes: zip.count, archiveSHA256: ReleaseSignature.sha256(zip), sourceDigest: digest),
              "a signed release carries its signed size, archive SHA-256 and source digest")
        var first = release; first.signatureFirst = true
        guard case .success(let reordered) = await fetch(first, fixture) else { fatalError("FAIL: asset order does not matter") }
        check(reordered.archiveName == "ClipEdge-2.1.0-macOS-universal.zip", "the archive is still the zip when the signature is listed first")

        let unsigned = Release(archive: zip, manifest: nil, signature: nil)
        guard case .success(let plain) = await fetch(unsigned, fixture, trust: .unkeyed) else { fatalError("FAIL: an unkeyed copy accepts an unsigned release") }
        check(plain.signed == nil, "an unkeyed copy reads an unsigned release as before")
        guard case .success(let ignored) = await fetch(try signed(fixture, zip: zip, by: Curve25519.Signing.PrivateKey()), fixture, trust: .unkeyed) else {
            fatalError("FAIL: an unkeyed copy ignores a signature")
        }
        check(ignored.signed == nil, "an unkeyed copy neither checks nor trusts a signature it cannot verify")
        guard case .success(let current) = await fetch(unsigned, fixture, running: "2.1") else { fatalError("FAIL: the same version needs no signature") }
        check(current.version == AppVersion("2.1") && current.signed == nil, "a release that is not newer is not downloaded, so it needs no signature")
    }

    static func refusals(_ fixture: Fixture, zip: Data) async throws {
        func refused(_ release: Release, _ expected: String, _ name: String) async {
            check(await fetch(release, fixture) == .failure(.notClipEdge(expected)), name)
        }
        await refused(Release(archive: zip, manifest: nil, signature: nil), ReleaseSignature.unsigned(product), "a keyed copy refuses an unsigned release")
        var noSignature = try signed(fixture, zip: zip); noSignature.signature = nil
        await refused(noSignature, ReleaseSignature.unsigned(product), "a manifest without its signature is unsigned")
        var tampered = try signed(fixture, zip: zip)
        var bytes = tampered.manifest!; bytes[bytes.count / 2] ^= 0x01; tampered.manifest = bytes
        await refused(tampered, ReleaseSignature.wrongSignature(product), "one changed byte in the manifest breaks its signature")
        await refused(try signed(fixture, zip: zip, by: Curve25519.Signing.PrivateKey()), ReleaseSignature.wrongSignature(product),
                      "a signature from another key is refused")
        var garbage = try signed(fixture, zip: zip); garbage.signature = Data("not a signature".utf8)
        await refused(garbage, ReleaseSignature.wrongSignature(product), "an unreadable signature is refused")
        await refused(try signed(fixture, zip: zip, product: "com.clozach.unimagic.mac"), ReleaseSignature.otherRelease,
                      "a signed description for another app is refused")
        var replay = try signed(fixture, zip: zip, version: "2.0.9"); replay.tag = "v2.1.0"
        await refused(replay, ReleaseSignature.otherRelease, "an older signed description under a newer tag is refused")
        await refused(try signed(fixture, zip: zip, archiveName: "ClipEdge-2.0.9-macOS-universal.zip"), ReleaseSignature.otherArchive,
                      "a description naming another archive is refused")
        var resized = try signed(fixture, zip: zip); resized.archiveSize = zip.count + 1
        await refused(resized, ReleaseSignature.otherArchive, "an archive whose listed size differs from the signed size is refused")
        var unreadable = Release(archive: zip, manifest: Data("{}".utf8), signature: nil); unreadable.signature = try sign(unreadable.manifest!, with: fixture.key)
        await refused(unreadable, ReleaseSignature.unreadable, "a signed but incomplete description is refused")
        var huge = try signed(fixture, zip: zip); huge.signature = Data(count: ReleaseSignature.signatureLimit + 1)
        check(await fetch(huge, fixture) == .failure(.archiveTooLarge(ReleaseSignature.signatureLimit + 1)), "an oversized signature file is not read")

        let damaged = ReleaseTrust(key: .damaged, bundleIdentifier: bundleIdentifier)
        do {
            _ = try await UpdateFetcher.release(feed: fixture.root.appendingPathComponent("no-such-feed.json"), runningVersion: "2.0",
                                                session: .shared, productName: product, trust: damaged)
            fatalError("FAIL: a damaged key is refused")
        } catch {
            check(error as? UpdateFailure == .notClipEdge(ReleaseSignature.damagedKey(product)), "a damaged embedded key fails closed before any request")
        }
    }

    static func downloads(_ fixture: Fixture, zip: Data, other: Data) async throws {
        let folder = fixture.root.appendingPathComponent("staging")
        func download(_ release: Release) async -> Result<URL, UpdateFailure> {
            guard case .success(let found) = await fetch(release, fixture) else { return .failure(.noArchive) }
            do {
                return .success(try await UpdateFetcher.app(for: found, bundleName: bundleName, runningVersion: "2.0", in: folder,
                                                            session: .shared, productName: product))
            } catch { return .failure(error as? UpdateFailure ?? .offline("\(error)")) }
        }
        guard case .success(let app) = await download(try signed(fixture, zip: zip)) else { fatalError("FAIL: a matching signed archive unpacks") }
        check(app.lastPathComponent == bundleName, "a matching signed archive is unpacked for the Apple signature check")

        var flipped = try signed(fixture, zip: zip)
        var changed = zip; changed[changed.count / 2] ^= 0x01; flipped.archive = changed
        check(await download(flipped) == .failure(.notClipEdge(ReleaseSignature.changedArchive)), "one changed byte in the archive is refused")
        var notZip = try signed(fixture, zip: zip); notZip.archive = Data(repeating: 0x41, count: zip.count)
        check(await download(notZip) == .failure(.notClipEdge(ReleaseSignature.changedArchive)),
              "the signed hash is checked before the archive is opened: non-ZIP bytes fail as changed, not as unreadable")
        var swapped = try signed(fixture, zip: zip); swapped.archive = other; swapped.archiveSize = zip.count
        check(await download(swapped) == .failure(.notClipEdge(ReleaseSignature.changedArchive)), "another valid archive is refused")
        check(!FileManager.default.fileExists(atPath: folder.appendingPathComponent("unpacked").path), "a refused archive is never unpacked")

        let plain = Release(archive: zip, manifest: nil, signature: nil)
        do {
            let found = try await UpdateFetcher.release(feed: try publish(plain, in: fixture.root), runningVersion: "2.0", session: .shared, productName: product)
            let unpacked = try await UpdateFetcher.app(for: found, bundleName: bundleName, runningVersion: "2.0", in: folder, session: .shared, productName: product)
            check(unpacked.lastPathComponent == bundleName, "an unkeyed copy downloads and unpacks an unsigned release as before")
        }
    }

    static func assetSelection() {
        let zip = "ClipEdge-2.4.0-macOS-universal.zip"
        let assets: [[String: Any]] = [
            ["name": ReleaseSignature.signatureName(product), "size": 89, "state": "uploaded",
             "browser_download_url": "https://github.com/clozach/ClipEdge/releases/download/v2.4.0/\(ReleaseSignature.signatureName(product))"],
            ["name": ReleaseSignature.manifestName(product), "size": 400, "state": "uploaded",
             "browser_download_url": "https://github.com/clozach/ClipEdge/releases/download/v2.4.0/\(ReleaseSignature.manifestName(product))"],
            ["name": zip, "size": 2_000_000, "state": "uploaded", "browser_download_url": "https://github.com/clozach/ClipEdge/releases/download/v2.4.0/\(zip)"],
        ]
        let legacy = assets.first { ($0["name"] as! String).hasPrefix("ClipEdge") && ($0["name"] as! String).hasSuffix(".zip") }
        check(legacy?["name"] as? String == zip, "ClipEdge 2.3.4's rule (first ClipEdge*.zip) never takes the signature file")
        let row: [String: Any] = ["tag_name": "v2.4.0", "draft": false, "prerelease": false, "assets": assets,
                                  "html_url": "https://github.com/clozach/ClipEdge/releases/tag/v2.4.0"]
        guard case .success(let current) = UpdateFeed.release(from: try! JSONSerialization.data(withJSONObject: row)) else { fatalError("FAIL: current rule") }
        check(current.archiveName == zip && current.signature?.lastPathComponent == ReleaseSignature.signatureName(product),
              "the current rule takes the zip and finds the signature beside it")
        var stableAssets = assets
        stableAssets[2]["name"] = "UniMagic-1.0.30-macOS-arm64.zip"
        stableAssets[2]["browser_download_url"] = "https://github.com/clozach/UniMagic/releases/download/v1.0.30/UniMagic-1.0.30-macOS-arm64.zip"
        let stableRow: [String: Any] = ["tag_name": "v1.0.30", "draft": false, "prerelease": false, "assets": stableAssets]
        let picked = try? UpdateFeed.stableRelease(try! JSONSerialization.data(withJSONObject: [stableRow]),
                                                   archiveTemplate: "UniMagic-{version}-macOS-arm64.zip", repository: "clozach/UniMagic")
        check(picked?["tag_name"] as? String == "v1.0.30", "UniMagic 1.0.4's exact-name rule ignores the signature file")
    }

    static func persistence() throws {
        let failures = [ReleaseSignature.unsigned(product), ReleaseSignature.wrongSignature(product), ReleaseSignature.otherRelease,
                        ReleaseSignature.otherArchive, ReleaseSignature.unreadable, ReleaseSignature.changedArchive,
                        ReleaseSignature.damagedKey(product)].map { UpdateFailure.notClipEdge($0) }
        for failure in failures {
            var state = UpdateState()
            state.preference = .manual
            state.lastCheck = .failed(Date(timeIntervalSince1970: 1_800_000_000), failure)
            let data = try JSONEncoder().encode(state)
            let older = try JSONDecoder().decode(OlderState.self, from: data)
            check(older.preference == "manual" && older.lastCheck.failed?._1.notClipEdge != nil,
                  "a refusal saved by this build still decodes in an older build after Go Back")
        }
    }
}

private struct OlderState: Decodable {
    var preference: String
    var lastCheck: OlderCheck
}

private enum OlderCheck: Decodable {
    case current(Date)
    case failed(Date, OlderFailure)
    var failed: (_0: Date, _1: OlderFailure)? { if case .failed(let date, let failure) = self { return (date, failure) }; return nil }
}

private enum OlderFailure: Decodable, Equatable {
    case offline(String), feedUnreadable(String), noArchive, archiveTooLarge(Int), unsafeArchive(String), notClipEdge(String)
    case signatureMismatch(String), versionMismatch(expected: String, found: String), historyNotSaved, installFailed(String), cannotGoBack(String)
    var notClipEdge: String? { if case .notClipEdge(let detail) = self { return detail }; return nil }
}
