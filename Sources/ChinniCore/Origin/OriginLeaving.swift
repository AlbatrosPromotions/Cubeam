import Foundation

/// Some of what a program left all over the disk, which program that is, and how to know its own code again.
public struct Trace: Sendable, Equatable, Codable {
    struct Part: Sendable, Equatable, Codable { var path: String, size: Int64 }
    /// What a part is for, in words that need no knowledge of macOS.
    public enum Sort: String, Sendable, Codable, CaseIterable { case files, settings, logs, code, all }

    public let bundleID: String, sort: Sort
    /// The program itself is not on this Mac any more.
    public let isGone: Bool
    let team: String?, ids: [String], packages: [String]
    var parts: [Part]
    public var count: Int { parts.count }
    var id: String { "/traces/\(bundleID)/\(sort.rawValue)" }

    func owner() -> OriginContents.Owner { OriginContents.Owner(team: team, ids: Set(ids), packages: Set(packages)) }
    /// The last look: all of it still has to be something that comes back.
    static func confirm(_ url: URL, of owner: OriginContents.Owner, in w: Workspace) throws {
        let now = OriginContents.read(url.path, owner: owner, home: w.home.path, isPlace: false).pieces
        guard !now.isEmpty, now.allSatisfy({ $0.kind == .renewable }) else { throw SafetyError.changedSinceScan("Içida qayta tiklanmaydigan narsa bor") }
    }
    func with(_ parts: [Part], _ sort: Sort? = nil) -> Trace { Trace(bundleID: bundleID, sort: sort ?? self.sort, isGone: isGone, team: team, ids: ids, packages: packages, parts: parts) }
}

/// What an app does not take along when it goes, told so that nobody has to find it by chance.
public struct Stay: Sendable, Equatable, Codable, Identifiable {
    /// `work`: made by the person. `unknown`: nobody can prove that it comes back. `locked`: comes back, but only an administrator can move it.
    /// `closed`: nobody has looked inside, because macOS would ask the person about every such folder.
    public enum Kind: String, Sendable, Codable, CaseIterable { case work, unknown, locked, closed }
    public var id: Kind { kind }
    public let kind: Kind, size: Int64
    /// Where most of it lies.
    public let place: URL
}

/// What happens to everything a program left when it goes: a part goes along, the rest stays and is counted.
public struct OriginLeaving: Sendable {
    public let id: String, name: String, isGone: Bool
    /// Comes back by itself, so it may go to the Trash.
    public private(set) var goes: [OriginContents.Piece] = []
    /// The person's own work, and what nobody can prove anything about.
    public private(set) var stays: [OriginContents.Piece] = []
    private var closed: [String] = []
    private let trace: Trace

    /// What has to be looked into for one program. The judge names all of it at once, and then many can look at the same time.
    struct Errand: Sendable {
        let trace: Trace, name: String
        /// It is in a folder for apps. One that is neither here nor gone lies somewhere else, and what it left is no rubbish.
        let isHere: Bool
        /// `isIts` is false where somebody else may need it, or where the whole place is the person's.
        let places: [(path: String, isIts: Bool)]
    }
    struct Look: Sendable { let path: String, isIts: Bool, isClosed: Bool, pieces: [OriginContents.Piece], seen: OriginWitness? }

    static func errands(_ judge: OriginJudge, _ rulings: [OriginRuling]? = nil, for ids: Set<String>? = nil) -> [Errand] {
        let units = Set(judge.units.map(\.path)), programs = Dictionary(judge.facts.programs.map { ($0.id.lowercased(), $0) }, uniquingKeysWith: { a, _ in a })
        return Dictionary(grouping: (rulings ?? judge.rulings()).filter { $0.owner != nil && ids?.contains($0.owner!.id) != false }, by: { $0.owner!.id }).map { id, all in
            let p = programs[id], all = all.sorted { $0.path < $1.path }
            func up(_ r: OriginRuling) -> String { (r.path as NSString).deletingLastPathComponent }
            // Folders of which the program certainly has a part. A doubtful part of one is told too, or it would be missing from the sum.
            let its = Set(all.filter { [.app, .leftover, .person].contains($0.verdict) }.map(up)).intersection(units)
            var places: [(String, Bool)] = []
            for r in all where !places.contains(where: { r.path.hasPrefix($0.0 + "/") }) {
                guard [.app, .leftover, .person, .kept].contains(r.verdict) || r.verdict == .unknown && its.contains(up(r)) else { continue }
                places.append((r.path, [.app, .leftover].contains(r.verdict)))
            }
            return Errand(trace: Trace(bundleID: id, sort: .all, isGone: all.contains { $0.verdict == .leftover }, team: p?.team, ids: (p?.ids ?? []).union([id]).sorted(), packages: (p?.packages ?? []).sorted(), parts: []),
                          name: p?.name ?? AppNames.spelled(id, all[0].owner!.name, in: places.map(\.0)), isHere: p != nil, places: places)
        }.sorted { $0.trace.bundleID < $1.trace.bundleID }
    }
    /// In the order of the errands. Many hands take one place after another, whosever it is: a few of them hold more than all the others together.
    static func look(_ all: [Errand], _ names: OriginWitness.Names, home: String, guarded: [String] = [], hands: Int = 6, note: @escaping @Sendable (String) -> Void = { _ in }) async throws -> [[Look]] {
        let atWork = OriginWitness.AtWork.now(), owners = try await concurrentMap(all, priority: .userInitiated) { $0.trace.owner() }
        let jobs = all.indices.flatMap { n in all[n].places.map { (n, $0) } }
        let looks = try await concurrentMap(jobs, limit: hands, priority: .userInitiated) { n, p in
            note(p.path)
            return (n, guarded.contains(where: p.path.hasPrefix) ? Look(path: p.path, isIts: p.isIts, isClosed: true, pieces: [], seen: nil) : look(p, owners[n], names, atWork, home))
        }
        var out = [[Look]](repeating: [], count: all.count)
        for (n, l) in looks { out[n].append(l) }
        return out
    }
    private static func look(_ p: (path: String, isIts: Bool), _ owner: OriginContents.Owner, _ names: OriginWitness.Names, _ atWork: [OriginWitness.AtWork], _ home: String) -> Look {
        Look(path: p.path, isIts: p.isIts, isClosed: false, pieces: OriginContents.read(p.path, owner: owner, home: home).pieces, seen: p.isIts ? OriginWitness.read(p.path, names: names, atWork: atWork) : nil)
    }
    static func weigh(_ e: Errand, _ looks: [Look], _ judge: OriginJudge) -> OriginLeaving {
        var l = OriginLeaving(id: e.trace.bundleID, name: e.name, isGone: e.trace.isGone, trace: e.trace)
        for x in looks {
            if x.isClosed { l.closed.append(x.path); continue }
            // Where somebody else may need it not even a cache goes.
            let isFree = x.isIts && x.seen.map { (judge.objection(to: x.path, going: l.id, seen: $0, ofPerson: false)?.bits ?? 0) < OriginObjection.doubts } == true
            for p in x.pieces {
                if isFree, p.kind == .renewable { l.goes.append(p) } else {
                    l.stays.append(OriginContents.Piece(path: p.path, kind: p.kind == .work ? .work : .unknown, reason: p.kind == .work ? p.reason : .none, bytes: p.bytes, files: p.files))
                }
            }
        }
        return l
    }
    private init(id: String, name: String, isGone: Bool, trace: Trace) { self.id = id; self.name = name; self.isGone = isGone; self.trace = trace }

    /// `rulings`: when many programs are asked about, those the judge has made already.
    public static func of(_ id: String, judge: OriginJudge, rulings: [OriginRuling]? = nil) -> OriginLeaving? {
        errands(judge, rulings, for: [id]).first.map { e in
            let names = judge.namesToLookFor(), atWork = OriginWitness.AtWork.now(), owner = e.trace.owner()
            return weigh(e, e.places.map { look($0, owner, names, atWork, judge.facts.home) }, judge)
        }
    }

    /// What the person's own hand can move, as few rows: one for each purpose.
    public func items(isOpen: Bool = false) -> [CleanItem] {
        Trace.Sort.allCases.compactMap { sort in item(goes.filter { $0.reason.sort == sort }, sort, sort.title.text, isOpen) }.sorted { $0.size > $1.size }
    }
    /// All of it as one row, for a program that is not here any more.
    public var whole: CleanItem? { item(goes, .all, name, false) }
    private func item(_ pieces: [OriginContents.Piece], _ sort: Trace.Sort, _ title: String, _ isOpen: Bool) -> CleanItem? {
        let parts = pieces.filter { !Self.isLocked($0.path) }.sorted { ($1.bytes, $0.path) < ($0.bytes, $1.path) }.map { Trace.Part(path: $0.path, size: $0.bytes) }
        guard let first = parts.first else { return nil }
        return CleanItem(url: URL(filePath: first.path), kind: .trace(trace.with(parts, sort)), name: title, group: .plain(name), note: "\(parts.count) ta joyda", size: parts.reduce(0) { $0 + $1.size },
                         verdict: isOpen ? .blocked : .review)
    }
    public var remains: [Stay] {
        Stay.Kind.allCases.compactMap { kind in
            if kind == .closed { return closed.first.map { Stay(kind: .closed, size: 0, place: URL(filePath: $0)) } }
            let own = switch kind { case .work: stays.filter { $0.kind == .work }; case .unknown: stays.filter { $0.kind != .work }; case .locked: goes.filter { Self.isLocked($0.path) }; case .closed: [OriginContents.Piece]() }
            guard let most = own.max(by: { $0.bytes < $1.bytes }) else { return nil }
            return Stay(kind: kind, size: own.reduce(0) { $0 + $1.bytes }, place: URL(filePath: most.path))
        }
    }

    /// Only an administrator could take it from its folder.
    static func isLocked(_ path: String) -> Bool {
        let folder = (path as NSString).deletingLastPathComponent
        var up = stat(), own = stat()
        guard lstat(path, &own) == 0, stat(folder, &up) == 0 else { return false }
        if access(folder, W_OK) != 0 || own.st_mode & S_IFMT == S_IFDIR && access(path, W_OK) != 0 { return true }
        return up.st_mode & S_ISVTX != 0 && own.st_uid != getuid() && up.st_uid != getuid()
    }
}

extension OriginContents.Reason {
    var sort: Trace.Sort {
        switch self {
        case .settings, .launcher: .settings
        case .log: .logs
        case .ownCode, .ownPackage, .gallery: .code
        default: .files
        }
    }
}
extension Stay.Kind {
    public var title: Phrase {
        switch self {
        case .work: "Özingiz yaratgan narsalar"
        case .unknown: "Nimaligi nomaʼlum fayllar"
        case .locked: "macOS parol söraydigan joydagi fayllar"
        case .closed: "Töliq disk ruxsatisiz körinmaydigan papkalar"
        }
    }
}
extension Trace.Sort {
    var title: Phrase {
        switch self {
        case .settings: "Ilova sozlamalari"
        case .logs: "Iş yozuvlari"
        case .code: "Ilovaning öz qismlari"
        case .files, .all: "Vaqtinça fayllar"
        }
    }
}
