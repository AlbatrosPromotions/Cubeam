import ChinniCore
import Foundation

/// The trial of the algorithm that finds out whose a file is. Not part of the app, and only reads.
/// izchi read <facts.json>   looks at this Mac and writes down the facts
/// izchi keep <memory> [--quiet]   the same, going on from the last time; quietly as in the background
/// izchi apps <memory>        what the page of the apps will show
let arguments = CommandLine.arguments
switch arguments.dropFirst().first {
case "read" where arguments.count > 2, "keep" where arguments.count > 2:
    // "keep" goes on from the memory in the file, "read" begins anew and writes the facts alone.
    let file = URL(filePath: arguments[2]), isKeeping = arguments[1] == "keep"
    let old = isKeeping ? (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(OriginMemory.self, from: $0) } : nil
    let began = Date()
    let step: @Sendable (String) -> Void = {
        var u = rusage(); getrusage(RUSAGE_SELF, &u)
        let cpu = Double(u.ru_utime.tv_sec + u.ru_stime.tv_sec) + Double(u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6
        print("\($0): \(String(format: "%.1f s, processor %.1f s", Date().timeIntervalSince(began), cpu)), memory \(u.ru_maxrss >> 20) MB")
    }
    let memory = try await OriginReader(.live, isLive: true, isWaitedFor: !arguments.contains("--quiet"), step: step).read(after: old)
    try (isKeeping ? JSONEncoder().encode(memory) : JSONEncoder().encode(memory.facts)).write(to: file)
    step("written")
    print("\(memory.facts.programs.count) programs, \(memory.facts.units.count) units; \(memory.work)")
case "judge" where arguments.count > 2:
    let facts = try JSONDecoder().decode(OriginFacts.self, from: Data(contentsOf: URL(filePath: arguments[2])))
    let began = Date(), judge = OriginJudge(facts)
    for r in judge.everything() { print([r.path, r.verdict.rawValue, r.owner?.id ?? "-", r.owner == nil ? "-" : String(format: "%.1f", r.score), r.owner == nil ? "-" : r.traces.map { "\($0.kind)" }.sorted().joined(separator: ",")].joined(separator: "\t")) }
    for g in judge.known().sorted(by: { $0.owner.id < $1.owner.id }) { print(["GHOST", g.owner.id, g.standing, g.into ?? "-", g.owner.name].joined(separator: "\t")) }
    FileHandle.standardError.write(Data("\(Date().timeIntervalSince(began)) s\n".utf8))
case "defend" where arguments.count > 2:
    // For everything that would go: who would miss it?
    let facts = try JSONDecoder().decode(OriginFacts.self, from: Data(contentsOf: URL(filePath: arguments[2])))
    let judge = OriginJudge(facts), names = judge.namesToLookFor(), began = Date(), running = OriginWitness.AtWork.now()
    let ready = Date().timeIntervalSince(began); var count = 0, spent: [String: (places: Int, seconds: Double)] = [:]
    for r in judge.rulings() where [.app, .leftover].contains(r.verdict) {
        guard let o = r.owner else { continue }
        let start = Date(), w = OriginWitness.read(r.path, names: names, atWork: running), no = judge.objection(to: r.path, going: o.id, seen: w); count += 1
        print([r.verdict.rawValue, r.path, o.id, String(format: "%.1f", no?.bits ?? 0), no?.who?.id ?? "-", no?.reasons.map(\.rawValue).joined(separator: ",") ?? "-"].joined(separator: "\t"))
        let was = spent[o.id] ?? (0, 0); spent[o.id] = (was.places + 1, was.seconds + Date().timeIntervalSince(start))
    }
    // The person removes one program at a time: that is the wait that matters.
    let each = spent.values.map(\.seconds).sorted()
    FileHandle.standardError.write(Data("one program: middle \(each[each.count / 2]) s, nine of ten under \(each[each.count * 9 / 10]) s, longest \(each.last ?? 0) s; getting ready \(ready) s\n".utf8))
    FileHandle.standardError.write(Data("\(count) places, \(Date().timeIntervalSince(began)) s\n".utf8))
case "contents" where arguments.count > 2:
    // Of everything that belongs to a program: what comes back by itself, what the person made, what nobody can tell.
    let facts = try JSONDecoder().decode(OriginFacts.self, from: Data(contentsOf: URL(filePath: arguments[2])))
    let judge = OriginJudge(facts), rulings = judge.rulings(), began = Date(), ids = Set(rulings.compactMap(\.owner?.id)), here = Set(facts.programs.map { $0.id.lowercased() })
    for id in ids.sorted() {
        guard let l = OriginLeaving.of(id, judge: judge, rulings: rulings) else { continue }
        let state = here.contains(id) ? "app" : "leftover"
        for x in l.goes { print([state, id, x.path, x.path, "renewable", x.reason.rawValue, "\(x.bytes)", "\(x.files)"].joined(separator: "\t")) }
        for x in l.stays { print([state, id, x.path, x.path, x.kind.rawValue, x.reason.rawValue, "\(x.bytes)", "\(x.files)"].joined(separator: "\t")) }
    }
    FileHandle.standardError.write(Data("\(ids.count) programs, \(Date().timeIntervalSince(began)) s\n".utf8))
case "births" where arguments.count > 3:
    // Watches for so many seconds who makes what in places nobody is known for.
    let facts = try JSONDecoder().decode(OriginFacts.self, from: Data(contentsOf: URL(filePath: arguments[2]))), seconds = Double(arguments[3]) ?? 60
    let judge = OriginJudge(facts), sure = Set(judge.rulings().filter { $0.verdict == .app && $0.traces.contains { $0.kind == .proof } || $0.verdict == .macOS }.map(\.path))
    func cost() -> Double { var u = rusage(); getrusage(RUSAGE_SELF, &u); return Double(u.ru_utime.tv_sec + u.ru_stime.tv_sec) + Double(u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6 }
    let watch = OriginBirths(.live, isLive: true, known: sure), before = cost(); watch.start()
    try await Task.sleep(for: .seconds(seconds))
    print("\(watch.births) births, \(watch.looks) looks, processor \(cost() - before) s in \(seconds) s")
    for (place, who) in watch.take().sorted(by: { $0.key < $1.key }) { print(place, who) }
case "apps" where arguments.count > 2:
    // What the page of the apps will show, with the memory in the file.
    let began = Date(), apps = try await AppScanner(.live, runningApps: [], memory: URL(filePath: arguments[2])).scan { _ in }
    for a in apps { print([a.isGone ? "gone" : "here", a.app.name, "\(a.app.size)", "\(a.places)", a.leftovers.map { "\($0.name) \($0.size)" }.joined(separator: "; "), a.stays.map { "\($0.kind.rawValue) \($0.size)" }.joined(separator: "; ")].joined(separator: "\t")) }
    FileHandle.standardError.write(Data("\(apps.count) apps, \(Date().timeIntervalSince(began)) s\n".utf8))
default: print("izchi read | keep | judge | defend | contents | births | apps <file>"); exit(2)
}
