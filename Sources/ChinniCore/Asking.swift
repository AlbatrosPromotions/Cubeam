import Foundation

/// The way to the Trash for what only an administrator may move. macOS asks for the password in its own window, once for all of them.
/// The password goes to macOS and nowhere else. Cubeam learns only what has moved.
/// Two other ways were tried on 2026-12-28 and are no good: `NSWorkspace.recycle` never asks and just says no,
/// and Finder by a script erases what lies in /Library at once instead of moving it to the Trash.
public struct Asking: Sendable {
    /// What moved, by where it was, and why the rest did not.
    public typealias Answer = (moved: [URL: URL], error: (any Error)?)
    let move: @Sendable ([URL]) async -> Answer
    init(_ move: @escaping @Sendable ([URL]) async -> Answer) { self.move = move }

    /// Runs as the administrator, so it does one thing: moves each of what it is given into the Trash, if that is still the same file on the same disk and the name there is free.
    /// Nothing is erased or written over. The folders in it (not the files) become the person's, or the Trash could not be emptied without the password once more:
    /// from the inside out and from within, so that nobody can slip another folder in between.
    static let carrier = #"""
    trash="$1" mark="$2" uid="$3"; shift 3
    cd -P "$trash" && [ "$(/usr/bin/stat -f %d:%i .)" = "$mark" ] || exit 1
    while [ $# -ge 3 ]; do
        if [ "$(/usr/bin/stat -f %d:%i "$1")" = "$2" ] && [ "${2%%:*}" = "${mark%%:*}" ] && [ ! -e "./$3" ] && [ ! -L "./$3" ] && /bin/mv -n "$1" "./$3"; then
            ( cd -P "./$3" 2>/dev/null && [ "$(/usr/bin/stat -f %d:%i .)" = "$2" ] && /usr/bin/find -x -d . -type d -exec /usr/sbin/chown -h "$uid" {} + )
        fi
        shift 3
    done
    exit 0
    """#
    /// All comes as arguments, so nothing in a name can become a part of a command.
    private static let script = """
    on run argv
        set told to "/bin/sh -c"
        repeat with a in rest of argv
            set told to told & " " & quoted form of (contents of a)
        end repeat
        do shell script told with prompt (item 1 of argv) with administrator privileges
    end run
    """

    static let administrator = administrator { tr("Himoyalangan fayllarni Savatga köçiriş uçun parol kerak.") }
    static func administrator(_ prompt: @escaping @Sendable () -> String) -> Asking {
        Asking { urls in
            await carry(urls, to: FileManager.default.homeDirectoryForCurrentUser.appending(path: ".Trash")) { run("/usr/bin/osascript", ["-e", script, prompt(), carrier, "cubeam"] + $0) }
        }
    }
    /// `run` gets what the carrier needs and gives the number of the error.
    static func carry(_ urls: [URL], to trash: URL, _ run: @escaping @Sendable ([String]) -> Int?) async -> Answer {
        guard let home = place(trash) else { return ([:], nil) }
        var told = [trash.path, home, "\(getuid())"], going: [(from: URL, mark: FileMark, to: URL)] = [], taken: Set<String> = []
        for url in urls {
            guard let mark = FileMark(url), let at = place(url) else { continue }
            let to = free(url.lastPathComponent, in: trash, &taken)
            told += [url.path, at, to.lastPathComponent]; going.append((url, mark, to))
        }
        guard !going.isEmpty else { return ([:], nil) }
        let all = told
        let code = await withCheckedContinuation { done in
            // The window may stand open for minutes.
            DispatchQueue.global(qos: .userInitiated).async { done.resume(returning: run(all)) }
        }
        var moved: [URL: URL] = [:]
        // Only the very same file counts. Something else of that name in the Trash is not ours to erase later.
        for g in going where Remover.isGone(g.from) && FileMark(g.to) == g.mark { moved[g.from] = g.to }
        return (moved, code.map { NSError(domain: NSOSStatusErrorDomain, code: $0) })
    }
    /// The disk and the number on it, as `stat` writes them.
    private static func place(_ url: URL) -> String? { var st = stat(); return lstat(url.path, &st) == 0 ? "\(st.st_dev):\(st.st_ino)" : nil }
    /// "Zoom.app", or "Zoom 2.app" when the Trash has one already.
    private static func free(_ name: String, in trash: URL, _ taken: inout Set<String>) -> URL {
        let ns = name as NSString, dot = ns.pathExtension.isEmpty ? "" : "." + ns.pathExtension
        var to = name, n = 2
        while taken.contains(to.lowercased()) || !Remover.isGone(trash.appending(path: to)) { to = "\(ns.deletingPathExtension) \(n)\(dot)"; n += 1 }
        taken.insert(to.lowercased())
        return trash.appending(path: to)
    }
    /// nil when all went well.
    static func run(_ tool: String, _ arguments: [String]) -> Int? {
        let p = Process(), err = Pipe()
        p.executableURL = URL(filePath: tool); p.arguments = arguments
        p.standardOutput = FileHandle.nullDevice; p.standardError = err; p.standardInput = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return Int(errAEEventFailed) }
        let wrong = String(decoding: err.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        p.waitUntilExit()
        return p.terminationStatus == 0 ? nil : code(in: wrong) ?? Int(errAEEventFailed)
    }
    /// "… User canceled. (-128)": the words are in the language of the Mac, the number is not.
    static func code(in text: String) -> Int? { text.matches(of: /\((-\d+)\)/).last.flatMap { Int($0.1) } }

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
        default: .noPermission
        }
    }
}
