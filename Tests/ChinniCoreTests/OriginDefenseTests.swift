import Foundation
import Testing
@testable import ChinniCore

/// The other side: told only which program goes, it has to find who would miss the place.
@Suite struct OriginDefenseTests {
    private let paint = Town.app("com.fakemaker.paint", "Fakepaint"), code = Town.other("com.fakeother.code", "Fakecode")
    private var both: [OriginFacts.Unit] { Town.usual("com.fakemaker.paint", "m1") + Town.usual("com.fakeother.code", "m2", [5, 41, 77]) }
    private let place = "Library/Application Support/Zzplace"
    private func objection(_ units: [OriginFacts.Unit], going id: String = "com.fakemaker.paint", _ see: (inout OriginWitness) -> Void) -> OriginObjection? {
        var w = OriginWitness(); w.files = 10; w.read = 10; see(&w)
        return OriginJudge(Town([paint, code], both + units).facts).objection(to: Town.home + "/" + place, going: id, seen: w)
    }

    @Test func nobodySpeaksUpForWhatIsReallyLeft() {
        let u = Town.unit(place, [0, 30], "m1")
        #expect((objection([u]) { $0.marks = ["m1": 10]; $0.named = ["com.fakemaker.paint": 3] }?.bits ?? 0) < OriginObjection.doubts)
        #expect((objection([u]) { _ in }?.bits ?? 0) < OriginObjection.doubts)
    }
    @Test func itsFilesNameAnotherProgram() throws {
        let u = Town.unit(place, [0, 30], "m1")
        let o = try #require(objection([u]) { $0.named = ["com.fakeother.code": 6, "com.fakemaker.paint": 1] })
        #expect(o.bits >= OriginObjection.keeps && o.who?.id == "com.fakeother.code" && o.reasons == [.named])
        // One that is named less often than the one that goes is only mentioned.
        #expect((objection([u]) { $0.named = ["com.fakeother.code": 1, "com.fakemaker.paint": 6] }?.bits ?? 0) < OriginObjection.doubts)
    }
    @Test func itsFilesCarryAnothersMarks() throws {
        let o = try #require(objection([Town.unit(place, [0, 30], "m1")]) { $0.marks = ["m2": 8, "m1": 2] })
        #expect(o.who?.id == "com.fakeother.code" && o.reasons == [.marked] && o.bits > 1)
    }
    @Test func aProgramIsAtWorkInIt() throws {
        let u = Town.unit(place, [0, 30], "m1")
        let tool = try #require(objection([u]) { $0.atWork = [["/opt/homebrew/bin/zzserver", "/bin/zsh"]] })
        #expect(tool.bits >= OriginObjection.keeps && tool.reasons == [.atWork] && tool.who?.id == "zzserver")
        // Started by an app, it works for that app.
        #expect(objection([u]) { $0.atWork = [["/opt/homebrew/bin/node", "/bin/zsh", "/Applications/Fakecode.app/Contents/MacOS/x"]] }?.who?.id == "com.fakeother.code")
        #expect((objection([u]) { $0.atWork = [["/Applications/Fakepaint.app/Contents/MacOS/x"]] }?.bits ?? 0) < OriginObjection.doubts)
    }
    @Test func aPartGoesByAnothersName() throws {
        let o = try #require(objection([Town.unit(place, [0, 30], "m1", Town.parts(("Fakepaint", [0], "m1"), ("Fakecode", [5], nil)))]) { _ in })
        #expect(o.bits >= OriginObjection.keeps && o.who?.id == "com.fakeother.code" && o.reasons == [.partNamed])
    }
    @Test func anothersSettingsLeadHere() throws {
        var settings = Town.usual("com.fakeother.code", "m2", [5, 41, 77])[0]; settings.path += ".helper"; settings.pointsAt = [place + "/data"]
        let o = try #require(objection([Town.unit(place, [0, 30], "m1"), settings]) { _ in })
        #expect(o.bits >= OriginObjection.keeps && o.who?.id == "com.fakeother.code" && o.reasons == [.pointedAt])
    }
    @Test func whatIsThePersonsOwnStays() throws {
        let u = Town.unit(place, [0, 30], "m1")
        for see in [{ $0.secrets = ["id_ed25519"] }, { $0.works = ["wedding.psd"] }, { $0.repositories = ["x"] }, { $0.isUnreadable = true }] as [(inout OriginWitness) -> Void] {
            let o = try #require(objection([u], see)); #expect(o.bits >= OriginObjection.keeps && o.who == nil)
        }
    }
    @Test func aPlaceThatOutlivedItsProgram() throws {
        let day = Town.start / 86_400, gone = Town.usual("com.fakegone.windy", "m5").map { var u = $0; u.days = [day]; return u }
        var w = OriginWitness(); w.files = 9; w.days = [day: 1, day + 40: 8]
        let judge = OriginJudge(Town([paint], Town.usual(paint.id, "m1", [200, 230, 290]) + gone + [Town.unit(place, [0, 30], "m5")]).facts)
        let o = try #require(judge.objection(to: Town.home + "/" + place, going: "com.fakegone.windy", seen: w))
        #expect(o.bits >= OriginObjection.keeps && o.reasons == [.aliveAfter])
        w.days = [day: 9]
        #expect((judge.objection(to: Town.home + "/" + place, going: "com.fakegone.windy", seen: w)?.bits ?? 0) < OriginObjection.doubts)
    }

    @Test func whatTheWitnessSees() throws {
        let s = try Sandbox(), names = OriginWitness.Names([("com.foo.bar", ["com.foo.bar", "/Foo Bar.app"]), ("com.zoo.aaa", ["com.zoo.aaa"]), ("com.zoo.bbb", ["com.zoo.bbb"]), ("com.zoo.ccc", ["com.zoo.ccc"])])
        let root = s.workspace.home.appending(path: "Library/Application Support/Zz")
        func write(_ name: String, _ data: Data) throws { try s.file("Library/Application Support/Zz/" + name); try data.write(to: root.appending(path: name)) }
        try write("a.json", Data(#"{"by":"Com.Foo.Bar.helper"}"#.utf8))
        try write("wide.bin", "opened /Applications/Foo Bar.app again and again, as it was before; opened once more by the same program, over and over until the end of the day, and then the same thing again on the next one, from the morning on, until nobody asked for it any more. And so on, and on, and on.".data(using: .utf16LittleEndian)!)
        try write("list.txt", Data("com.foo.bar com.zoo.aaa com.zoo.bbb com.zoo.ccc".utf8))
        try write("public.pem", Data("-----BEGIN CERTIFICATE-----".utf8))
        try write("deep/er/plain.txt", Data("nothing".utf8))
        var w = OriginWitness.read(root.path, names: names)
        #expect(w.files == 5 && w.read == 5 && w.named == ["com.foo.bar": 2] && w.secrets.isEmpty && w.works.isEmpty && w.repositories.isEmpty && !w.isUnreadable)
        try write("my.pem", Data("-----BEGIN PRIVATE KEY-----".utf8)); try write("house.blend", Data([1])); try write("code/.git/HEAD", Data("ref".utf8))
        w = .read(root.path, names: names, atWork: [.init(line: ["/x/a"], places: [root.path + "/deep"]), .init(line: ["/x/b"], places: [root.path + "2"])])
        #expect(w.secrets == ["my.pem"] && w.works == ["house.blend"] && w.repositories.count == 1 && w.atWork == [["/x/a"]])
        #expect(chmod(root.path, 0) == 0); defer { chmod(root.path, 0o755) }
        #expect(OriginWitness.read(root.path, names: names).isUnreadable)
    }

    /// What is read again because it changed must give the same facts as reading everything anew.
    @Test func readingOnlyWhatChangedMissesNothing() async throws {
        let s = try Sandbox(), reader = OriginReader(s.workspace)
        for n in 0..<6 { for f in ["Caches", "Application Support"] { for x in ["a", "deep/er/b"] { try s.file("Library/\(f)/com.foo.app\(n)/\(x).txt") } }; try s.file("Library/Preferences/com.foo.app\(n).plist") }
        try await Task.sleep(for: .seconds(1.2))
        var memory = try await reader.read(after: nil)
        #expect(memory.work.isWhole && memory.facts.units.count >= 18)
        // Something new deep inside, a file replaced, one place gone, one come.
        try s.file("Library/Application Support/com.foo.app1/deep/er/more/c.txt"); try s.file("Library/Preferences/com.foo.app2.plist", bytes: 40)
        try s.fm.removeItem(at: s.workspace.home.appending(path: "Library/Caches/com.foo.app3")); try s.file("Library/Caches/com.foo.new/a.txt")
        try s.file("Library/Application Support/com.foo.app4/link.json"); try Data(#"{"at":"~/Library/Caches/com.foo.app5/a.txt"}"#.utf8).write(to: s.workspace.home.appending(path: "Library/Application Support/com.foo.app4/link.json"))
        try await Task.sleep(for: .seconds(1.2))
        memory = try await reader.read(after: memory)
        let anew = try await reader.read()
        #expect(!memory.work.isWhole && memory.work.units < 8, "\(memory.work)")
        func told(_ f: OriginFacts) -> [String: String] {
            var all: [String: String] = [:]
            func look(_ u: OriginFacts.Unit) { all[u.path] = "\(u.looked) \(u.isFolder) \(u.births.sorted()) \(u.changes.sorted()) \(u.pointsAt.sorted()) \(u.changed as Any)"; u.parts.forEach(look) }
            f.units.forEach(look); return all
        }
        #expect(told(memory.facts) == told(anew))
        #expect(told(anew).values.contains { $0.contains("Library/Caches/com.foo.app5/a.txt") })
    }
}

@Suite struct OriginBirthTests {
    /// Whoever has a new file open when it comes to be made it; that is remembered when nothing on the disk tells it any more.
    @Test func theMakerOfANewPlaceIsSeen() async throws {
        let s = try Sandbox(), known = s.workspace.home.appending(path: "Library/Caches/com.known.app").path, place = s.workspace.home.appending(path: "Library/Application Support/Zznew").path
        try s.file("Library/Caches/com.known.app/a"); try s.file("Library/Application Support/other/a")
        let watch = OriginBirths(s.workspace, isLive: false, known: [known])
        #expect(watch.place(of: place + "/deep/er/a.txt") == place && watch.place(of: s.workspace.home.path + "/Projects/a") == nil && watch.place(of: s.workspace.home.path + "/.zz/a") == s.workspace.home.path + "/.zz")
        #expect(watch.place(of: s.workspace.home.path + "/.config/zz/a") == s.workspace.home.path + "/.config/zz")
        watch.start(); try await Task.sleep(for: .seconds(0.5))
        // Another program than the test itself.
        let p = Process(); p.executableURL = URL(filePath: "/bin/bash")
        p.arguments = ["-c", "mkdir -p '\(place)'; exec 3>'\(place)/a.db' 4>'\(known)/b' 5>'\(s.workspace.home.path)/mine.txt'; echo 1 >&3; read -t 3 x"]; p.standardInput = Pipe()
        try p.run(); try await Task.sleep(for: .seconds(1.5)); p.terminate()
        let seen = watch.take()
        #expect(Set(seen.keys) == [place], "\(seen) \(watch.births) \(watch.looks)")
        let who = try #require(seen[place]?.keys.first); #expect(who == "/bin/bash" && watch.take().isEmpty)
        // Kept beyond the next reading, as long as the place is there.
        var memory = try await OriginReader(s.workspace).read(after: nil, births: seen)
        memory = try await OriginReader(s.workspace).read(after: memory)
        #expect(memory.facts.units.first { $0.path == place }?.openBy == [who])
        try s.fm.removeItem(atPath: place)
        #expect(try await OriginReader(s.workspace).read(after: memory).seenOpen.isEmpty)
    }
}
