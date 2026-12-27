import Foundation

/// The way to the Trash for what only an administrator may move. Finder does it and asks for the password in its own window, once for all of them.
/// The password goes to macOS and nowhere else. Cubeam learns only what has moved.
/// `NSWorkspace.recycle` never asks: it just says no (tried on 2026-12-28, and so says Apple).
public struct Asking: Sendable {
    /// What moved, by where it was, and why the rest did not.
    public typealias Answer = (moved: [URL: URL], error: (any Error)?)
    let move: @Sendable ([URL]) async -> Answer
    init(_ move: @escaping @Sendable ([URL]) async -> Answer) { self.move = move }

    /// The paths come as arguments, so nothing in a name can become a part of the script.
    private static let script = """
    on run argv
        set these to {}
        repeat with p in argv
            set end of these to (POSIX file (contents of p)) as alias
        end repeat
        with timeout of 1800 seconds
            tell application "Finder" to set gone to delete these
        end timeout
        if class of gone is not list then set gone to {gone}
        set told to ""
        repeat with g in gone
            try
                set told to told & POSIX path of ((contents of g) as alias) & linefeed
            end try
        end repeat
        return told
    end run
    """

    static let finder = Asking { urls in
        // Finder would follow a link to what it names.
        let real = urls.filter { var st = stat(); return lstat($0.path, &st) == 0 && st.st_mode & S_IFMT != S_IFLNK }, marks = real.map { FileMark($0) }
        guard !real.isEmpty else { return ([:], nil) }
        let (told, code) = await withCheckedContinuation { done in
            // The window may stand open for minutes.
            DispatchQueue.global(qos: .userInitiated).async { done.resume(returning: ask(real.map(\.path))) }
        }
        let trash = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".Trash")
        return (matched(real, marks, told.map { URL(filePath: $0) }, trash: trash), code.map { NSError(domain: NSOSStatusErrorDomain, code: $0) })
    }
    private static func ask(_ paths: [String]) -> (told: [String], error: Int?) {
        let p = Process(), out = Pipe(), err = Pipe()
        p.executableURL = URL(filePath: "/usr/bin/osascript"); p.arguments = ["-e", script] + paths
        p.standardOutput = out; p.standardError = err; p.standardInput = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return ([], Int(errAEEventFailed)) }
        // Neither of them says more than a pipe holds, but for hundreds of paths.
        let said = out.fileHandleForReading.readDataToEndOfFile(), wrong = String(decoding: err.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        p.waitUntilExit()
        return (String(decoding: said, as: UTF8.self).split(separator: "\n").map(String.init), p.terminationStatus == 0 ? nil : code(in: wrong) ?? Int(errAEEventFailed))
    }
    /// "… User canceled. (-128)": the words are in the language of the Mac, the number is not.
    static func code(in text: String) -> Int? { text.matches(of: /\((-\d+)\)/).last.flatMap { Int($0.1) } }

    /// Where each of those that are gone from their place is now. What Finder told is checked by the mark of the file, where macOS lets the app look.
    static func matched(_ from: [URL], _ marks: [FileMark?], _ told: [URL], trash: URL) -> [URL: URL] {
        var moved: [URL: URL] = [:]
        for (n, url) in from.enumerated() where Remover.isGone(url) {
            moved[url] = told.first { marks[n] != nil && FileMark($0) == marks[n] } ?? (told.count == from.count ? told[n] : nil)
                ?? told.first { $0.lastPathComponent == url.lastPathComponent } ?? trash.appending(path: url.lastPathComponent)
        }
        return moved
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

    /// Why nothing moved, in words of the app.
    static func why(_ error: (any Error)?) -> SafetyError {
        guard let e = error as NSError? else { return .noPermission }
        return switch (e.domain, e.code) {
        // The window was closed without a password.
        case (NSCocoaErrorDomain, NSUserCancelledError), (NSOSStatusErrorDomain, -128), (NSOSStatusErrorDomain, -60006): .noPassword
        // Somebody did not let Cubeam speak with Finder.
        case (NSOSStatusErrorDomain, Int(errAEEventNotPermitted)): .noFinder
        default: .noPermission
        }
    }
}
