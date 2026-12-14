import Foundation

enum PublicSource {
    static var reconcile: String { "Apply them to the \(PublisherProduct.current.name) source in the vault, rebuild, and prepare again." }

    static func clone(into work: URL) throws -> String {
        try Command.run("git", ["clone", "--quiet", "https://github.com/\(PublishedRelease.repository).git", work.path])
        return try Command.text("git", ["rev-parse", "HEAD"], at: work)
    }

    @discardableResult
    static func stage(_ source: URL, into work: URL, sourceDigest: String) throws -> String {
        try Command.run("git", ["rm", "-rq", "--ignore-unmatch", "."], at: work)
        var files = try ContentIdentity.files(at: source)
        let ignore = source.appendingPathComponent(".gitignore")
        if FileManager.default.fileExists(atPath: ignore.path) { files[".gitignore"] = ignore }
        for (relative, file) in files {
            let destination = work.appendingPathComponent(relative)
            try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: file, to: destination)
        }
        guard try Candidate.treeDigest(work) == sourceDigest else {
            throw PublisherError("The staged public source does not match the frozen candidate.")
        }
        try Command.run("git", ["add", "-A"], at: work)
        return try Command.text("git", ["write-tree"], at: work)
    }

    static func checkEarly(_ source: URL, vault: URL, sourceDigest: String, release: PublishedRelease, tag: String) throws {
        let work = FileManager.default.temporaryDirectory.appendingPathComponent("clipedge-public-check-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: work) }
        let head = try clone(into: work)
        let tree = try stage(source, into: work, sourceDigest: sourceDigest)
        if let tagged = try tagged(tag, at: work),
           try tagged != head || Command.text("git", ["rev-parse", "\(head)^{tree}"], at: work) != tree {
            try refuseInterrupted(tag, tagged: tagged, head: head, at: work)
        }
        let commit = try Command.text("git", ["-c", "user.name=\(PublisherProduct.current.name) publisher", "-c", "user.email=publisher@clipedge.invalid",
                                              "commit-tree", tree, "-p", head, "-m", "Candidate containment check"], at: work)
        try requireContained(candidate: commit, head: head, release: release, vault: vault, at: work)
    }

    static func requireContained(candidate: String, head: String, release: PublishedRelease, vault: URL, at work: URL) throws {
        if release.tag.isEmpty {
            guard head == release.commit else { throw PublisherError("Public main changed while the initial candidate was prepared.", recovery: "prepare") }
            return
        }
        let found = try Command.attempt("git", ["rev-parse", "--verify", "--quiet", "refs/tags/\(release.tag)^{commit}"], at: work, quiet: true)
        let tagCommit = String(decoding: found.output, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        guard found.status == 0, tagCommit == release.commit,
              try Command.text("git", ["rev-parse", "\(tagCommit)^{tree}"], at: work) == release.tree else {
            throw PublisherError("The public \(release.tag) tag no longer matches its published release. Nothing was changed.")
        }
        guard try Command.attempt("git", ["merge-base", "--is-ancestor", tagCommit, head], at: work).status == 0 else {
            throw PublisherError("Public main no longer contains the \(release.tag) release; its history was rewritten. Nothing was changed.")
        }
        if tagCommit == head { return }
        let candidateTree = try Command.text("git", ["rev-parse", "\(candidate)^{tree}"], at: work)
        let theirs = try supersedingVault(base: tagCommit, head: head, candidate: candidate, vault: vault, at: work)
        guard try merged(base: tagCommit, ours: candidate, theirs: theirs, at: work) == candidateTree else {
            let listed = try unreconciled(tag: tagCommit, head: head, candidate: candidate, candidateTree: candidateTree, vault: vault, at: work)
            throw PublisherError(try refusal(listed: listed, base: tagCommit, candidate: candidate, candidateTree: candidateTree,
                                             head: theirs, at: work), recovery: "prepare")
        }
        if theirs != head { Command.log("Public main holds earlier copies of vault source; this candidate supersedes them.") }
    }

    static func tagged(_ tag: String, at work: URL) throws -> String? {
        let found = try Command.attempt("git", ["rev-parse", "--verify", "--quiet", "refs/tags/\(tag)^{commit}"], at: work, quiet: true)
        let commit = String(decoding: found.output, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        return found.status == 0 && !commit.isEmpty ? commit : nil
    }

    static func refuseInterrupted(_ tag: String, tagged: String, head: String, at work: URL) throws -> Never {
        let place: String
        if tagged == head { place = "on different source" }
        else if try Command.attempt("git", ["merge-base", "--is-ancestor", tagged, head], at: work, quiet: true).status == 0 {
            place = "behind newer public commits"
        } else { place = "outside public main" }
        throw PublisherError("An interrupted publish left the \(tag) tag \(place). Delete that tag and any draft release for it, or raise VERSION, then prepare again.",
                             recovery: "prepare")
    }

    private static func refusal(listed: String, base: String, candidate: String, candidateTree: String,
                                head: String, at work: URL) throws -> String {
        let result = try Command.attempt("git", ["merge-tree", "--write-tree", "--no-messages", "--merge-base=\(base)", candidate, head], at: work, quiet: true)
        let mergedTree = String(decoding: result.output, as: UTF8.self).split(separator: "\n").first.map(String.init) ?? ""
        let usable = result.status <= 1 && !mergedTree.isEmpty && mergedTree.allSatisfy(\.isHexDigit)
        let paths = try names(Command.run("git", ["diff", "--no-renames", "--name-only", "-z"] + (usable ? [candidateTree, mergedTree] : [base, head]), at: work, quiet: true))
        let exported = Set(try names(Command.run("git", ["ls-tree", "-r", "-z", "--name-only", candidateTree], at: work, quiet: true)))
        let hidden = { (path: String) in path != ".gitignore" && path.split(separator: "/").contains { $0.hasPrefix(".") } }
        let carried = paths.filter { !hidden($0) && exported.contains($0) }
        let unexported = paths.filter { !hidden($0) && !exported.contains($0) }
        let invisible = paths.filter(hidden)
        var text = "Public main has changes that are not in this candidate: \(listed)."
        if unexported.isEmpty && invisible.isEmpty { return text + " " + reconcile }
        if !carried.isEmpty { text += " Apply the changes to \(list(carried)) to the \(PublisherProduct.current.name) source in the vault, and rebuild." }
        if !unexported.isEmpty {
            text += " These paths are not part of the exported \(PublisherProduct.current.name) source: \(list(unexported)). Revert them on public main, or add them to the vault source and have tools/export-source.sh copy them."
        }
        if !invisible.isEmpty { text += " Hidden paths are never exported: \(list(invisible)). Revert them on public main." }
        return text + " Then prepare again."
    }

    private static func names(_ data: Data) -> [String] {
        String(decoding: data, as: UTF8.self).split(separator: "\0").map(String.init)
    }

    private static func list(_ paths: [String]) -> String {
        paths.prefix(5).joined(separator: ", ") + (paths.count > 5 ? " and \(paths.count - 5) more" : "")
    }

    private static func merged(base: String, ours: String, theirs: String, at work: URL) throws -> String? {
        let result = try Command.attempt("git", ["merge-tree", "--write-tree", "--merge-base=\(base)", ours, theirs], at: work)
        guard result.status == 0 else { return nil }
        return String(decoding: result.output, as: UTF8.self).split(separator: "\n").first.map(String.init)
    }

    static func supersedingVault(base: String, head: String, candidate: String, vault: URL, at work: URL) throws -> String {
        let paths = try names(Command.run("git", ["diff", "--no-renames", "--name-only", "-z", base, head], at: work, quiet: true))
        let copies = try paths.filter { try vaultHeld($0, in: head, vault: vault, at: work) }
        guard !copies.isEmpty else { return head }
        let index = work.appendingPathComponent(".git/vault-copies-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: index) }
        let git = ["GIT_INDEX_FILE=" + index.path, "git"]
        try Command.run("/usr/bin/env", git + ["read-tree", head], at: work, quiet: true)
        for path in copies {
            let entry = try Command.text("git", ["ls-tree", candidate, "--", path], at: work, quiet: true)
            let fields = entry.split(separator: "\t").first?.split(separator: " ") ?? []
            if fields.count == 3 {
                try Command.run("/usr/bin/env", git + ["update-index", "--add", "--cacheinfo", "\(fields[0]),\(fields[2]),\(path)"], at: work, quiet: true)
            } else {
                try Command.run("/usr/bin/env", git + ["update-index", "--force-remove", "--", path], at: work, quiet: true)
            }
        }
        let tree = try Command.text("/usr/bin/env", git + ["write-tree"], at: work, quiet: true)
        return try Command.text("git", ["-c", "user.name=\(PublisherProduct.current.name) publisher", "-c", "user.email=publisher@clipedge.invalid",
                                        "commit-tree", tree, "-p", head, "-m", "Vault copies superseded"], at: work, quiet: true)
    }

    private static func vaultHeld(_ path: String, in head: String, vault: URL, at work: URL) throws -> Bool {
        let found = try Command.attempt("git", ["rev-parse", "--verify", "--quiet", "\(head):\(path)"], at: work, quiet: true)
        let blob = String(decoding: found.output, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        guard found.status == 0, !blob.isEmpty else { return false }
        let history = try Command.attempt("git", ["log", "HEAD", "--format=", "--raw", "--no-abbrev", "--", ":(literal)\(path)"], at: vault, quiet: true)
        guard history.status == 0 else { return false }
        return String(decoding: history.output, as: UTF8.self).split(separator: "\n").contains { line in
            let fields = line.split(separator: " ")
            return fields.count > 3 && fields[3] == Substring(blob)
        }
    }

    private static func unreconciled(tag: String, head: String, candidate: String, candidateTree: String, vault: URL, at work: URL) throws -> String {
        let commits = try Command.text("git", ["rev-list", "--reverse", "\(tag)..\(head)"], at: work)
            .split(separator: "\n").map(String.init)
        var missing = commits
        if commits.count <= 50 {
            missing = try commits.filter { commit in
                let parent = try Command.attempt("git", ["rev-parse", "--verify", "--quiet", "\(commit)^1"], at: work, quiet: true)
                guard parent.status == 0 else { return true }
                let base = String(decoding: parent.output, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
                let theirs = try supersedingVault(base: base, head: commit, candidate: candidate, vault: vault, at: work)
                return try merged(base: base, ours: candidate, theirs: theirs, at: work) != candidateTree
            }
            if missing.isEmpty { missing = commits }
        }
        var names = try missing.prefix(5).map { commit -> String in
            let line = try Command.text("git", ["log", "-1", "--format=%h %s", commit], at: work)
            return line.count > 72 ? String(line.prefix(71)) + "…" : line
        }
        if missing.count > 5 { names.append("and \(missing.count - 5) more") }
        return names.joined(separator: "; ")
    }
}
