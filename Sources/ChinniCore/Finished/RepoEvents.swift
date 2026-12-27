import CoreServices
import Foundation

/// Hears from macOS when git writes something in one of these projects: a commit, a push, a worktree made or taken away. Nothing is read and no time is spent until then.
public final class RepoEvents: @unchecked Sendable {
    private let told: @Sendable (Set<String>) -> Void
    private let repositories: [String]
    private var stream: FSEventStreamRef?

    /// `told` gets the projects in which something happened, a few seconds later and all at once.
    public init(_ repositories: [String], told: @escaping @Sendable (Set<String>) -> Void) {
        self.told = told
        self.repositories = repositories
        let folders = repositories.map { $0 + "/.git" }.filter { FileManager.default.fileExists(atPath: $0) }
        guard !folders.isEmpty else { return }
        var context = FSEventStreamContext(version: 0, info: Unmanaged.passUnretained(self).toOpaque(), retain: nil, release: nil, copyDescription: nil)
        let hear: FSEventStreamCallback = { _, info, count, paths, _, _ in
            guard let info, let list = Unmanaged<CFArray>.fromOpaque(paths).takeUnretainedValue() as? [String] else { return }
            Unmanaged<RepoEvents>.fromOpaque(info).takeUnretainedValue().hear(list.prefix(count))
        }
        guard let s = FSEventStreamCreate(nil, hear, &context, folders as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 3,
                                          FSEventStreamCreateFlags(kFSEventStreamCreateFlagUseCFTypes)) else { return }
        FSEventStreamSetDispatchQueue(s, DispatchQueue(label: "repositories", qos: .utility))
        FSEventStreamStart(s)
        stream = s
    }
    deinit { stop() }
    public func stop() {
        guard let stream else { return }
        FSEventStreamStop(stream); FSEventStreamInvalidate(stream); FSEventStreamRelease(stream)
        self.stream = nil
    }

    private func hear(_ paths: some Sequence<String>) {
        let hit = Set(paths.compactMap { p in Self.matters(p) ? repositories.first { p.hasPrefix($0 + "/.git") } : nil })
        if !hit.isEmpty { told(hit) }
    }
    /// Objects come and go by the thousand and say nothing by themselves. What moves a branch or a worktree does.
    static func matters(_ path: String) -> Bool {
        guard let r = path.range(of: "/.git") else { return false }
        let inside = path[r.upperBound...]
        return inside.isEmpty || inside == "/" || ["/refs", "/worktrees", "/logs/refs"].contains { inside.hasPrefix($0) }
    }
}
