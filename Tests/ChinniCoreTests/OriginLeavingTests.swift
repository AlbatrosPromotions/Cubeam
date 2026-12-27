import Foundation
import Testing
@testable import ChinniCore

/// Made-up programs on a made-up Mac, removed for real: what the person made must be there afterwards, byte for byte.
@Suite struct OriginLeavingTests {
    static let id = "com.fakemaker.fakestudio", day = 86_400.0

    /// Everything a person can lose, each in the place where programs really keep such things. The last ones lie where nobody would look for them.
    static let persons: [(what: String, path: String, text: String)] = [
        ("project", "Library/Application Support/\(id)/Library/Users/guest/Projects/Tatil filmi/Project.db", "SQLite format 3 kadrlar"),
        ("database", "Library/Application Support/\(id)/data/mijozlar.sqlite", "SQLite format 3 mijozlar"),
        ("newest entries of a database", "Library/Application Support/\(id)/Store/000003.log", "yangi yozuv"),
        ("export", "Library/Application Support/\(id)/Exports/hisobot.csv", "a;b;c"),
        ("saved game", "Library/Application Support/\(id)/Saves/slot1.sav", "level 14"),
        ("saved game without a folder of its own", "Library/Application Support/\(id)/profile0.dat", "level 15"),
        ("plugin of another maker", "Library/Application Support/\(id)/Plug-Ins/Chorus.bundle/Contents/MacOS/Chorus", "code of somebody else"),
        ("template", "Library/Application Support/\(id)/Templates/Shartnoma.tpl", "Biz, quyida imzo chekuvchilar"),
        ("licence in a file", "Library/Application Support/\(id)/license.lic", "AAAA-BBBB-CCCC"),
        ("licence among settings", "Library/Application Support/\(id)/settings.json", #"{"theme":"dark","licenseKey":"AAAA-BBBB-CCCC-DDDD"}"#),
        ("licence in the preferences", "Library/Preferences/\(id).pro.plist", #"<?xml version="1.0"?><plist version="1.0"><dict><key>SerialNumber</key><string>AAAA-BBBB-CCCC</string></dict></plist>"#),
        ("talk kept as a log", "Library/Application Support/\(id)/logs/doʻstlar.log", "[12:01] <ali> salom\n[12:02] <vali> salom, ishlar qalay\n[12:03] <ali> yaxshi\n"),
        ("talk of another program", "Library/Logs/\(id)/guruh.txt", "2026-12-01 12:01:00\tali\tsalom\n2026-12-01 12:02:00\tvali\tsalom\n"),
        ("record with a name of its own", "Library/Application Support/\(id)/Tajriba 12 mart.log", "3.14;2.71"),
        ("file waiting to be sent", "Library/Application Support/\(id)/Cache/pending uploads/9f3a", "yuborilmagan rasm"),
        ("work not saved before a crash", "Library/Caches/\(id)/Autosave/1.dat", "yarim yozilgan xat"),
        ("document in a cache", "Library/Caches/\(id)/open/Diplom ishi.docx", "PK diplom"),
        ("key in a cache", "Library/Caches/\(id)/id_rsa", "-----BEGIN PRIVATE KEY-----"),
        ("repository in a cache", "Library/Caches/\(id)/scratch/.git/HEAD", "ref: refs/heads/main"),
        ("page's own store", "Library/Application Support/\(id)/IndexedDB/app_0.indexeddb.leveldb/000005.ldb", "eslatmalar"),
        ("something nobody knows", "Library/Application Support/\(id)/xyz.bin", "????"),
    ]
    static let programs: [String] = [
        "Library/Application Support/\(id)/Cache/data_0", "Library/Application Support/\(id)/Code Cache/js/1", "Library/Application Support/\(id)/GPUCache/data_1", "Library/Application Support/\(id)/logs/main.log",
        "Library/Application Support/\(id)/Session Storage/000004.log", "Library/Application Support/\(id)/window-state.json", "Library/Caches/\(id)/Cache.db", "Library/HTTPStorages/\(id)/httpstorages.sqlite",
        "Library/Preferences/\(id).plist", "Library/Saved Application State/\(id).savedState/windows.plist", "Library/Logs/\(id)/a.txt",
    ]
    static let neighbours: [String] = ["Library/Application Support/net.othermaker.other/a.bin", "Library/Caches/net.othermaker.other/Cache.db", "Library/Preferences/net.othermaker.other.plist", "Library/HTTPStorages/net.othermaker.other/a.sqlite", "Documents/Diplom.docx"]

    private func put(_ s: Sandbox, _ path: String, _ text: String) throws {
        let url = s.workspace.home.appending(path: path)
        try s.fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true); try Data(text.utf8).write(to: url)
    }
    private func app(_ s: Sandbox, _ name: String, _ id: String) throws {
        let url = s.root.appending(path: "Applications/\(name).app/Contents")
        try s.fm.createDirectory(at: url.appending(path: "MacOS"), withIntermediateDirectories: true)
        try PropertyListSerialization.data(fromPropertyList: ["CFBundleIdentifier": id, "CFBundleName": name, "CFBundleExecutable": name], format: .xml, options: 0).write(to: url.appending(path: "Info.plist"))
        try Data("#!/bin/sh".utf8).write(to: url.appending(path: "MacOS/\(name)"))
    }
    /// All of it as if used until a month ago: what changed in the last days would be taken for the work of somebody still here.
    private func age(_ s: Sandbox) throws {
        let all = s.fm.enumerator(at: s.workspace.home, includingPropertiesForKeys: nil)!.compactMap { $0 as? URL }
        for (n, url) in all.reversed().enumerated() { let at = Date(timeIntervalSinceNow: (url.path.contains("othermaker") ? -70 : -40) * Self.day + Double(n % 7) * 600); try s.fm.setAttributes([.creationDate: at, .modificationDate: at], ofItemAtPath: url.path) }
    }
    private func town(isHere: Bool) throws -> Sandbox {
        let s = try Sandbox()
        for x in Self.persons { try put(s, x.path, x.text) }
        for x in Self.programs + Self.neighbours { try put(s, x, x.hasSuffix(".plist") ? #"<?xml version="1.0"?><plist version="1.0"><dict><key>theme</key><string>dark</string></dict></plist>"# : x.hasSuffix(".json") ? "{}" : "x \(x)") }
        for x in ["CURRENT", "LOCK", "MANIFEST-000001"] { for d in ["Store", "Session Storage", "IndexedDB/app_0.indexeddb.leveldb"] { try put(s, "Library/Application Support/\(Self.id)/\(d)/\(x)", "x") } }
        try app(s, "Other", "net.othermaker.other"); if isHere { try app(s, "Fakestudio", Self.id) }
        try age(s); return s
    }
    private func contents(_ s: Sandbox, _ paths: [String]) -> [String: Data?] { Dictionary(uniqueKeysWithValues: paths.map { ($0, s.fm.contents(atPath: s.workspace.home.appending(path: $0).path)) }) }

    @Test(arguments: [true, false]) func onlyWhatComesBackGoes(isHere: Bool) async throws {
        let s = try town(isHere: isHere), kept = Self.persons.map(\.path) + Self.neighbours, before = contents(s, kept + Self.programs)
        let judge = OriginJudge(try await OriginReader(s.workspace).read()), l = OriginLeaving.of(Self.id, judge: judge, in: s.workspace)
        #expect(l.items.count >= 6 && !l.stays.isEmpty)
        var removed: [Removed] = []
        for i in l.items { removed.append(try await s.remover().moveToTrash(i)) }
        for x in Self.persons { #expect(contents(s, [x.path])[x.path] == before[x.path], "lost: \(x.what)") }
        for x in Self.neighbours { #expect(contents(s, [x])[x] == before[x], "taken from another: \(x)") }
        for x in Self.programs { #expect(!s.fm.fileExists(atPath: s.workspace.home.appending(path: x).path), "left behind: \(x)") }
        // Everything that stays is told, so that nobody has to find it by chance.
        for x in Self.persons { let p = s.workspace.home.appending(path: x.path).path; #expect(l.stays.contains { p == $0.path || p.hasPrefix($0.path + "/") }, "not told: \(x.what)") }
        for r in removed.reversed() { try s.remover().putBack(r) }
        #expect(contents(s, kept + Self.programs) == before)
    }
    /// Between the list and the click the person may save something, or open the program.
    @Test func theLastLookSeesWhatCameSince() async throws {
        let s = try town(isHere: true), judge = OriginJudge(try await OriginReader(s.workspace).read()), l = OriginLeaving.of(Self.id, judge: judge, in: s.workspace)
        let cache = try #require(l.items.first { $0.url.path.hasSuffix("/Code Cache") })
        await #expect(throws: SafetyError.appIsRunning) { try await s.remover(running: [Self.id]).moveToTrash(cache) }
        try put(s, "Library/Application Support/\(Self.id)/Code Cache/Diplom ishi.docx", "PK")
        await #expect(throws: SafetyError.self) { try await s.remover().moveToTrash(cache) }
        #expect(s.fm.fileExists(atPath: cache.url.path + "/js/1"))
    }
    @Test func nothingOutsideTheProgramsPlacesMayGo() async throws {
        let s = try town(isHere: true), trace = Trace(bundleID: Self.id, team: nil, ids: [Self.id], packages: [])
        try put(s, ".ssh/a.log", "x"); try put(s, "Projects/logs/a.log", "x"); try put(s, "Library/Caches/com.apple.x/a", "x"); try put(s, "Library/Keychains/a.log", "x")
        for p in ["Library/Caches", "Library", ".ssh/a.log", "Projects/logs", "Library/Caches/com.apple.x", "Library/Keychains/a.log", "Library/Application Support"] {
            await #expect(throws: SafetyError.self, "\(p)") { try await s.remover().moveToTrash(CleanItem(url: s.workspace.home.appending(path: p), kind: .trace(trace), name: "x", group: "Ilovalar", size: 1, verdict: .review)) }
        }
        // A link inside a cache goes as a link; what it leads to stays.
        try s.fm.createSymbolicLink(at: s.workspace.home.appending(path: "Library/Caches/\(Self.id)-link"), withDestinationURL: s.workspace.home.appending(path: "Documents"))
        await #expect(throws: SafetyError.self) { try await s.remover().moveToTrash(CleanItem(url: s.workspace.home.appending(path: "Library/Caches/\(Self.id)-link"), kind: .trace(trace), name: "x", group: "Ilovalar", size: 1, verdict: .review)) }
        #expect(s.fm.fileExists(atPath: s.workspace.home.appending(path: "Documents/Diplom.docx").path))
    }
    /// A program that carries files to a server keeps those not sent yet in what it calls its cache.
    @Test(arguments: ["com.fakemaker.fakestudio.fileprovider", "com.fakemaker.fakestudio"]) func theStoreOfACourierIsNoCache(part: String) throws {
        let s = try Sandbox(), place = "Library/Application Support/\(Self.id)"
        try put(s, place + "/content_cache/d1/77", "yuborilmagan"); try put(s, "Library/Caches/\(Self.id)/a", "x")
        let isCourier = part.hasSuffix("fileprovider"), owner = OriginContents.Owner(team: nil, ids: [Self.id, part]), home = s.workspace.home.path
        #expect(OriginContents.read(home + "/" + place, owner: owner, home: home).pieces.map(\.kind) == [isCourier ? .unknown : .renewable])
        #expect(OriginContents.read(home + "/Library/Caches/\(Self.id)", owner: owner, home: home).pieces.map(\.kind) == [.renewable])
    }
    @Test(arguments: [true, false]) func aFetchedUpdateIsNoUnsentFile(isUpdate: Bool) throws {
        let s = try Sandbox(), place = "Library/Application Support/Caches/fakestudio-updater", home = s.workspace.home.path
        try put(s, place + "/pending/fakestudio-2.zip", "PK"); if isUpdate { try put(s, place + "/pending/update-info.json", "{}") }
        #expect(OriginContents.read(home + "/" + place, owner: OriginContents.Owner(team: nil, ids: [Self.id]), home: home).pieces.map(\.kind) == [isUpdate ? .renewable : .unknown])
    }
    /// What the shop's own list names comes back; what somebody wrote or changed does not, whatever it is called.
    @Test(arguments: ["listed", "own", "changed"]) func aPlugInOfAnEditor(_ how: String) throws {
        let s = try Sandbox(), place = "Library/Application Support/Fakemaker/Fakestudio1.2", home = s.workspace.home.path, plugin = home + "/" + place + "/plugins/Chorus", id = how == "own" ? "uz.ali.chorus" : "com.othermaker.chorus"
        try put(s, place + "/plugins/Chorus/META-INF/plugin.xml", "<idea-plugin><id>\(id)</id></idea-plugin>"); try put(s, place + "/plugins/Chorus/lib/a.txt", "x")
        try put(s, place + "/updatedBrokenPlugins.db", "\u{0}\u{5}1.2.3\u{0}\u{15}com.othermaker.chorus")
        let zip = Process(); zip.executableURL = URL(filePath: "/usr/bin/tar"); zip.currentDirectoryURL = URL(filePath: plugin); zip.arguments = ["--format", "zip", "-cf", "lib/chorus.jar", "META-INF"]; try zip.run(); zip.waitUntilExit()
        try s.fm.removeItem(atPath: plugin + "/META-INF")
        if how == "changed" { try s.fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: 9000)], ofItemAtPath: plugin + "/lib/a.txt") }
        #expect(OriginContents.read(plugin, owner: OriginContents.Owner(team: nil, ids: [Self.id]), home: home, isPlace: false).pieces.map(\.kind) == [how == "listed" ? .renewable : .unknown])
    }
    /// An installer or a package without its maker's seal may be the only one there is.
    @Test func whatNobodySealedStays() throws {
        let s = try Sandbox(), place = "Library/Application Support/\(Self.id)", home = s.workspace.home.path
        try put(s, place + "/old/setup.pkg", "xar! no seal here, only a name of the right kind"); try put(s, place + "/old/com.fakemaker.template-1.0.0.tgz", "packed by hand")
        #expect(OriginContents.read(home + "/" + place, owner: OriginContents.Owner(team: "AAAAAAAAAA", ids: [Self.id]), home: home).pieces.map(\.kind) == [.unknown])
    }
    /// An extension comes back from the gallery only as it was there.
    @Test func anExtensionTheyChangedStays() throws {
        let s = try Sandbox(), place = "Library/Application Support/\(Self.id)/extensions", home = s.workspace.home.path, owner = OriginContents.Owner(team: nil, ids: [Self.id])
        for n in ["a.same-1.0", "b.changed-1.0", "c.own-1.0"] {
            try put(s, "\(place)/\(n)/package.json", n.hasPrefix("c") ? #"{"name":"own"}"# : #"{"name":"x","__metadata":{"source":"gallery","publisherId":"1"}}"#); try put(s, "\(place)/\(n)/main.js", "x")
        }
        try s.fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: 2 * Self.day)], ofItemAtPath: "\(home)/\(place)/b.changed-1.0/main.js")
        let kinds = Dictionary(uniqueKeysWithValues: OriginContents.read(home + "/" + place, owner: owner, home: home).pieces.map { (($0.path as NSString).lastPathComponent, $0.kind) })
        #expect(kinds == ["a.same-1.0": .renewable, "b.changed-1.0": .unknown, "c.own-1.0": .unknown])
    }
}
