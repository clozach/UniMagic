import Foundation
import CryptoKit

enum ReleaseSigning {
    static let declined: Int32 = 77
    static let noWindow: Int32 = 69
    static let malformed: Int32 = 64
    static let outputLimit = 4_096

    static func signature(for candidate: Candidate, root: URL) throws -> URL {
        let product = PublisherProduct.current
        guard let published = product.updateSigningKey, let publicKey = Data(base64Encoded: published), publicKey.count == ReleaseSignature.keyBytes else {
            throw PublisherError("The release settings name no usable publisher key. Nothing was published.")
        }
        let manifestFile = candidate.folder.appendingPathComponent(product.manifestName)
        let manifest = try Data(contentsOf: manifestFile)
        guard let described = ReleaseSignature.manifest(from: manifest), described.product == product.bundleIdentifier,
              described.version == candidate.version, described.archiveName == candidate.archive.lastPathComponent,
              described.archiveSHA256 == candidate.archiveSHA256,
              described.archiveBytes == (try Data(contentsOf: candidate.archive, options: .mappedIfSafe)).count else {
            throw PublisherError("This candidate's release description predates release signing. Prepare a fresh candidate.", recovery: "prepare")
        }
        let file = candidate.folder.appendingPathComponent(product.signatureName)
        if let existing = try? Data(contentsOf: file), ReleaseSignature.isValid(signatureAsset: existing, for: manifest, key: publicKey) {
            return file
        }
        guard let script = product.signingKeyScript else { throw PublisherError("The release settings name no signing script. Nothing was published.") }
        var secret = try readKey(script: root.appendingPathComponent(script), root: root)
        defer { secret.resetBytes(in: 0..<secret.count) }
        guard let privateKey = try? Curve25519.Signing.PrivateKey(rawRepresentation: secret) else {
            throw PublisherError("The signing script did not return a usable signing key. Nothing was published.")
        }
        guard privateKey.publicKey.rawRepresentation == publicKey else {
            throw PublisherError("The signing key from 1Password does not belong to the publisher key in the release settings. Nothing was published.")
        }
        let signed = try privateKey.signature(for: manifest)
        let asset = Data((signed.base64EncodedString() + "\n").utf8)
        guard ReleaseSignature.isValid(signatureAsset: asset, for: manifest, key: publicKey) else {
            throw PublisherError("The new signature did not check out. Nothing was published.")
        }
        try asset.write(to: file, options: .atomic)
        return file
    }

    static func requireUploaded(tag: String, manifest: URL) throws {
        let product = PublisherProduct.current
        let uploaded = try? Command.run("gh", ["release", "download", tag, "--repo", PublishedRelease.repository,
                                               "--pattern", product.signatureName, "--output", "-"], quiet: true)
        guard let uploaded, uploaded.count <= ReleaseSignature.signatureLimit,
              let key = product.updateSigningKey.flatMap({ Data(base64Encoded: $0) }),
              ReleaseSignature.isValid(signatureAsset: uploaded, for: try Data(contentsOf: manifest), key: key) else {
            throw PublisherError("The draft release's signature could not be read back. It stays a draft and was not offered as an update.")
        }
    }

    static func readKey(script: URL, root: URL) throws -> Data {
        guard FileManager.default.isReadableFile(atPath: script.path) else {
            throw PublisherError("The signing script \(script.lastPathComponent) is missing. Nothing was published.")
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [script.path, "read"]
        process.currentDirectoryURL = root
        process.standardInput = FileHandle.nullDevice
        let output = Pipe(), errors = Pipe()
        process.standardOutput = output
        process.standardError = errors
        var errorText = Data()
        let drained = DispatchSemaphore(value: 0)
        DispatchQueue.global().async {
            errorText = errors.fileHandleForReading.readDataToEndOfFile()
            drained.signal()
        }
        try process.run()
        var data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        drained.wait()
        FileHandle.standardError.write(errorText)
        defer { data.resetBytes(in: 0..<data.count) }
        switch process.terminationStatus {
        case 0: break
        case declined: throw PublisherError("You declined the signing request. Nothing was published.")
        case noWindow: throw PublisherError("The signing request could not be shown on this Mac, so nothing was published.")
        case malformed: throw PublisherError("The signing request was refused as incomplete. Nothing was published.")
        default:
            let reason = Command.lastLine(errorText).map { ": \($0)" } ?? ""
            throw PublisherError("The signing step stopped (exit \(process.terminationStatus))\(reason). Nothing was published.")
        }
        guard data.count <= outputLimit,
              let key = Data(base64Encoded: String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)),
              key.count == ReleaseSignature.keyBytes else {
            throw PublisherError("The signing script did not return a usable signing key. Nothing was published.")
        }
        return key
    }
}
