import CoreServices
import Foundation

/// The facts as they were read last, kept on this Mac, so that next time only what changed since is read.
public struct OriginMemory: Codable, Sendable {
    public var facts = OriginFacts()
    /// The last change on the disk that is in the facts. macOS counts and keeps them by itself, also while Cubeam is closed.
    public var event: UInt64 = 0, disk = ""
    /// What each app looked like, to see whether it was updated.
    public var stamps: [String: String] = [:]
    /// What the packages brought, as long as nothing was installed since.
    var packages = Packages()
    /// Who was seen having things open in a place: now, at an earlier reading, or when they were born.
    public var seenOpen: OriginBirths.Seen = [:]
    /// Names that came up since the code of the apps was last searched for names.
    public var waiting: Set<String> = []
    /// When everything was read from the beginning.
    public var whole = Date.distantPast
    /// What the last reading had to do.
    public var work = Work()
    public struct Work: Codable, Sendable { public var changes = 0, units = 0, apps = 0, names = 0; public var isWhole = true }
    public init() {}
}

/// Asks macOS which folders changed since a moment it numbered. Nothing has to run in between.
enum FileEvents {
    static var now: UInt64 { FSEventsGetCurrentEventId() }
    /// Changes when macOS starts to count anew: then the old number means nothing.
    static func disk(of path: String) -> String {
        var st = stat()
        guard stat(path, &st) == 0, let id = FSEventsCopyUUIDForDevice(st.st_dev) else { return "" }
        return CFUUIDCreateString(nil, id) as String
    }

    private final class Heard: @unchecked Sendable { var folders: Set<String> = [], isBroken = false; let done = DispatchSemaphore(value: 0) }

    /// nil when macOS cannot tell, and everything has to be read again.
    static func folders(under roots: [String], since id: UInt64, wait seconds: Double = 30) -> Set<String>? {
        let heard = Heard()
        var context = FSEventStreamContext(version: 0, info: Unmanaged.passUnretained(heard).toOpaque(), retain: nil, release: nil, copyDescription: nil)
        let hear: FSEventStreamCallback = { _, info, count, paths, flags, _ in
            let heard = Unmanaged<Heard>.fromOpaque(info!).takeUnretainedValue(), list = paths.assumingMemoryBound(to: UnsafePointer<CChar>.self)
            for i in 0..<count {
                let f = Int(flags[i])
                if f & kFSEventStreamEventFlagHistoryDone != 0 { heard.done.signal(); continue }
                if f & (kFSEventStreamEventFlagUserDropped | kFSEventStreamEventFlagKernelDropped | kFSEventStreamEventFlagEventIdsWrapped) != 0 { heard.isBroken = true }
                var path = String(cString: list[i]); while path.count > 1, path.hasSuffix("/") { path.removeLast() }
                heard.folders.insert(path)
            }
        }
        guard let stream = FSEventStreamCreate(nil, hear, &context, roots as CFArray, id, 0, FSEventStreamCreateFlags(kFSEventStreamCreateFlagNoDefer)) else { return nil }
        FSEventStreamSetDispatchQueue(stream, DispatchQueue(label: "origin.events", qos: .utility))
        guard FSEventStreamStart(stream) else { FSEventStreamInvalidate(stream); FSEventStreamRelease(stream); return nil }
        let isDone = heard.done.wait(timeout: .now() + seconds) == .success
        FSEventStreamStop(stream); FSEventStreamInvalidate(stream); FSEventStreamRelease(stream)
        return isDone && !heard.isBroken ? heard.folders : nil
    }
}

/// Folders in which something changed, and all folders above them.
struct Touched: Sendable {
    private let above: Set<String>, sorted: [String]
    init(_ folders: Set<String>) {
        var all: Set<String> = []; all.reserveCapacity(folders.count * 2)
        for f in folders {
            var s = f[...]
            while s.utf8.count > 1, all.insert(String(s)).inserted, let cut = s.utf8.lastIndex(of: 47) { s = s[..<cut] }
        }
        above = all; sorted = folders.sorted()
    }
    /// Nothing in it changed, and it is the same thing: a file by itself has no folder of its own that would tell.
    func spares(_ u: OriginFacts.Unit) -> Bool {
        var st = stat()
        return !above.contains(u.path) && lstat(u.path, &st) == 0 && u.changed == Date(timeIntervalSince1970: Double(st.st_mtimespec.tv_sec)) && u.born == Date(timeIntervalSince1970: Double(st.st_birthtimespec.tv_sec))
    }
    func folders(in path: String) -> [String] {
        var low = 0, high = sorted.count
        while low < high { let mid = (low + high) / 2; if sorted[mid] < path { low = mid + 1 } else { high = mid } }
        var out: [String] = []
        while low < sorted.count, sorted[low].hasPrefix(path), out.count < 400 { if sorted[low] == path || sorted[low].hasPrefix(path + "/") { out.append(sorted[low]) }; low += 1 }
        return out
    }
}

/// A person's own data inside a program's folder: databases and disks of virtual machines. Only names are looked at.
enum Treasure {
    private static let names = ["ibdata1": "MySQL", "mysql.ibd": "MySQL", "PG_VERSION": "PostgreSQL", "WiredTiger": "MongoDB", "dump.rdb": "Redis", "appendonly.aof": "Redis", "diffdisk": "disk", "datadisk": "disk", "Docker.raw": "disk"]
    private static let endings: Set<String> = ["vmdk", "vdi", "qcow2", "vhd", "vhdx", "hdd", "pvm", "utm", "vmwarevm", "sparsebundle", "sparseimage", "photoslibrary", "keychain-db", "kdbx", "raw"]

    static func find(in root: String, levels: Int = 7) -> [String: String] {
        var found: [String: String] = [:], queue = [(path: root, level: 0)], next = 0, seen = 0
        while next < queue.count, seen < 30_000, found.count < 6 {
            let (path, level) = queue[next]; next += 1
            guard let folder = opendir(path) else { continue }
            defer { closedir(folder) }
            while let e = readdir(folder) {
                let isFolder = e.pointee.d_type == DT_DIR
                let name = withUnsafePointer(to: &e.pointee.d_name) { $0.withMemoryRebound(to: CChar.self, capacity: Int(e.pointee.d_namlen) + 1) { String(cString: $0) } }
                if name == "." || name == ".." { continue }
                seen += 1
                func note(_ x: String, _ kind: String) { found[x == root ? "." : String(x.dropFirst(root.count + 1))] = kind }
                if let kind = names[name] { note(path, kind) }
                else if let dot = name.lastIndex(of: "."), endings.contains(name[name.index(after: dot)...].lowercased()) {
                    var st = stat()
                    if isFolder || lstat(path + "/" + name, &st) == 0 && st.st_size > 64 << 20 { note(path + "/" + name, "disk") }
                }
                if isFolder, level < levels, name != "node_modules", name != ".git" { queue.append((path + "/" + name, level + 1)) }
            }
        }
        return found
    }
}
