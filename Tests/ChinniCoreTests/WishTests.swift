import Foundation
import Testing
@testable import ChinniCore

struct WishTests {
    @Test(arguments: WishPhrases.rows)
    func hearsWhatPeopleMean(_ row: WishPhrases.Row) {
        #expect(Wish.of(row.sentence) == row.wish)
    }
}

/// What is answered, on the pretend Mac of the search and with a pretend diary.
struct FindingTests {
    private static let gb: Int64 = 1_000_000_000
    private static func source(free: Int64 = 40, forecast: DiskHistory.Forecast = .steady) -> Finding.Source {
        var s = Finding.Source(home: SearchPhrases.home)
        s.disk = DiskSpace(total: 245 * gb, free: free * gb)
        s.forecast = forecast
        s.items = SearchPhrases.items
        s.apps = SearchPhrases.apps.map { var a = $0; a.opened = a.app.lastUsed; return a }
        var diary = DiskDiary()
        func reading(_ days: Double, _ sizes: [(String, DiskOwner, Int64)]) -> DiskReading {
            let used = sizes.reduce(0) { $0 + $1.2 }
            return DiskReading(at: .now.addingTimeInterval(-days * 86_400), total: 245 * gb, free: (245 - used - 60) * gb, roots: Dictionary(uniqueKeysWithValues: sizes.map { ($0.0, .init(owner: $0.1, size: $0.2 * gb)) }))
        }
        diary.note(reading(3, [("~/Library/Telegram", .program("Telegram"), 3), ("~/Movies", .place("~/Movies"), 10), ("~/Projects", .place("~/Projects"), 5)]), arrivals: [])
        diary.note(reading(0, [("~/Library/Telegram", .program("Telegram"), 7), ("~/Movies", .place("~/Movies"), 40), ("~/Projects", .place("~/Projects"), 5)]), arrivals: [])
        s.diary = diary
        return s
    }
    private static func answer(_ q: String, free: Int64 = 40) throws -> Finding { Finding.of(try #require(Wish.of(q)), source(free: free)) }

    /// What Cubeam itself proposes to ask must never cost anything, in any language.
    @Test func proposedQuestionsAreAnsweredHere() throws {
        let kinds: [Finding.Kind] = [.internet, .hello, .unread, .thanks, .holders(system: 0), .battery(nil), .room(DiskSpace(total: 1, free: 1), .steady), .notFound(""), .shelf(name: "", size: 0), .which(name: "Cache", ["~/Library/Caches/Foo Bar"]), .apps(0, 0), .copies(0, 0), .trash(0), .frees(goal: nil, free: 0, safe: 0, look: 0), .may(.system, name: "", size: 0), .may(.app(nil), name: "", size: 0), .slow(Vitals().diagnosis, restart: nil)]
        for q in Finding.examples + kinds.flatMap({ Finding($0).next }) { for l in Language.allCases {
            #expect(Wish.of(q.text(in: l)) != nil, "\(l): \(q.text(in: l))")
            #expect(l == .uz || q.text(in: l) != q.text(in: .uz), "\(q)")
        } }
    }
    @Test func enoughRoomIsSaidAtOnce() throws {
        let f = try Self.answer("Videoga 30 GB joy kerak")
        // Ten gigabytes would be left, and a Mac needs more than that for itself.
        #expect(f.kind == .enough(goal: 30 * Self.gb, free: 40 * Self.gb, isTight: true) && f.act == .open("junk"))
        #expect(try Self.answer("Videoga 20 GB joy kerak").kind == .enough(goal: 20 * Self.gb, free: 40 * Self.gb, isTight: false))
        #expect(f.safe.isEmpty && f.look.isEmpty)
        // And no list has to be read for it.
        #expect(Wish.need(30 * Self.gb).lists(free: 40 * Self.gb).isEmpty && !Wish.need(50 * Self.gb).lists(free: 40 * Self.gb).isEmpty)
    }
    @Test func nothingMoreThanTheWishIsProposed() throws {
        // 4,35 GB may go without a thought: two finished copies and four caches.
        let little = try Self.answer("42 gb kerak")
        #expect(!little.safe.isEmpty && little.safe.allSatisfy { $0.verdict == .safe } && little.look.isEmpty && little.act == nil)
        let more = try Self.answer("47 gb kerak")
        #expect(!more.look.isEmpty && more.look.allSatisfy { $0.verdict != .safe })
        guard case .frees(_, let free, let safe, let look) = more.kind else { Issue.record("\(more.kind)"); return }
        #expect(free + safe + look >= 47 * Self.gb)
        // What cannot be reached is not promised.
        let far = try Self.answer("200 gb kerak")
        #expect(far.act == .open("map"))
    }
    @Test func whoHoldsTheDisk() throws {
        let f = try Self.answer("Eng köp joyni nima egallagan?")
        #expect(f.bars.map(\.label) == [.owner(.place("~/Movies")), .owner(.program("Telegram")), .owner(.place("~/Projects"))] && f.kind == .holders(system: 60 * Self.gb))
    }
    @Test func theDiaryTellsWhereRoomWent() throws {
        let f = try Self.answer("Joy qayerga ketdi?")
        #expect(f.kind == .grew(.day(DiskHistory.day(), .place("~/Movies"), 30 * Self.gb)))
        #expect(f.bars.prefix(2) == [.init(.owner(.place("~/Movies")), .grown(30 * Self.gb)), .init(.owner(.program("Telegram")), .grown(4 * Self.gb))])
    }
    @Test(arguments: ["Telegram qancha joy olyapti?", "telegramni hajmi qancha", "сколько занимает телеграм", "how much space does Telegram take"])
    func oneThingIsWeighed(_ q: String) throws {
        #expect(try Self.answer(q).kind == .much(.owner(.program("Telegram")), 7 * Self.gb, grown: 4 * Self.gb))
    }

    @Test func safeThingsMayGo() throws {
        let f = try Self.answer("Spotify keşini öçirsam böladimi?")
        guard case .may(.yes(.caches), _, let size) = f.kind else { Issue.record("\(f.kind)"); return }
        #expect(size == 1_200_000_000 && f.safe.map(\.name) == ["com.spotify.client"] && f.look.isEmpty)
    }
    /// The cache of Xcode is called DerivedData.
    @Test func aKindOfThingIsFoundUnderAnotherName() throws {
        var s = Self.source()
        s.items.append(CleanItem(url: SearchPhrases.home.appending(path: "Library/Developer/Xcode/DerivedData/Dokon-abc"), kind: .developer, name: "Dokon", group: DeveloperScanner.xcode, note: "", size: 5 * Self.gb, lastUsed: .now, verdict: .safe, preselected: true))
        for q in ["Xcode keshini o'chirsam bo'ladimi?", "можно удалить кэш Xcode?"] {
            let f = Finding.of(try #require(Wish.of(q)), s)
            guard case .may(.yes(.builds), _, 5_000_000_000) = f.kind else { Issue.record("\(q): \(f.kind)"); continue }
            #expect(f.safe.map(\.name) == ["Dokon"])
        }
    }
    /// Something of Apple's that can be fetched again from Xcode is no cache of Xcode.
    @Test func aNoteThatMentionsANameIsNotThatThing() throws {
        var s = Self.source()
        s.items.append(CleanItem(url: URL(filePath: "/Library/Developer/CoreSimulator/Volumes/iOS_24B79"), kind: .simulator(id: "A1"), name: "iOS 27.1", group: "Simulyatorlar", note: "Kerak bölsa, Xcodeʼdan qayta yuklanadi", size: 8 * Self.gb, lastUsed: .now, verdict: .review, preselected: false))
        let f = Finding.of(try #require(Wish.of("Xcode keshini o'chirsam bo'ladimi?")), s)
        #expect(f.look.isEmpty && f.safe.isEmpty, "\(f.kind)")
    }
    @Test func whatIsItIsForSomebodyWhoKnows() {
        for q in ["node_modules nima, o'chirsam loyiham buziladimi?", "Что такое DerivedData и можно ли без неё?", "What is node_modules?", "DerivedData nima?"] { #expect(Wish.wantsWords(q), "\(q)") }
        for q in ["Nimani tozalasa böladi?", "Xcode keşini öçirsam böladimi?", "Mac nega sekin?", "Can I delete Telegram?"] { #expect(!Wish.wantsWords(q), "\(q)") }
    }
    /// Their own files are theirs to judge, and nothing of it starts ticked.
    @Test(arguments: ["shartnomani o'chirsam bo'ladimi", "можно удалить договор?", "can I delete sayohat-2024.mov", "Diplom ishini o'chirsa bo'ladimi"])
    func aboutTheirOwnItIsNotSure(_ q: String) throws {
        let f = try Self.answer(q)
        guard case .may(.yours, _, _) = f.kind else { Issue.record("\(q): \(f.kind)"); return }
        #expect(f.safe.isEmpty)
    }
    @Test func appsAreJudgedByTheDayTheyWereOpened() throws {
        let f = try Self.answer("Eskizni o'chirsam bo'ladimi")
        guard case .may(.app(let opened?), "Eskiz", _) = f.kind else { Issue.record("\(f.kind)"); return }
        #expect(Int(-opened.timeIntervalSinceNow / 86_400) == 220 && f.look.map(\.name) == ["Eskiz"] && f.safe.isEmpty)
    }
    @Test func whatMustStayStays() throws {
        for q in ["Library papkasini o'chirsam bo'ladimi", "System papkasini o'chirsa bo'ladimi", "can I delete com.apple.finder", "можно удалить систему?"] {
            guard case .may(.system, _, _) = try Self.answer(q).kind else { Issue.record("\(q): \(try Self.answer(q).kind)"); continue }
        }
        #expect(try Self.answer("shuni o'chirsam bo'ladimi").kind == .may(.nameless, name: "", size: 0))
        #expect(try Self.answer("qwertyuiop ni o'chirsam bo'ladimi").kind == .notFound("qwertyuiop"))
    }
    /// A folder's name is no name of the things in it, and a misspelling is no proof.
    @Test func aGuessIsNeverAYes() throws {
        for q in ["Projects papkasini o'chirsam bo'ladimi", "spotyfi ni o'chirsam bo'ladimi", "Downloads papkasini o'chirsa bo'ladimi"] {
            if case .may(.yes, _, _) = try Self.answer(q).kind { Issue.record("\(q): \(try Self.answer(q).kind)") }
        }
        // A whole kind is another matter: only what Cubeam knows to be safe is in it.
        #expect(try Self.answer("keşni öçirsam böladimi").safe.count == 4)
    }
    /// What an open app writes to does not come free by being deleted, so it is not counted, only named.
    @Test func theCacheOfAnOpenAppIsNotPromised() throws {
        var s = Self.source()
        let before = Finding.of(.need(47 * Self.gb), s)
        s.running = ["com.spotify.client"]
        let now = Finding.of(.need(47 * Self.gb), s)
        #expect(before.safe.contains { $0.name == "com.spotify.client" } && !(now.safe + now.look).contains { $0.name == "com.spotify.client" })
        #expect(now.behind?.name == "com.spotify.client" && now.behind?.size == 1_200_000_000 && before.behind == nil)
        // Nor is an app that was opened since the list was read.
        s.running = ["uz.sinov.eskiz"]
        #expect(!Finding.of(.need(200 * Self.gb), s).look.contains { $0.name == "Eskiz" } && Finding.of(.need(200 * Self.gb), Self.source()).look.contains { $0.name == "Eskiz" })
    }
    /// Without the judge's word a place is told of only by what the lists know.
    @Test func aPlaceNobodyKnows() throws {
        var s = Self.source()
        s.isThere = { !$0.contains("Yoqlik") }
        #expect(Finding.of(.whose("~/Yoqlik"), s).kind == .notFound("Yoqlik"))
        func whose(_ p: String) -> OriginAnswer.Whose? { if case .whose(let a, _, .none, 0) = Finding.of(.whose(p), s).kind { a.whose } else { nil } }
        #expect(whose("~/Documents/Diplom") == .person && whose("~/.zzz") == .unknown(nil) && whose("~/Library/Application Support/Zzz") == .unknown(nil))
        for p in ["/System/Library", "~/Library", "~/Library/Keychains", "/usr/bin/env", "~/Library/Caches/com.apple.Safari"] {
            #expect(whose(p) == .macOS, "\(p): \(Finding.of(.whose(p), s).kind)")
        }
        guard case .may(.app, "Figma", _) = Finding.of(.whose("/Applications/Figma.app"), s).kind else { Issue.record("Figma"); return }
        #expect(Finding.of(.whose(""), s).act == .pick)
    }
    /// Nobody waits for lists the answer does not rest on.
    @Test func onlyWhatTheAnswerRestsOnIsRead() {
        var s = Finding.Source(home: SearchPhrases.home)
        s.isThere = { _ in true }
        func missing(_ w: Wish) -> Finding.Missing? { Finding.of(w, s).missing(for: w, s) }
        #expect(Wish.whose("~/.zzz").lists(free: nil).isEmpty && missing(.whose("~/.zzz")) == .owners && missing(.whose("")) == nil)
        s.origins = OriginBook()
        #expect(missing(.whose("~/Documents/Diplom")) == nil && missing(.whose("/System/Library")) == nil)
        #expect(missing(.whose("~/.zzz")) == .lists([.junk, .developer, .agents]) && missing(.whose("~/Library/Zzz/a")) == .lists([.junk, .developer]))
        #expect(missing(.whose("/Applications/Zzz.app")) == .lists([.apps]))
        s.read = [.junk, .developer, .agents, .large, .apps]
        for w in [Wish.whose("~/.zzz"), .whose("~/Library/Zzz/a"), .whose("/Applications/Zzz.app"), .whose("Zzz"), .may("Zzz")] { #expect(missing(w) == nil, "\(w)") }
    }
    @Test func idleAppsAreNamedAndNeverTicked() throws {
        let f = try Self.answer("Qaysi ilovalar menga kerak emas?")
        guard case .apps(let n, _) = f.kind else { Issue.record("\(f.kind)"); return }
        #expect(n == 4 && f.safe.isEmpty && Set(f.look.map(\.name)) == ["Eskiz", "zoom.us", "GarageBand", "Microsoft Word"])
    }
    @Test func slowNamesTheOneToClose() throws {
        var v = Vitals(), s = Self.source()
        let heavy = Program(id: .init(pid: 7, start: 1), name: "Brauzer", bundle: "/Applications/Brauzer.app", cpu: 0.4, memory: 9 * Self.gb), own = Program(id: .init(pid: 8, start: 1), name: "WindowServer", cpu: 0.2, memory: Self.gb, isSystem: true)
        v.programs = [heavy, own]
        v.memory = MemoryState(total: 16 * Self.gb, apps: 14 * Self.gb, swap: 9 * Self.gb, pressure: .critical)
        v.booted = .now.addingTimeInterval(-20.5 * 86_400)
        v.signs.programs = v.programs
        v.signs.memory = v.memory
        v.diagnosis = .of(v.signs)
        s.vitals = v
        let f = Finding.of(.slow, s)
        #expect(f.act == .quit(heavy) && f.bars.first == .init(.program(heavy), .memory(9 * Self.gb)))
        guard case .slow(let d, restart: 20) = f.kind, d.cause == .memory else { Issue.record("\(f.kind)"); return }
        // Nothing was measured, nothing is said.
        #expect(Finding.of(.slow, Self.source()).kind == .unread && Finding.of(.grew, .init(home: SearchPhrases.home)).kind == .unread)
    }
}
