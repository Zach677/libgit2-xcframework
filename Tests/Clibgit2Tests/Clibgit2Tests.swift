import Clibgit2
import Foundation
import Testing

/// Verifies the built libgit2 static xcframework: version, compiled features (v1 HTTPS-only),
/// local repository operations, and real HTTPS shallow clone plus progress cancellation via
/// Apple SecureTransport.
@Suite(.serialized)
struct Clibgit2Tests {
    private static let testRepoURL = "https://github.com/libgit2/TestGitRepository.git"
    private static let testBranch = "first-merge"
    private static let testTipOID = "0966a434eb1a025db6b71485ab63a3bfbea520b6"

    private func withLibgit2<T>(_ body: () throws -> T) rethrows -> T {
        git_libgit2_init()
        defer { git_libgit2_shutdown() }
        return try body()
    }

    private func makeTemporaryDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("Clibgit2Tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func lastErrorMessage() -> String {
        guard let error = git_error_last(), let message = error.pointee.message else {
            return "no libgit2 error"
        }
        return String(cString: message)
    }

    @Test func reportsPinnedSeriesVersionAndV1Features() {
        withLibgit2 {
            var major: Int32 = 0
            var minor: Int32 = 0
            var rev: Int32 = 0
            git_libgit2_version(&major, &minor, &rev)
            #expect(major == 1)
            #expect(minor == 9)
            #expect(rev >= 7)

            let features = git_libgit2_features()
            #expect((features & Int32(GIT_FEATURE_HTTPS.rawValue)) != 0)
            #expect((features & Int32(GIT_FEATURE_THREADS.rawValue)) != 0)
            // v1 is HTTPS-only (SecureTransport); SSH/libssh2 is deferred to v2.
            #expect((features & Int32(GIT_FEATURE_SSH.rawValue)) == 0)
        }
    }

    @Test func initializesLocalRepositoryAndCreatesCommit() throws {
        try withLibgit2 {
            let dir = try makeTemporaryDirectory()
            defer { try? FileManager.default.removeItem(at: dir) }

            var repo: OpaquePointer?
            #expect(git_repository_init(&repo, dir.path, 0) == 0, "\(lastErrorMessage())")
            defer { git_repository_free(repo) }

            let fileURL = dir.appendingPathComponent("hello.txt")
            try Data("hello libgit2\n".utf8).write(to: fileURL)

            var index: OpaquePointer?
            #expect(git_repository_index(&index, repo) == 0, "\(lastErrorMessage())")
            defer { git_index_free(index) }
            #expect(git_index_add_bypath(index, "hello.txt") == 0, "\(lastErrorMessage())")
            #expect(git_index_write(index) == 0, "\(lastErrorMessage())")

            var treeOID = git_oid()
            #expect(git_index_write_tree(&treeOID, index) == 0, "\(lastErrorMessage())")
            var tree: OpaquePointer?
            #expect(git_tree_lookup(&tree, repo, &treeOID) == 0, "\(lastErrorMessage())")
            defer { git_tree_free(tree) }

            var sig: UnsafeMutablePointer<git_signature>?
            #expect(git_signature_now(&sig, "Test Author", "test@example.com") == 0, "\(lastErrorMessage())")
            defer { git_signature_free(sig) }

            var commitOID = git_oid()
            #expect(
                git_commit_create(&commitOID, repo, "HEAD", sig, sig, nil, "initial commit", tree, 0, nil) == 0,
                "\(lastErrorMessage())"
            )

            var head: OpaquePointer?
            #expect(git_repository_head(&head, repo) == 0, "\(lastErrorMessage())")
            defer { git_reference_free(head) }
            #expect(git_oid_equal(git_reference_target(head), &commitOID) == 1)
        }
    }

    @Test func shallowHTTPSCloneFetchesExactTipAndChecksOutWorkTree() throws {
        try withLibgit2 {
            let dir = try makeTemporaryDirectory()
            defer { try? FileManager.default.removeItem(at: dir) }

            let (repo, code, progressCallbacks) = ShallowHTTPSClone.run(
                url: Self.testRepoURL,
                branch: Self.testBranch,
                into: dir,
                onProgress: { true }
            )
            #expect(code == 0, "\(lastErrorMessage())")
            #expect(progressCallbacks > 0)
            let repository = try #require(repo)
            defer { git_repository_free(repository) }

            var head: OpaquePointer?
            #expect(git_repository_head(&head, repository) == 0, "\(lastErrorMessage())")
            defer { git_reference_free(head) }
            #expect(String(cString: git_reference_shorthand(head)) == Self.testBranch)

            var tip = git_oid()
            git_oid_cpy(&tip, git_reference_target(head))
            var hex = [CChar](repeating: 0, count: Int(GIT_OID_MAX_HEXSIZE) + 1)
            git_oid_tostr(&hex, hex.count, &tip)
            let hexString = hex.withUnsafeBufferPointer { buffer in
                String(validatingCString: buffer.baseAddress!)
            }
            #expect(hexString == Self.testTipOID)

            var walk: OpaquePointer?
            #expect(git_revwalk_new(&walk, repository) == 0)
            defer { git_revwalk_free(walk) }
            #expect(git_revwalk_push_head(walk) == 0)
            var commitCount = 0
            var oid = git_oid()
            while git_revwalk_next(&oid, walk) == 0 {
                commitCount += 1
            }
            #expect(commitCount == 1)

            #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("master.txt").path))
        }
    }

    @Test func shallowHTTPSCloneCancelsFromTransferProgress() throws {
        try withLibgit2 {
            let dir = try makeTemporaryDirectory()
            defer { try? FileManager.default.removeItem(at: dir) }

            let (repo, code, _) = ShallowHTTPSClone.run(
                url: Self.testRepoURL,
                branch: Self.testBranch,
                into: dir,
                onProgress: { false }
            )
            defer { if let repo { git_repository_free(repo) } }
            #expect(repo == nil)
            #expect(code == GIT_EUSER.rawValue)
        }
    }
}

private enum ShallowHTTPSClone {
    private final class Context {
        let branch: String
        let onProgress: () -> Bool
        var callbacks = 0

        init(branch: String, onProgress: @escaping () -> Bool) {
            self.branch = branch
            self.onProgress = onProgress
        }
    }

    static func run(
        url: String,
        branch: String,
        into directory: URL,
        onProgress: @escaping () -> Bool
    ) -> (repo: OpaquePointer?, code: Int32, progressCallbacks: Int) {
        let context = Context(branch: branch, onProgress: onProgress)
        let payload = Unmanaged.passUnretained(context).toOpaque()

        var options = git_clone_options()
        git_clone_options_init(&options, UInt32(GIT_CLONE_OPTIONS_VERSION))
        options.fetch_opts.depth = 1
        options.fetch_opts.download_tags = GIT_REMOTE_DOWNLOAD_TAGS_NONE
        options.fetch_opts.callbacks.payload = payload
        options.fetch_opts.callbacks.transfer_progress = { _, payload in
            let context = Unmanaged<Context>.fromOpaque(payload!).takeUnretainedValue()
            context.callbacks += 1
            return context.onProgress() ? 0 : GIT_EUSER.rawValue
        }
        options.remote_cb_payload = payload
        options.remote_cb = { remote, repository, name, url, payload in
            let context = Unmanaged<Context>.fromOpaque(payload!).takeUnretainedValue()
            let refspec = "+refs/heads/\(context.branch):refs/remotes/origin/\(context.branch)"
            return git_remote_create_with_fetchspec(remote, repository, name, url, refspec)
        }

        var repository: OpaquePointer?
        let code = withExtendedLifetime(context) {
            branch.withCString { branchName in
                options.checkout_branch = branchName
                return git_clone(&repository, url, directory.path, &options)
            }
        }
        return (repository, code, context.callbacks)
    }
}
