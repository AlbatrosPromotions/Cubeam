import Foundation

/// Which program a trace goes with, and how to know its own code again.
public struct Trace: Sendable, Equatable, Codable {
    public let bundleID: String
    let team: String?, ids: [String], packages: [String]

    func owner() -> OriginContents.Owner { OriginContents.Owner(team: team, ids: Set(ids), packages: Set(packages)) }
    /// The last look: all of it still has to be something that comes back.
    func confirm(_ url: URL, in w: Workspace) throws {
        let now = OriginContents.read(url.path, owner: owner(), home: w.home.path, isPlace: false).pieces
        guard !now.isEmpty, now.allSatisfy({ $0.kind == .renewable }) else { throw SafetyError.changedSinceScan("Içida qayta tiklanmaydigan narsa bor") }
    }
}

/// What happens to everything a program left when it goes: a part goes along, the rest stays and is counted.
public struct OriginLeaving: Sendable {
    /// Comes back by itself, so it may go to the Trash.
    public private(set) var items: [CleanItem] = []
    /// The person's own work, and what nobody can prove anything about.
    public private(set) var stays: [OriginContents.Piece] = []

    /// `witness`: whether to look for objections, which needs a look into the files.
    /// `rulings`: when many programs are asked about, those the judge has made already.
    public static func of(_ id: String, judge: OriginJudge, in w: Workspace, rulings: [OriginRuling]? = nil) -> OriginLeaving {
        var l = OriginLeaving(), taken: [String] = []
        let p = judge.facts.programs.first { $0.id.lowercased() == id }, names = judge.namesToLookFor(), running = OriginWitness.AtWork.now()
        let trace = Trace(bundleID: id, team: p?.team, ids: (p?.ids ?? []).union([id]).sorted(), packages: (p?.packages ?? []).sorted()), owner = trace.owner()
        let all = (rulings ?? judge.rulings()).filter { $0.owner?.id == id }.sorted { $0.path < $1.path }
        func up(_ r: OriginRuling) -> String { (r.path as NSString).deletingLastPathComponent }
        // Folders of which the program certainly has a part. A doubtful part of one is told too, or it would be missing from the sum.
        let its = Set(all.filter { [.app, .leftover, .person].contains($0.verdict) }.map(up)).intersection(judge.units.map(\.path))
        for r in all where !taken.contains(where: { r.path.hasPrefix($0 + "/") }) {
            guard [.app, .leftover, .person, .kept].contains(r.verdict) || r.verdict == .unknown && its.contains(up(r)) else { continue }
            taken.append(r.path)
            var pieces = OriginContents.read(r.path, owner: owner, home: judge.facts.home).pieces
            // Somebody else may need it, or the whole place is the person's: then not even a cache in it goes.
            if ![.app, .leftover].contains(r.verdict) || (judge.objection(to: r.path, going: id, seen: OriginWitness.read(r.path, names: names, atWork: running), ofPerson: false)?.bits ?? 0) >= OriginObjection.doubts {
                pieces = pieces.map { OriginContents.Piece(path: $0.path, kind: $0.kind == .work ? .work : .unknown, reason: $0.kind == .work ? $0.reason : .none, bytes: $0.bytes, files: $0.files) }
            }
            for x in pieces {
                guard x.kind == .renewable else { l.stays.append(x); continue }
                let url = URL(filePath: x.path)
                l.items.append(CleanItem(url: url, kind: .trace(trace), name: url.lastPathComponent, group: .plain(p?.name ?? r.owner!.name), note: x.reason.words, size: x.bytes, verdict: .review))
            }
        }
        return l
    }
}

extension OriginContents.Reason {
    /// In words that need no knowledge of macOS.
    var words: Phrase {
        switch self {
        case .settings, .launcher: "Ilova sozlamalari"
        case .log: "Iş yozuvlari"
        case .ownCode, .ownPackage, .gallery: "Ilovaning öz qismlari"
        default: "Vaqtinça fayllar"
        }
    }
}
