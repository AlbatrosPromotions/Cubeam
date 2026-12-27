import Foundation

/// What lies in a worktree and in no commit, because git was told to look past it.
struct OwnFiles: Sendable, Equatable {
    struct File: Sendable, Equatable { let path: String, size: Int64; var isFolder = false }
    /// Small ones, `.env` and the like. They are laid aside before the worktree goes.
    var small: [File] = []
    /// Large or unclear, and found nowhere else. Nobody but the person can say what they are worth.
    var onlyHere: [File] = []
    /// Large, with the same contents in the main folder. Brought back from there.
    var same: [String] = []

    static let smallFile: Int64 = 10_000_000, smallPlace: Int64 = 20_000_000, smallAll: Int64 = 100_000_000, most = 5000

    /// Goes by what git itself names, a file or a folder at a time. Whatever tools fill by themselves is left out.
    static func read(_ url: URL, repository: URL, git: Git) throws -> OwnFiles {
        let text = try git.run(["ls-files", "--others", "--ignored", "--exclude-standard", "--directory", "-z"], in: url)
        var out = OwnFiles(), budget: Int64 = 3_000_000_000
        func isSame(_ relative: String, _ size: Int64) -> Bool {
            guard budget > size else { return false }
            budget -= size
            return FileManager.default.contentsEqual(atPath: url.appending(path: relative).path, andPath: repository.appending(path: relative).path)
        }
        for named in text.split(separator: "\0") {
            let place = named.hasSuffix("/") ? String(named.dropLast()) : String(named)
            var small: [File] = [], large: [File] = [], product: String?
            try TreeWalker.walk(url.appending(path: place)) { e in
                if e.isDirectory {
                    if product == nil, isProduct(URL(filePath: e.path)) { product = e.path + "/" }
                    return WorktreeScanner.isCacheFolder(URL(filePath: e.path), listed: e.level == 0) ? .skipChildren : .go
                }
                if isMadeByTools(e.name) { return .go }
                if let product, e.path.hasPrefix(product), !isData(e.name) { return .go }
                let f = File(path: String(e.path.dropFirst(url.path.count).drop { $0 == "/" }), size: e.allocated)
                if e.allocated <= smallFile { small.append(f) } else if isSame(f.path, f.size) { out.same.append(f.path) } else { large.append(f) }
                return .go
            }
            let sum = total(small)
            // Thousands of small files are somebody's work as well, a folder of pictures perhaps.
            if sum > smallPlace || small.count > most {
                out.onlyHere.append(File(path: place, size: sum + total(large), isFolder: true))
            } else {
                out.small += small
                out.onlyHere += large
            }
        }
        // Many modest places can add up too. The largest of them are asked about, until the rest is small.
        var sum = total(out.small)
        if sum > smallAll || out.small.count > most {
            let tops: [String: [File]] = Dictionary(grouping: out.small) { f in f.path.split(separator: "/").first.map { String($0) } ?? f.path }
            let places: [File] = tops.map { t in File(path: t.key, size: total(t.value), isFolder: t.value.first?.path != t.key) }.sorted { $0.size > $1.size }
            for place in places where sum > smallAll || out.small.count > most {
                let gone = Set((tops[place.path] ?? []).map { $0.path })
                out.onlyHere.append(place)
                out.small.removeAll { gone.contains($0.path) }
                sum -= place.size
            }
        }
        out.onlyHere.sort { $0.size > $1.size }
        return out
    }

    private static func total(_ files: [File]) -> Int64 { files.reduce(0) { $0 + $1.size } }

    /// `bin` and `obj` of .NET, which a build fills anew. A program run from there may have kept something beside itself, so its data is still looked at.
    private static func isProduct(_ folder: URL) -> Bool {
        guard ["bin", "obj"].contains(folder.lastPathComponent) else { return false }
        let beside = (try? FileManager.default.contentsOfDirectory(atPath: folder.deletingLastPathComponent().path)) ?? []
        return beside.contains { name in [".csproj", ".fsproj", ".vbproj"].contains { name.hasSuffix($0) } }
    }
    private static func isData(_ name: String) -> Bool {
        let n = name.lowercased()
        return n.hasPrefix(".env") || n.hasPrefix("secrets") || [".db", ".sqlite", ".sqlite3", ".mdf", ".pfx", ".pem", ".key", ".user"].contains { n.hasSuffix($0) }
    }
    private static func isMadeByTools(_ name: String) -> Bool { WorktreeScanner.isToolFile(name) || name.hasSuffix(".cache") }
}
