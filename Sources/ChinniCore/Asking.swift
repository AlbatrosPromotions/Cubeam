import AppKit

/// The way to the Trash for what only an administrator may move: macOS itself asks for the password, once for all of them, as it does in Finder.
/// The password goes to macOS and nowhere else. Cubeam learns only what has moved.
public struct Asking: Sendable {
    /// What moved, by where it was, and why the rest did not.
    public typealias Answer = (moved: [URL: URL], error: (any Error)?)
    let move: @Sendable ([URL]) async -> Answer
    init(_ move: @escaping @Sendable ([URL]) async -> Answer) { self.move = move }

    static let finder = Asking { urls in
        await withCheckedContinuation { done in
            // Some may move and others not: then macOS tells both, and only this form of the call keeps the first.
            NSWorkspace.shared.recycle(urls) { moved, error in done.resume(returning: (moved, error)) }
        }
    }

    /// Of a pretend Mac: as if the password had been given.
    static func pretend(in trash: URL) -> Asking {
        Asking { urls in
            var moved: [URL: URL] = [:], failure: (any Error)?
            for url in urls {
                let to = trash.appending(path: "\(UUID().uuidString)-\(url.lastPathComponent)"), closed = [url.deletingLastPathComponent().path, url.path]
                let modes = closed.map { p in var st = stat(); return lstat(p, &st) == 0 ? st.st_mode & 0o7777 : 0o755 }
                try? FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
                for (p, m) in zip(closed, modes) { chmod(p, m | 0o200) }
                do { try FileManager.default.moveItem(at: url, to: to); moved[url] = to; chmod(to.path, modes[1]) } catch { failure = error; chmod(closed[1], modes[1]) }
                chmod(closed[0], modes[0])
            }
            return (moved, failure)
        }
    }

    /// Somebody closed the window of macOS, and did not give the password.
    static func wasDeclined(_ error: (any Error)?) -> Bool {
        guard let e = error as NSError? else { return false }
        switch (e.domain, e.code) {
        // `userCanceledErr` and `errAuthorizationCanceled`.
        case (NSCocoaErrorDomain, NSUserCancelledError), (NSOSStatusErrorDomain, -128), (NSOSStatusErrorDomain, -60006): return true
        default: return wasDeclined(e.userInfo[NSUnderlyingErrorKey] as? any Error)
        }
    }
}
