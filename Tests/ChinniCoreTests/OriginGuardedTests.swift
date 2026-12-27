import Foundation
import Testing
@testable import ChinniCore

/// Parts of an app that only an administrator may move: Finder asks for the password once, and without it nothing changes.
/// Folders closed to writing stand here for those of the administrator. No window of macOS ever opens.
@Suite struct OriginGuardedTests {
    static let id = "com.fakemaker.fakestudio", second = "net.othermaker.other"
    static let launchers = "Library/LaunchAgents"
    static func launcher(_ id: String) -> String { "\(launchers)/\(id).updater.plist" }

    /// What macOS was asked to move, and how often.
    final class Asked: @unchecked Sendable {
        private let lock = NSLock(); private var all: [[String]] = []
        func note(_ urls: [URL]) { lock.withLock { all.append(urls.map(\.path)) } }
        var times: [[String]] { lock.withLock { all } }
    }
    enum Person { case agrees, declines, onlyApps }

    private func put(_ s: Sandbox, _ path: String, _ text: String) throws {
        let url = s.workspace.home.appending(path: path)
        try s.fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true); try Data(text.utf8).write(to: url)
    }
    private func bundle(_ s: Sandbox, _ name: String) -> URL { s.root.appending(path: "Applications/\(name).app") }
    private func app(_ s: Sandbox, _ name: String, _ id: String) throws {
        let url = bundle(s, name).appending(path: "Contents")
        try s.fm.createDirectory(at: url.appending(path: "MacOS"), withIntermediateDirectories: true)
        try PropertyListSerialization.data(fromPropertyList: ["CFBundleIdentifier": id, "CFBundleName": name, "CFBundleExecutable": name], format: .xml, options: 0).write(to: url.appending(path: "Info.plist"))
        try Data("#!/bin/sh".utf8).write(to: url.appending(path: "MacOS/\(name)"))
        try put(s, Self.launcher(id), #"<?xml version="1.0"?><plist version="1.0"><dict><key>Label</key><string>\#(id).updater</string><key>ProgramArguments</key><array><string>\#(url.path)/MacOS/\#(name)</string></array></dict></plist>"#)
        for x in ["Library/Caches/\(id)/Cache.db", "Library/HTTPStorages/\(id)/httpstorages.sqlite"] { try put(s, x, "x") }
        try put(s, "Library/Preferences/\(id).plist", #"<?xml version="1.0"?><plist version="1.0"><dict><key>theme</key><string>dark</string></dict></plist>"#)
    }
    /// Two apps, each with a launcher in one closed folder. `closed`: the apps themselves belong to the administrator too.
    private func town(closed: Bool = false, isHere: Bool = true) throws -> Sandbox {
        let s = try Sandbox()
        try app(s, "Fakestudio", Self.id); try app(s, "Other", Self.second)
        if !isHere { try s.fm.removeItem(at: bundle(s, "Fakestudio")) }
        for url in s.fm.enumerator(at: s.workspace.home, includingPropertiesForKeys: nil)!.compactMap({ $0 as? URL }).reversed() {
            let at = Date(timeIntervalSinceNow: (url.path.contains("othermaker") ? -70 : -40) * 86_400); try s.fm.setAttributes([.creationDate: at, .modificationDate: at], ofItemAtPath: url.path)
        }
        chmod(s.workspace.home.appending(path: Self.launchers).path, 0o555)
        if closed { for n in ["Fakestudio", "Other"] { chmod(bundle(s, n).path, 0o555) } }
        return s
    }
    private func open(_ s: Sandbox) { for p in [s.workspace.home.appending(path: Self.launchers), bundle(s, "Fakestudio"), bundle(s, "Other")] { chmod(p.path, 0o755) } }
    private func remover(_ s: Sandbox, _ asked: Asked, _ person: Person = .agrees, running: Set<String> = []) -> Remover {
        var w = s.workspace; let agrees = w.asking
        w.asking = Asking { urls in
            asked.note(urls)
            switch person {
            case .agrees: return await agrees.move(urls)
            case .declines: return ([:], NSError(domain: NSCocoaErrorDomain, code: NSUserCancelledError))
            case .onlyApps: return (await agrees.move(urls.filter { $0.pathExtension == "app" }).moved, NSError(domain: NSCocoaErrorDomain, code: NSFileWriteNoPermissionError))
            }
        }
        return Remover(w, git: nil, runningApps: { running })
    }
    private func apps(_ s: Sandbox) async throws -> [InstalledApp] { try await AppScanner(s.workspace, runningApps: []).scan { _ in } }
    private func guarded(_ a: InstalledApp) -> CleanItem? { ([a.app] + a.leftovers).first { if case .trace(let t) = $0.kind { t.sort == .guarded } else { false } } }
    private func exists(_ s: Sandbox, _ path: String) -> Bool { s.fm.fileExists(atPath: s.workspace.home.appending(path: path).path) }

    @Test(arguments: [true, false]) func theyHaveARowOfTheirOwn(isHere: Bool) async throws {
        let s = try town(isHere: isHere); defer { open(s) }
        let a = try #require(try await apps(s).first { $0.bundleID == Self.id }), row = try #require(guarded(a)), place = s.workspace.home.appending(path: Self.launcher(Self.id)).path
        #expect(row.places == [place] && row.asksPassword && row.verdict == .review && !row.preselected && a.isGone == !isHere)
        #expect(!([a.app] + a.leftovers).contains { $0.id != row.id && ($0.asksPassword || $0.places.contains(place)) })
        // It goes with the app by one tick, and can be left out. Alone it does not go while the app stays.
        #expect(a.parts.contains(row) && row.goesOnlyWith == (isHere ? Self.id : nil))
        #expect(!row.comesBack && !s.remover().comesBack(row))
        // The assistant never makes macOS ask for a password.
        var f = Finding.Source(home: s.workspace.home); f.apps = [a]
        #expect(!Choice.of(f, now: .now).contains { $0.items.contains(where: \.asksPassword) })
    }
    /// The launcher is all that is left of it.
    @Test func onlyTheyAreLeft() async throws {
        let s = try town(isHere: false); defer { open(s) }
        let a = try #require(try await apps(s).first { $0.bundleID == Self.id })
        for i in a.parts where !i.asksPassword { _ = try await s.remover().moveToTrash(i) }
        let later = try #require(try await apps(s).first { $0.bundleID == Self.id })
        #expect(later.isGone && later.app.asksPassword && later.leftovers.isEmpty && !later.isOnlyMemory && later.app.name == a.app.name)
        let asked = Asked(), r = try await remover(s, asked).moveToTrash(later.app)
        #expect(asked.times.count == 1 && r.refused == nil && !exists(s, Self.launcher(Self.id)) && exists(s, Self.launcher(Self.second)))
    }

    @Test(arguments: [true, false]) func oneQuestionForAll(closed: Bool) async throws {
        let s = try town(closed: closed), all = try await apps(s), asked = Asked(), r = remover(s, asked); defer { open(s) }
        let items = CleanItem.inOrder(all.flatMap { [$0.app] + $0.leftovers }), asking = items.filter(\.asksPassword)
        #expect(asking.count == (closed ? 4 : 2) && all.count == 2)
        // The apps go first, then what macOS asks for, then the rest.
        #expect(items.firstIndex { $0.asksPassword } == (closed ? 0 : 2) && Set(items.map(\.id)) == Set(all.flatMap { [$0.app] + $0.leftovers }.map(\.id)))
        for i in items where !i.asksPassword { if case .application = i.kind { _ = try await r.moveToTrash(i) } }
        let went = await r.moveToTrash(asking: asking).map { try? $0.get() }
        #expect(asked.times.count == 1 && Set(asked.times[0]) == Set(asking.flatMap(\.places)) && went.allSatisfy { $0 != nil && $0!.refused == nil && $0!.isThere })
        for i in items where !i.asksPassword { if case .trace = i.kind { #expect(try await r.moveToTrash(i).refused == nil) } }
        #expect(asked.times.count == 1 && ![Self.id, Self.second].contains { exists(s, Self.launcher($0)) || exists(s, "Library/Preferences/\($0).plist") })
        #expect(!["Fakestudio", "Other"].contains { s.exists(bundle(s, $0)) })
    }
    /// The window of macOS was closed without a password.
    @Test func withoutThePasswordNothingChanges() async throws {
        let s = try town(closed: true), a = try #require(try await apps(s).first { $0.bundleID == Self.id }), row = try #require(guarded(a)), asked = Asked(); defer { open(s) }
        for x in await remover(s, asked, .declines).moveToTrash(asking: [a.app, row]) { #expect(throws: SafetyError.noPassword) { try x.get() } }
        #expect(asked.times.count == 1 && exists(s, Self.launcher(Self.id)) && s.exists(bundle(s, "Fakestudio")) && RemovalFailure(item: row, SafetyError.noPassword).canRetry)
        // Asked once more, and now given.
        #expect(await remover(s, asked).moveToTrash(asking: [a.app, row]).allSatisfy { (try? $0.get()) != nil } && !exists(s, Self.launcher(Self.id)))
    }
    /// What moved is told as moved and what did not as left, whatever macOS says of the whole.
    @Test func someOfItMoved() async throws {
        let s = try town(closed: true), a = try #require(try await apps(s).first { $0.bundleID == Self.id }), row = try #require(guarded(a)); defer { open(s) }
        let went = await remover(s, Asked(), .onlyApps).moveToTrash(asking: [a.app, row])
        #expect(try went[0].get().isThere && !s.exists(bundle(s, "Fakestudio")) && exists(s, Self.launcher(Self.id)))
        #expect(throws: SafetyError.noPermission) { try went[1].get() }
    }
    /// No question about what may not go: the app stays, or is open.
    @Test func nothingIsAskedInVain() async throws {
        let s = try town(closed: true), a = try #require(try await apps(s).first { $0.bundleID == Self.id }), row = try #require(guarded(a)), asked = Asked(); defer { open(s) }
        await #expect(throws: SafetyError.changedSinceScan(Trace.onlyWithItsApp)) { try await remover(s, asked).moveToTrash(row) }
        for x in await remover(s, asked, running: [Self.id]).moveToTrash(asking: [a.app, row]) { #expect(throws: SafetyError.appIsRunning) { try x.get() } }
        // A list that names a place which is no program's.
        let foreign = CleanItem(url: s.workspace.home.appending(path: "Documents/a"), kind: .trace(Trace(Self.id, [s.workspace.home.appending(path: "Documents/a").path]).with([.init(path: s.workspace.home.appending(path: "Documents/a").path, size: 1)], .guarded)), name: "x", group: "Ilovalar", size: 1, verdict: .review)
        try s.file("Documents/a")
        await #expect(throws: SafetyError.outsideAllowedArea) { try await remover(s, asked).moveToTrash(foreign) }
        #expect(asked.times.isEmpty && exists(s, Self.launcher(Self.id)) && s.exists(bundle(s, "Fakestudio")))
    }
    /// The way back into a closed folder is Finder's.
    @Test func finderPutsItBack() async throws {
        let s = try town(isHere: false), a = try #require(try await apps(s).first { $0.bundleID == Self.id }), row = try #require(guarded(a)), r = remover(s, Asked()); defer { open(s) }
        let went = try await r.moveToTrash(row)
        #expect(throws: SafetyError.lockedPlace) { try r.putBack(went) }
        #expect(went.isThere)
        open(s); try r.putBack(went); #expect(exists(s, Self.launcher(Self.id)))
    }
    /// What Finder answers, understood in any language of the Mac.
    @Test func whatFinderAnswers() throws {
        #expect(Asking.code(in: "0:12: execution error: Получена ошибка от приложения «Finder»: Отменено пользователем. (-128)\n") == -128 && Asking.code(in: "no number") == nil)
        func why(_ n: Int) -> SafetyError { Asking.why(NSError(domain: NSOSStatusErrorDomain, code: n)) }
        #expect(why(-128) == .noPassword && why(-1743) == .noFinder && why(-5000) == .noPermission && Asking.why(nil) == .noPermission)
        // Of three, two moved, one of them under another name. The third is where it was.
        let s = try Sandbox(), from = try ["a/x.plist", "b/x.plist", "c/y"].map { try s.file($0) }, marks = from.map { FileMark($0) }, trash = s.root.appending(path: "Trash")
        try s.fm.createDirectory(at: trash, withIntermediateDirectories: true)
        let to = [trash.appending(path: "x.plist"), trash.appending(path: "x 00.14.plist")]
        for n in 0...1 { try s.fm.moveItem(at: from[n], to: to[n]) }
        #expect(Asking.matched(from, marks, [to[1], to[0]], trash: trash) == [from[0]: to[0], from[1]: to[1]])
        // Finder told nothing, as after a cancelled move: the usual place.
        #expect(Asking.matched([from[0]], [marks[0]], [], trash: trash) == [from[0]: to[0]])
    }
}
