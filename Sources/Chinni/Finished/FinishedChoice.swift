import ChinniCore
import Observation
import SwiftUI

/// The page about finished worktrees in the settings of the main app. What is chosen here the menu bar acts upon.
@MainActor @Observable
final class FinishedChoice {
    /// Those that had gathered before all this was switched on, offered once and by project.
    struct Pile: Equatable {
        struct Project: Equatable, Identifiable { let path: String, works: [FinishedWork]; var id: String { path }; var name: String { (path as NSString).lastPathComponent } }
        var projects: [Project], sizes: TogetherSize, chosen: Set<String>
        /// How many are not finished, and how many small files will be laid aside.
        let unfinished: Int
        var outcome: FinishedOutcome?
        var isBusy = false
        var going: [FinishedWork] { projects.filter { chosen.contains($0.path) }.flatMap(\.works) }
        var freed: Int64 { sizes.freed(going.map(\.path)) }
    }

    @ObservationIgnored private let store = FinishedStore()
    var isOn: Bool { didSet { if oldValue != isOn { store.isOn = isOn; BarControl.tellChanged(); if isOn { begin() } } } }
    var tellsRoom: Bool { didSet { if oldValue != tellsRoom { store.tellsRoom = tellsRoom; BarControl.tellChanged() } } }
    var asks: Bool { didSet { if oldValue != asks { store.asks = asks; BarControl.tellChanged() } } }
    var goesWhenMerged: Bool { didSet { if oldValue != goesWhenMerged { store.goesWhenMerged = goesWhenMerged; BarControl.tellChanged() } } }
    var limit: Int { didSet { if oldValue != limit { store.limit = limit; tellSoon() } } }
    var always: [String] { didSet { if oldValue != always { store.always = always; BarControl.tellChanged() } } }
    var limitBytes: Int64 { Int64(limit) * 1_000_000_000 }

    private(set) var link = GitHub.Link.ready
    private(set) var gone: [GoneWorktree] = []
    private(set) var isLooking = false
    var pile: Pile?
    /// Being opened again, and what went wrong with it.
    private(set) var returning: Set<UUID> = []
    private(set) var trouble: [UUID: String] = [:]

    init() {
        (isOn, tellsRoom, asks, goesWhenMerged, limit, always) = (store.isOn, store.tellsRoom, store.asks, store.goesWhenMerged, store.limit, store.always)
    }

    /// What the menu bar or another window has changed meanwhile.
    func read() {
        if isOn != store.isOn { isOn = store.isOn }
        always = store.always
        let workspace = FinishedWords.workspace()
        gone = WorktreeShelf(in: workspace, id: BarControl.mainID).all().filter { $0.state != .going }
        Task {
            let now = await Task.detached { GitHub.link(in: workspace) }.value
            if link != now { link = now }
        }
    }

    @ObservationIgnored private var telling: Task<Void, Never>?
    /// The slider passes many figures on its way.
    private func tellSoon() {
        telling?.cancel()
        telling = Task { try? await Task.sleep(for: .milliseconds(400)); if !Task.isCancelled { BarControl.tellChanged() } }
    }

    // MARK: The first time

    /// Looks for the projects and offers once what has gathered.
    private func begin() {
        guard !store.hasOffered, !isLooking else { return }
        isLooking = true
        let store = store
        Task {
            defer { isLooking = false }
            let found = await Task.detached(priority: .utility) { () -> Pile? in
                guard let desk = FinishedWords.desk() else { return nil }
                let repositories = await desk.repositories()
                store.repositories = repositories.map(\.path)
                let look = await desk.look(repositories, known: store.pulls)
                store.pulls = store.pulls.merging(look.pulls) { $1 }
                let judged = await desk.judged(look.works.filter { $0.stage != nil }), ready = judged.filter { FinishedWay.listed.allows($0) }
                let sizes = (try? await TogetherSize.measure(ready.map(\.url))) ?? .init()
                let projects = Dictionary(grouping: ready, by: \.repository).map { Pile.Project(path: $0.key, works: $0.value) }.sorted { sizes.freed($0.works.map(\.path)) > sizes.freed($1.works.map(\.path)) }
                return Pile(projects: projects, sizes: sizes, chosen: Set(projects.map(\.path)), unfinished: look.works.count - ready.count)
            }.value
            guard isOn, let found else { return }
            store.hasOffered = true
            if !found.projects.isEmpty { pile = found }
        }
    }

    func cleanPile() {
        guard let p = pile, !p.isBusy, !p.going.isEmpty else { return }
        pile?.isBusy = true
        refuse(p.projects.filter { !p.chosen.contains($0.path) })
        Task {
            let order = FinishedOrder(p.going, .listed)
            let out = await Task.detached(priority: .userInitiated) { await FinishedWords.desk()?.erase(order) }.value
            read()
            BarControl.tellChanged()
            pile?.isBusy = false
            if let out { pile?.outcome = out } else { pile = nil }
        }
    }
    /// They were seen here once. Later each of them would only be the same question again.
    func leavePile() {
        guard let p = pile, !p.isBusy else { return }
        if p.outcome == nil { refuse(p.projects) }
        pile = nil
    }
    private func refuse(_ projects: [Pile.Project]) {
        guard !projects.isEmpty else { return }
        var book = store.book
        for w in projects.flatMap(\.works) { book.refused(w) }
        store.book = book
        BarControl.tellChanged()
    }

    // MARK: Those that are gone

    func bringBack(_ g: GoneWorktree) {
        guard returning.insert(g.id).inserted else { return }
        trouble[g.id] = nil
        Task {
            let failed = await Task.detached(priority: .userInitiated) { FinishedWords.desk()?.bringBack([g.id]) }.value
            returning.remove(g.id)
            if let why = failed.map({ $0[g.id] }) ?? tr("Öqib bölmadi") { trouble[g.id] = why } else {
                var book = store.book
                book.cameBack(g)
                store.book = book
            }
            read()
            BarControl.tellChanged()
        }
    }
    var hasFiles: Bool { gone.contains { !$0.files.isEmpty } }
    func forgetFiles() {
        WorktreeShelf(in: FinishedWords.workspace(), id: BarControl.mainID).forgetFiles()
        read()
    }

    #if DEBUG
    func pretend(isOn: Bool, asks: Bool, merged: Bool, limit: Int, always: [String], gone: [GoneWorktree], link: GitHub.Link, pile: Pile? = nil) {
        store.hasOffered = true
        (self.isOn, self.asks, self.goesWhenMerged, self.limit, self.always, self.gone, self.link, self.pile) = (isOn, asks, merged, limit, always, gone, link, pile)
    }
    #endif
}

// MARK: Pieces of the page

/// What will be seen in the menu bar: a word about space, a question about work that has been sent.
struct FinishedScene: View {
    let room: Bool, pull: Bool
    var body: some View {
        VStack(alignment: .trailing, spacing: 7) {
            HStack(spacing: 12) {
                Spacer()
                Image(nsImage: BarGlyph.image(isApart: room || pull)).padding(.horizontal, 6).frame(height: 20).background(.white.opacity(room || pull ? 0.32 : 0), in: Capsule())
                Image(systemName: "wifi")
                Image(systemName: "battery.75percent")
                Text(verbatim: "14:20").monospacedDigit()
            }
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .frame(height: 26)
            .background(.black.opacity(0.22))
            HStack(spacing: 10) {
                if room { mini("internaldrive") }
                if pull { mini("arrow.triangle.pull") }
            }
            .padding(.trailing, 62)
        }
        .animation(.snappy(duration: 0.3), value: room)
        .animation(.snappy(duration: 0.3), value: pull)
    }
    private func mini(_ symbol: String) -> some View {
        VStack(spacing: 7) {
            Image(systemName: symbol).font(.system(size: 17, weight: .medium)).foregroundStyle(Color(hex: 0x1c4fd6))
            Capsule().fill(Color(hex: 0x0f1c3f, 0.7)).frame(width: 62, height: 5)
            HStack(spacing: 5) {
                Capsule().fill(Color(hex: 0x1c4fd6)).frame(width: 36, height: 10)
                Capsule().fill(.white.opacity(0.7)).frame(width: 24, height: 10)
            }
        }
        .frame(width: 112, height: 72)
        .background(LinearGradient(colors: [Color(hex: 0xdfe8fb), Color(hex: 0xa9bfec)], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .shadow(color: Color(hex: 0x14285a, 0.22), radius: 6, y: 4)
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}

/// Two lines for the Terminal, so that nobody has to look for them.
struct ConnectingGitHub: View {
    let link: GitHub.Link
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(tr("GitHubʼga ulaş")).font(.ui(.lead, .semibold)).accessibilityAddTraits(.isHeader)
            Text(tr("Cubeam PR va mergeʼni GitHubʼning öz dasturi gh orqali biladi. Parol yoki kalit Cubeamʼga berilmaydi.")).font(.ui(.note)).foregroundStyle(.soft).fixedSize(horizontal: false, vertical: true)
            if link == .missing { step(1, tr("Terminalda ghʼni örnating"), "brew install gh") }
            step(link == .missing ? 2 : 1, tr("GitHub hisobingizga kiring"), "gh auth login")
            Text(tr("Keyin şu oynaga qayting, Cubeam özi tanib oladi.")).font(.ui(.note)).foregroundStyle(.soft).fixedSize(horizontal: false, vertical: true)
            if link == .missing { Link(tr("Homebrew bölmasa: cli.github.com"), destination: URL(string: "https://cli.github.com")!).font(.ui(.note)).buttonStyle(.words) }
        }
        .padding(18)
        .frame(width: 340, alignment: .leading)
    }
    private func step(_ n: Int, _ title: String, _ command: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(verbatim: "\(n). \(title)").font(.ui(.body, .medium))
            HStack {
                Text(verbatim: command).font(.system(size: 13, design: .monospaced)).textSelection(.enabled)
                Spacer(minLength: 8)
                CopyWords(text: command)
            }
            .padding(.horizontal, 10).frame(height: 32)
            .background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }
}
private struct CopyWords: View {
    let text: String
    @State private var isDone = false
    var body: some View {
        Button(isDone ? tr("Nusxalandi") : tr("Nusxalaş")) {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            isDone = true
            Task { try? await Task.sleep(for: .seconds(2)); isDone = false }
        }
        .font(.ui(.note)).buttonStyle(.words)
    }
}

/// Goes on in the next line where the row ends.
struct Wrapping: Layout {
    var spacing: CGFloat = 6
    private func places(_ width: CGFloat, _ all: Subviews) -> (points: [CGPoint], size: CGSize) {
        var points: [CGPoint] = [], x: CGFloat = 0, y: CGFloat = 0, high: CGFloat = 0, wide: CGFloat = 0
        for v in all {
            let s = v.sizeThatFits(.init(width: width, height: nil))
            if x > 0, x + s.width > width { x = 0; y += high + spacing; high = 0 }
            points.append(CGPoint(x: x, y: y))
            x += s.width + spacing; high = max(high, s.height); wide = max(wide, x - spacing)
        }
        return (points, CGSize(width: wide, height: y + high))
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { places(proposal.width ?? .infinity, subviews).size }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (v, p) in zip(subviews, places(bounds.width, subviews).points) { v.place(at: CGPoint(x: bounds.minX + p.x, y: bounds.minY + p.y), proposal: .init(width: min(bounds.width, v.sizeThatFits(.unspecified).width), height: nil)) }
    }
}

// MARK: Sheets

/// What had gathered before, once.
struct PileSheet: View {
    @Environment(FinishedChoice.self) private var finished

    var body: some View {
        if let p = finished.pile {
            VStack(alignment: .leading, spacing: 0) {
                if let out = p.outcome { after(out) } else { offer(p) }
            }
            .padding(26)
            .frame(width: 520, alignment: .leading)
            .interactiveDismissDisabled(p.isBusy)
        }
    }

    @ViewBuilder private func offer(_ p: FinishedChoice.Pile) -> some View {
        let all = p.projects.flatMap(\.works), kept = p.going.reduce(0) { $0 + $1.small }, room = Format.size(p.freed)
        Text(tr("\(all.count) ta tugagan worktree yiğilib qolgan")).display(.medium).accessibilityAddTraits(.isHeader)
        Text(tr("Bir marta tozalab olsak, \(room) böşaydi. Keyin Cubeam özi kuzatib boradi.")).font(.ui(.body)).foregroundStyle(.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
        SheetList(count: p.projects.count) {
            ForEach(p.projects) { project in
                let isOn = p.chosen.contains(project.path)
                Button {
                    if isOn { finished.pile?.chosen.remove(project.path) } else { finished.pile?.chosen.insert(project.path) }
                } label: {
                    SheetRow(name: project.name, detail: Self.state(project.works), size: p.sizes.freed(project.works.map(\.path))) { SquareTick(isOn: isOn) } end: {}
                }
                .buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityAddTraits(isOn ? .isSelected : []).help(project.path)
            }
        }
        .disabled(p.isBusy)
        Text([p.unfinished > 0 ? tr("Yana \(p.unfinished) tasining işi tugamagan, ularga tegilmaydi.") : nil, tr("Butunlay öçadi, Savatga tuşmaydi."), kept > 0 ? tr("\(kept) ta .env kabi fayl 30 kun saqlanadi.") : nil].compactMap(\.self).joined(separator: " "))
            .font(.ui(.note)).foregroundStyle(.soft).fixedSize(horizontal: false, vertical: true)
        HStack(spacing: 12) {
            Spacer()
            if p.isBusy { ProgressView().controlSize(.small) }
            Button(tr("Keyinroq")) { finished.leavePile() }.buttonStyle(QuietButtonStyle()).keyboardShortcut(.cancelAction)
            Button(tr("Tozala · \(room)")) { finished.cleanPile() }.buttonStyle(GlazeButtonStyle()).disabled(p.going.isEmpty)
        }
        .disabled(p.isBusy)
        .padding(.top, 20)
    }
    @ViewBuilder private func after(_ out: FinishedOutcome) -> some View {
        let w = FinishedText.done(out)
        Text(w.title).display(.medium).accessibilityAddTraits(.isHeader)
        Text(w.line).font(.ui(.body)).foregroundStyle(.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
        HStack { Spacer(); Button(tr("Yopiş")) { finished.leavePile() }.buttonStyle(QuietButtonStyle()).keyboardShortcut(.defaultAction) }.padding(.top, 20)
    }

    private static func state(_ works: [FinishedWork]) -> String {
        let n = works.count, merged = works.count { $0.stage == .merged }
        return merged == n ? (n == 1 ? tr("1 ta, merge bölgan") : tr("\(n) ta, hammasi merge bölgan")) : merged == 0 ? tr("\(n) ta, PR yuborilgan") : tr("\(n) ta, \(merged) tasi merge bölgan")
    }
}

/// Everything that has gone in the last thirty days, each with a way back.
struct GoneSheet: View {
    @Environment(FinishedChoice.self) private var finished
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var isAsking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(tr("Öçirilgan worktreeʼlar")).display(.medium).accessibilityAddTraits(.isHeader)
            Text(tr("Qaytarsangiz, git uni öşa joyda yana oçadi va .env kabi fayllar joyiga qöyiladi. node_modules kabilar qayta yuklanadi.")).font(.ui(.body)).foregroundStyle(.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
            SheetList(count: finished.gone.count) { ForEach(finished.gone) { row($0) } }
            HStack(spacing: 12) {
                if finished.hasFiles { Button(tr("Saqlangan fayllarni hozir öçiriş…")) { isAsking = true }.buttonStyle(.words) }
                Spacer()
                Button(tr("Yopiş")) { dismiss() }.buttonStyle(QuietButtonStyle()).keyboardShortcut(.cancelAction)
            }
        }
        .padding(26)
        .frame(width: 520, alignment: .leading)
        .confirmationDialog(tr("Saqlangan fayllar butunlay öçirilsinmi?"), isPresented: $isAsking) {
            Button(tr("Öçir"), role: .destructive) { finished.forgetFiles() }
            Button(tr("Bekor qiliş"), role: .cancel) {}
        } message: { Text(tr("Worktreeʼni keyin ham qaytarsa böladi, faqat .env kabi fayllarisiz.")) }
    }

    private func row(_ g: GoneWorktree) -> some View {
        SheetRow(name: g.name, detail: finished.trouble[g.id] ?? "\(g.project) · \(Self.when(g.at)) · \(tr("\(g.daysLeft()) kun qoldi"))", warns: finished.trouble[g.id] != nil, size: g.size) {} end: {
            Group {
                if g.state == .back {
                    HStack(spacing: 5) { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(Palette.mark(scheme)); Text(tr("Qaytdi")).font(.ui(.body, .medium)) }
                } else if finished.returning.contains(g.id) { ProgressView().controlSize(.small) } else {
                    Button(tr("Qaytariş")) { finished.bringBack(g) }.buttonStyle(.words)
                }
            }
            .frame(minWidth: 74, alignment: .trailing)
        }
        .help(g.path)
    }

    /// "bugun 14:20", "keça 18:05", "23-dekabr"
    static func when(_ date: Date, now: Date = .now) -> String {
        let time = date.formatted(.dateTime.hour(.twoDigits(amPM: .abbreviated)).minute(.twoDigits).locale(Format.locale))
        switch Format.days(since: date, now: now) {
        case 0: return tr("bugun \(time)")
        case 1: return tr("keça \(time)")
        default: return date.formatted(.dateTime.day().month(.wide).locale(Format.locale))
        }
    }
}

private struct SheetList<Rows: View>: View {
    let count: Int
    @ViewBuilder let rows: Rows
    var body: some View {
        Group {
            if count > 7 { ScrollView { VStack(spacing: 0) { rows } }.frame(height: 400) } else { VStack(spacing: 0) { rows } }
        }
        .padding(.vertical, 5)
        .background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.vertical, 18)
    }
}
private struct SheetRow<Start: View, End: View>: View {
    let name: String, detail: String
    var warns = false
    let size: Int64
    @ViewBuilder let start: Start
    @ViewBuilder let end: End
    var body: some View {
        HStack(spacing: 12) {
            start
            VStack(alignment: .leading, spacing: 0) {
                Text(name).font(.ui(.body, .medium)).truncationMode(.middle).lineLimit(1)
                Text(detail).font(.ui(.note)).foregroundStyle(warns ? AnyShapeStyle(Warn()) : AnyShapeStyle(.soft)).lineLimit(warns ? 3 : 1)
            }
            Spacer(minLength: 8)
            Text(Format.size(size)).font(.ui(.note, digits: true)).foregroundStyle(.soft).fixedSize()
            end
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}
