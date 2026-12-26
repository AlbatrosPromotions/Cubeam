import ChinniCore
import Foundation

/// The trial of the algorithm that finds out whose a file is. Not part of the app, and only reads.
/// izchi read <facts.json>   looks at this Mac and writes down the facts
/// izchi old                 what the app's present way finds, for comparison
let arguments = CommandLine.arguments
switch arguments.dropFirst().first {
case "read" where arguments.count > 2:
    let began = Date()
    let step: @Sendable (String) -> Void = {
        var u = rusage(); getrusage(RUSAGE_SELF, &u)
        print("\($0): \(Int(Date().timeIntervalSince(began))) s, processor \(u.ru_utime.tv_sec + u.ru_stime.tv_sec) s, memory \(u.ru_maxrss >> 20) MB")
    }
    let facts = try await OriginReader(.live, isLive: true, step: step).read()
    try JSONEncoder().encode(facts).write(to: URL(filePath: arguments[2]))
    print("\(facts.programs.count) programs, \(facts.units.count) units, \(Date().timeIntervalSince(began)) s")
case "judge" where arguments.count > 2:
    let facts = try JSONDecoder().decode(OriginFacts.self, from: Data(contentsOf: URL(filePath: arguments[2])))
    let began = Date(), judge = OriginJudge(facts)
    for r in judge.everything() { print([r.path, r.verdict.rawValue, r.owner?.id ?? "-", r.owner == nil ? "-" : String(format: "%.1f", r.score), r.owner == nil ? "-" : r.traces.map { "\($0.kind)" }.sorted().joined(separator: ",")].joined(separator: "\t")) }
    for g in judge.known().sorted(by: { $0.owner.id < $1.owner.id }) { print(["GHOST", g.owner.id, g.standing, g.into ?? "-", g.owner.name].joined(separator: "\t")) }
    FileHandle.standardError.write(Data("\(Date().timeIntervalSince(began)) s\n".utf8))
case "old":
    let apps = try await AppScanner(.live, runningApps: []).scan { _ in }
    let rows = apps.map { ["app": [$0.app.url.path], "left": $0.leftovers.map(\.url.path)] }
    print(String(decoding: try JSONEncoder().encode(rows), as: UTF8.self))
default: print("izchi read <facts.json> | old"); exit(2)
}
