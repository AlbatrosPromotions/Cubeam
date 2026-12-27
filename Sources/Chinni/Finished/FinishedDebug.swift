#if DEBUG
import AppKit
import ChinniCore
import SwiftUI

/// Trying out the whole way without a menu bar item and without a window.
enum FinishedDebug {
    static var play: String? { ProcessInfo.processInfo.environment["CHINNI_FINISHED"] }
    private static let began = Date.now
    static func say(_ s: String) { FileHandle.standardError.write(Data((String(format: "%7.1f  ", Date.now.timeIntervalSince(began)) + s + "\n").utf8)) }

    /// `CHINNI_FINISHED="free 13; until room 60; list; yes; until done 60; undo; until back 60"`, with `CHINNI_SANDBOX` and with `CHINNI_STORE` for settings of its own.
    /// `watch 900` only looks on and says what would be asked. Without a sandbox nothing can be erased: the main program refuses.
    @MainActor static func run(_ play: String) -> Never {
        let g = FinishedGuard(), store = g.store
        var free: Int64?, last = ""
        g.show = { say("window: \(words(g))") }
        g.hide = { say("window closed, icon \(g.isApart ? "apart" : "whole")") }
        g.changed = { let now = g.isApart ? "apart" : "whole"; if now != last { last = now; say("icon \(now)") } }
        Task { @MainActor in
            let ticking = Task { while !Task.isCancelled { g.tick(free: free ?? DiskSpace.current(at: .homeDirectory)?.free); try? await Task.sleep(for: .seconds(20)) } }
            for step in play.split(separator: ";").map({ $0.split(separator: " ").map(String.init) }) where !step.isEmpty {
                let number = step.last.flatMap(Double.init) ?? 0
                switch step[0] {
                case "on": store.isOn = true; g.reload()
                case "set":
                    for w in step.dropFirst() {
                        let on = !w.hasPrefix("-")
                        switch w.trimmingCharacters(in: ["-"]) { case "asks": store.asks = on; case "merged": store.goesWhenMerged = on; case "room": store.tellsRoom = on; default: store.limit = Int(w) ?? 15 }
                    }
                    g.reload()
                case "free": free = Int64(number * 1e9); g.tick(free: free)
                case "wait": try? await Task.sleep(for: .seconds(number))
                case "until":
                    let end = Date.now.addingTimeInterval(number)
                    while Date.now < end, kind(g.scene) != step[1] { try? await Task.sleep(for: .milliseconds(100)) }
                    say(kind(g.scene) == step[1] ? "\(step[1]) is here" : "NO \(step[1]) after \(Int(number)) s, but \(kind(g.scene))")
                case "list": g.isList = true
                case "yes": say("yes"); g.yes()
                case "later": say("later"); g.later()
                case "always": say("always"); g.always()
                case "undo": say("undo"); g.undo()
                case "click": say("click on the icon"); g.bringBack()
                case "sh": say("$ " + step.dropFirst().joined(separator: " ")); _ = OwnName.run("/bin/sh", ["-c", step.dropFirst().joined(separator: " ")], limit: 60)
                case "watch": try? await Task.sleep(for: .seconds(number))
                default: say("? \(step[0])")
                }
            }
            ticking.cancel()
            var own = rusage(), children = rusage()
            getrusage(RUSAGE_SELF, &own); getrusage(RUSAGE_CHILDREN, &children)
            func seconds(_ r: rusage) -> Double { Double(r.ru_utime.tv_sec + r.ru_stime.tv_sec) + Double(r.ru_utime.tv_usec + r.ru_stime.tv_usec) / 1e6 }
            say(String(format: "processor: %.1f s here, %.1f s in the main program and git", seconds(own), seconds(children)))
            exit(0)
        }
        RunLoop.main.run()
        exit(0)
    }

    private static func kind(_ s: FinishedGuard.Scene?) -> String {
        switch s { case .room: "room"; case .ask: "ask"; case .onlyHere: "only"; case .busy: "busy"; case .done: "done"; case .back: "back"; case .trouble: "trouble"; case nil: "nothing" }
    }
    @MainActor private static func words(_ g: FinishedGuard) -> String {
        switch g.scene {
        case .room(let word, let free, let o):
            let w = FinishedText.room(word, free: free, o, chosen: g.chosen, withCaches: g.withCaches, isList: g.isList)
            return "\(w.title) / \(w.line) [\(o.works.map { "\($0.name) \(FinishedText.state($0)) \(Format.size(o.sizes.own[$0.path] ?? 0))" }.joined(separator: ", ")); \(FinishedText.names(o.caches)); \(o.unfinished.map { "\($0.name): \(FinishedText.why($0))" }.joined(separator: ", "))]"
        case .ask(let all): let w = FinishedText.ask(all); return "\(w.title) / \(w.line) [\(all.map { "\($0.name) \(FinishedText.state($0))" }.joined(separator: ", "))]"
        case .onlyHere(let one): let w = FinishedText.onlyHere(one); return "\(w.title) / \(w.line)"
        case .busy(let isBack): return isBack ? "bringing back" : "cleaning"
        case .done(let out): let w = FinishedText.done(out); return "\(w.title) / \(w.line) \(out.failed)"
        case .back(let names): let w = FinishedText.back(names); return "\(w.title) / \(w.line)"
        case .trouble(_, let why): return "trouble: \(why)"
        case nil: return "nothing"
        }
    }
}
#endif
