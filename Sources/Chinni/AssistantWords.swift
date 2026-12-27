import ChinniCore
import Foundation

/// Cubeam's own answers, put into words. The first line is the answer itself, the second what it rests on.
@MainActor extension Finding {
    /// `isTraced`: the day it tells of was only put together from the dates of files.
    func plan(isTraced: Bool = false) -> Plan {
        var p = Plan(answer: "")
        p.isOwn = true
        write(&p, isTraced)
        p.bars = lines
        p.eater = eater.map { .init(name: name($0.label), figure: figure($0.amount), share: 1) }
        if let act { p.steps.append(step(act, p.steps.count)) }
        p.followups = next.map(\.text)
        return p
    }

    private func write(_ p: inout Plan, _ isTraced: Bool) {
        switch kind {
        case .slow(let d, let restart):
            p.answer = d.cause == .fine ? tr("Hozir sekinlatadigan sabab körmadim") : BarText.title(d, vitals?.memory)
            p.detail = d.cause == .fine ? tr("Sekinlaşgan payti sörang: öşanda ölçab, sababini aytaman.") : BarText.line(d, vitals)
            // The line names the heaviest one, and so do the bars.
            if case .memory = d.cause { p.detail = tr("Mac siğmaganini diskka köçirib işlayapti, şuning uçun sekin.") }
            if case .processor = d.cause, d.culprit != nil {
                if case .look(let b) = d.step { p.detail = tr("Şundan \(BarText.percent(b.cpu / cores)) «\(BarText.name(b))» içida. ") + tr("Tugaşini kuting yoki öşa işni töxtating.") }
                else if act != nil { p.detail = tr("Eng köp işlayotganini yopsangiz, yengillaşadi.") }
                else { p.detail = tr("Tugaşini kuting yoki öşa işni töxtating.") }
            }
            if let restart { p.detail += (p.detail.isEmpty ? "" : " ") + tr("\(restart) kundan beri öçirilmagan: qayta yoqsangiz, band xotira böşaydi.") }
            p.barsTitle = weighsMemory ? tr("Eng köp xotira olgani") : tr("Eng köp işlayotgani")
        case .heat(let d, let chip):
            let t = chip.map(BarText.degrees)
            p.answer = d.cause == .heat ? tr("Ha, Mac qizib ketgan") : chip.map { $0 < 80 } ?? false ? tr("Hozir qizib ketmagan: çip \(t ?? "")") : tr("Mac issiqdan sekinlaşmayapti")
            p.detail = [d.cause == .heat || (chip ?? 0) >= 80 ? t.map { tr("Çip harorati \($0).") } : nil, d.cause == .heat ? tr("Sovigunça macOS uni özi sekinlatib turadi.") : nil].compactMap(\.self).joined(separator: " ")
            p.barsTitle = tr("Eng köp işlayotgani")
        case .battery(let b?):
            p.answer = "\(b.charge)%, \(BarText.battery(b).lowercasedFirst)"
            p.detail = b.isPluggedIn || bars.isEmpty ? "" : tr("Bular kam işlasa, uzoqroq yetadi.")
            p.barsTitle = tr("Hozir quvvatni köp olayotgani")
        case .battery(nil):
            p.answer = tr("Bu Macʼda batareya yöq")
        case .internet:
            p.answer = tr("Avval tezlikni ölçab köring")
            p.detail = tr("Menyu qatoridagi Cubeam belgisini bosing va «Internet»ni tanlang. Raqam past bölsa, sabab Macʼda emas, tarmoqda.")
        case .room(let d, let f):
            p.answer = tr("\(Format.size(d.free)) böş")
            p.detail = tr("Diskning hammasi \(Format.size(d.total)).") + " " + HistoryText.story(f)
        case .grew(let a):
            p.answer = HistoryText.headline(a, isTraced: isTraced)
            p.barsTitle = bars.isEmpty ? "" : { if case .slowly(_, _, let d) = a { tr("Oxirgi \(d) kunda qöşilgani") } else { tr("Oxirgi \(7) kunda qöşilgani") } }()
        case .holders(let system):
            p.answer = bars.first.map { tr("Eng köpi: \(name($0.label)), \(figure($0.amount))") } ?? ""
            if system > 0 { p.detail = tr("macOSʼning özi va oçilmaydigan papkalar yana \(Format.size(system)).") }
        case .much(let who, let size, let grown):
            p.answer = "\(name(who)): \(Format.size(size))"
            p.detail = grown >= 200_000_000 ? tr("Oxirgi 7 kunda \(Format.size(grown)) qöşildi.") : grown <= -200_000_000 ? tr("Oxirgi 7 kunda \(Format.size(-grown)) kamaydi.") : ""
        case .enough(let goal, let free):
            p.goal = goal
            p.answer = tr("Joy yetadi: \(Format.size(free)) böş")
            p.detail = tr("\(Format.size(goal.want)) işlatsangiz, yana \(Format.size(free - goal.want)) qoladi. Heç narsa öçiriş şart emas.")
        case .frees(let goal, let free, let safe, let look): room(&p, goal, free, safe, look)
        case .may(let j, let called, let size): judge(&p, j, called, size)
        case .whose(let a, let called, let share, _): tell(&p, a, called, share)
        case .shelf(_, let size):
            p.answer = tr("Köp ilovaniki, butunini öçirmang")
            p.detail = size > 0 ? tr("Undan şulari bemalol ketadi.") : tr("Har bir ilova özinikini şu yerda saqlaydi.")
            if !safe.isEmpty { p.steps = [clean(0, Reason.caches.title.text, tr("Ilovalar özi qayta yaratadi."), safe)] }
        case .which(let called, let paths):
            p.isUnsure = true
            p.answer = tr("«\(called)» degan papka \(paths.count) ta")
            p.detail = tr("Qaysi birini aytyapsiz?")
        case .trash(let size):
            p.answer = tr("Savatni böşatsa böladi")
            p.detail = [size > 0 ? tr("Unda \(Format.size(size)) turibdi.") : nil, tr("Lekin avval içiga qarang: Savatdan öçgani qaytmaydi.")].compactMap(\.self).joined(separator: " ")
        case .apps(let n, let size):
            p.answer = n > 0 ? tr("\(n) ta ilova uzoq oçilmagan: \(Format.size(size))") : tr("Uzoq oçilmagan ilova topmadim")
            p.detail = n > 0 ? tr("Oxirgi oçilgan kuniga qaradim. Kerakmi, yöqmi, özingiz bilasiz.") : ""
            p.barsTitle = n > 0 ? "" : tr("Eng katta ilovalar")
            if n > 0 { p.steps = [clean(0, tr("Uzoq oçilmaganlar"), tr("Maʼlumotlari bilan ketadi, ilovani keyin qayta örnatsa böladi."), look)] }
        case .projects(let n, let size):
            p.answer = n > 0 ? tr("\(n) ta tugagan loyiha nusxasi: \(Format.size(size))") : tr("Tugagan loyiha nusxasi yöq")
            if n > 0 { p.steps = [clean(0, tr("Tugagan işlar"), Reason.finished.why.text, safe)] }
        case .copies(let sets, let extra):
            p.answer = sets > 0 ? tr("\(sets) ta fayl bir neça marta saqlangan: \(Format.size(extra))") : tr("Bir xil fayllarni hali qidirmaganman")
            p.detail = sets > 0 ? tr("Har biridan bittasi joyida qoladi.") : tr("Qidirişni öz bölimida boşlaysiz.")
        case .files(let n, let size):
            p.answer = n > 0 ? tr("\(n) ta katta fayl: \(Format.size(size))") : tr("Katta fayl topmadim")
        case .hello:
            p.answer = tr("Salom! Mac haqida sörang")
        case .thanks:
            p.answer = tr("Arzimaydi!")
        case .abilities:
            p.answer = tr("Mac haqida sörang")
            p.detail = tr("Joy qayerga ketgani, nega sekinligi, nimani öçirsa böliş: buni özim ölçab aytaman.")
        case .unread:
            p.answer = tr("Buni aytiş uçun avval diskni öqişim kerak")
            p.isUnsure = true
        case .notFound(let name):
            p.answer = tr("«\(name)» degan narsani topmadim")
            p.detail = tr("Nomini boşqaça yozib köring yoki disk xaritasidan qidiring.")
            p.isUnsure = true
        }
    }

    private func room(_ p: inout Plan, _ goal: RoomGoal?, _ free: Int64, _ safe: Int64, _ look: Int64) {
        let all = safe + look
        if let goal {
            let own = Format.size(goal.reserve), want = Format.size(goal.want)
            p.goal = goal
            p.isForGood = true
            if goal.isMet(free, adding: all) {
                p.answer = tr("\(Format.size(goal.whole)) böş qilamiz")
                p.detail = tr("\(want) sizga, \(own) Macʼning öziga: joyi qolmasa, u sekinlaşadi va yangilana olmaydi.")
            } else if free + all >= goal.want {
                p.answer = tr("\(want) siğadi, lekin Macʼga kam qoladi")
                p.detail = tr("Keyin \(Format.size(free + all - goal.want)) qoladi, Macʼning öziga esa \(own) kerak.")
            } else {
                p.answer = tr("Hozirça \(Format.size(free + all)) çiqadi, \(want) emas")
                p.detail = tr("Qolganini disk xaritasidan özingiz tanlaysiz.")
            }
        } else {
            p.answer = safe > 0 ? tr("\(Format.size(safe)) bemalol böşaydi") : look > 0 ? tr("\(Format.size(look)) böşaşi mumkin") : tr("Ortiqça narsa topmadim")
            p.detail = safe > 0 && look > 0 ? tr("Yana \(Format.size(look)) bor, uni özingiz körib çiqasiz.") : ""
        }
        if let behind { p.detail += (p.detail.isEmpty ? "" : " ") + tr("\(behind.name)ʼni yopsangiz, yana \(Format.size(behind.size)) çiqadi.") }
        if !self.safe.isEmpty { p.steps.append(clean(0, tr("Bemalol tozalasa böladi"), tr("Ilovalar özi qayta yaratadi yoki serverda turibdi."), self.safe)) }
        // A few decisions stand each for itself, with what speaks for it. More than that is a list.
        if goal != nil, (1...4).contains(choices.count) {
            for c in choices { p.steps.append(clean(p.steps.count, c.items[0].fullName, Self.why(c), c.items)) }
        } else if !self.look.isEmpty {
            p.steps.append(clean(p.steps.count, tr("Özingiz körib çiqing"), tr("Uzoq oçilmagan. Keraklisini belgilamang."), self.look))
        }
        if !others.isEmpty { p.steps.append(Self.instead(p.steps.count, others)) }
    }
    static func instead(_ id: Int, _ items: [CleanItem]) -> Plan.Step { .init(id: id, kind: .clean(items), title: tr("Örniga şulardan tanlasa ham böladi"), isExtra: true) }
    /// What speaks for letting it go, or what to think of before.
    private static func why(_ c: Choice) -> String {
        if c.items[0].isTakeout { return tr("Googleʼdan yuklab olingan nusxa. Asli hisobingizda turgan bölsa, ortiqça.") }
        if c.reason == .halfYear || c.reason == .month { return tr("Maʼlumotlari bilan ketadi, ilovani keyin qayta örnatsa böladi.") }
        return c.reason.map { $0.why.text + "." } ?? tr("Katta va ançadan beri oçilmagan. Kerakmi, özingiz bilasiz.")
    }

    private func judge(_ p: inout Plan, _ j: Judgement, _ called: String, _ size: Int64) {
        let much = Format.size(size)
        switch j {
        case .yes(let r):
            p.answer = tr("Ha, bemalol. \(much) böşaydi")
            p.detail = r.why.text + "."
        case .careful(let r):
            p.answer = tr("Böladi, lekin avval qarang: \(much)")
            p.detail = r.why.text + "."
        case .noted(let note):
            p.answer = tr("Böladi, lekin avval qarang: \(much)")
            p.detail = note.text + "."
        case .app(let opened):
            p.answer = tr("Işlatmasangiz, böladi: \(much)")
            p.detail = Format.ago(opened).map { tr("Oxirgi marta \($0) oçilgan.") } ?? tr("Qaçon oçilganini macOS bilmaydi.")
            p.detail += " " + tr("Ilova maʼlumotlari ham ketadi.")
        case .no(let why):
            p.answer = tr("Hozir yöq")
            p.detail = why.text.isEmpty ? tr("U işlatilmoqda yoki uni macOS himoya qiladi.") : why.text + "."
        case .system:
            p.answer = tr("Yöq, tegmang")
            p.detail = tr("«\(called)» macOSʼga kerak. Öçirilsa, Mac yoki ilovalar işlamay qolişi mumkin.")
        case .yours(let used):
            p.isUnsure = true
            p.answer = tr("Aniq ayta olmayman")
            p.detail = [size > 0 ? tr("«\(called)» \(much) joy oladi.") : nil, Format.ago(used).map { tr("Oxirgi marta \($0) oçilgan.") }, tr("Kerakmi, yöqmi, faqat özingiz bilasiz.")].compactMap(\.self).joined(separator: " ")
        case .nameless:
            p.isUnsure = true
            p.answer = tr("Qaysi birini aytyapsiz?")
            p.detail = tr("Nomini yozing, papkani şu yerga taşlang yoki körsating.")
        }
        // Its own name stands on the row, so the step does not say it again.
        let all = safe + look, title = all.count == 1 || all.contains { if case .application = $0.kind { true } else { false } } ? called : all.first.map { Reason.of($0)?.title.text ?? $0.group.text } ?? called
        if !safe.isEmpty { p.steps = [clean(0, title, "", safe)] }
        if !look.isEmpty { p.steps = [clean(0, title, "", look)] }
    }

    /// Whose it is and whether it may go, in one breath; under it, what proved it.
    private func tell(_ p: inout Plan, _ a: OriginAnswer, _ called: String, _ share: Share) {
        var proof: [String] = []
        // One that settles it is enough. A name that is only alike wants a second.
        for r in a.proof where proof.count < (a.proof[0].settles ? 1 : 2) && !proof.contains(r.words.text) { proof.append(r.words.text) }
        var why: [String] = proof.isEmpty ? [] : [proof.joined(separator: ", ").lowercasedAfterFirst + "."]
        switch (a.whose, share) {
        case (.app(let n), .whole): p.answer = tr("\(n)ʼniki, öçirsa böladi"); why.append(tr("Ilova uni özi qayta yaratadi."))
        case (.app(let n), .some): p.answer = tr("\(n)ʼniki, şu qismi ketsa böladi"); why.append(tr("Ilova uni özi qayta yaratadi."))
        case (.app(let n), .closed): p.answer = tr("\(n)ʼniki, hozir oçiq"); why.append(tr("Ilovani yoping, keyin yana sörang."))
        case (.app(let n), .none): p.answer = tr("\(n)ʼniki, öçirmang"); why.append(tr("Ilova turganda bu unga kerak."))
        case (.gone(let n), .whole): p.answer = tr("\(n)ʼdan qolgan, öçirsa böladi"); why.append(tr("Ilovaning özi bu Macʼda yöq."))
        case (.gone(let n), .some): p.answer = tr("\(n)ʼdan qolgan, şu qismi ketsa böladi"); why.append(tr("Ilovaning özi bu Macʼda yöq."))
        case (.gone(let n), _): p.answer = tr("\(n)ʼdan qolgan, lekin öçirmang"); why.append(tr("Içida özingizning işingiz bölişi mumkin."))
        case (.shared(let all), _): p.answer = tr("Bir neça ilovaniki, öçirmang"); why = [all.prefix(4).joined(separator: ", ") + "."]
        case (.macOS, _): p.answer = tr("macOSʼniki, tegmang"); why = [tr("Öçirilsa, Mac yoki ilovalar işlamay qolişi mumkin.")]
        case (.person, .none): p.answer = tr("Bu özingizniki"); why = [tr("Içida öz işingiz bor. Kerakmi, yöqmi, faqat özingiz bilasiz.")]
        case (.person, _): p.answer = tr("Bu özingizniki"); why = [tr("Undan şulari bemalol ketadi.")]
        case (.tool(let n), .whole(let r)): p.answer = tr("«\(n)» dasturiniki, öçirsa böladi"); why = [r.map { $0.why.text + "." } ?? ""]
        case (.tool(let n), .some): p.answer = tr("«\(n)» dasturiniki"); why = [tr("Undan şulari bemalol ketadi.")]
        case (.tool(let n), _): p.answer = tr("«\(n)» dasturiniki"); why = [tr("Terminalda işlaydi. Öçirsa bölişini isbotlay olmadim.")]; p.isUnsure = true
        case (.unknown, .whole(let r)): p.answer = tr("Kimniki ekani nomaʼlum, lekin öçirsa böladi"); why = [r.map { $0.why.text + "." } ?? ""]
        case (.unknown, .some): p.answer = tr("Kimniki ekani nomaʼlum"); why = [tr("Undan şulari bemalol ketadi.")]
        case (.unknown(let maybe), _):
            p.isUnsure = true
            p.answer = tr("Kimniki ekaniga isbot topmadim")
            why = [maybe.map { tr("\($0)ʼniki bölişi mumkin, lekin bu isbot emas.") }, tr("Şuning uçun tegmagan maʼqul.")].compactMap(\.self)
        }
        p.detail = why.filter { !$0.isEmpty }.joined(separator: " ")
        // What goes says its size on the row, under the name of the folder.
        let all = safe + look
        if !all.isEmpty { p.steps = [clean(0, called, "", all)] }
    }

    // MARK: Pieces

    private func clean(_ id: Int, _ title: String, _ why: String, _ items: [CleanItem]) -> Plan.Step { .init(id: id, kind: .clean(items), title: title, why: why) }
    private func step(_ a: Act, _ id: Int) -> Plan.Step {
        switch a {
        case .quit(let p): return .init(id: id, kind: .quit([p]), title: tr("\(BarText.name(p))ʼni yopiş"))
        case .stop(let l): return .init(id: id, kind: .stop(l), title: tr("Serverni töxtatiş"))
        case .pick: return .init(id: id, kind: .pick, title: tr("Papkani körsatiş"))
        case .open(let place):
            let title = switch place {
            case "map": tr("Xaritada köriş")
            case "history": tr("Tarixni köriş")
            case "copies": tr("Nusxalarni köriş")
            case "apps": tr("Ilovalarni köriş")
            case "large": tr("Fayllarni köriş")
            case "agents": tr("Loyihalarni köriş")
            default: tr("Tozalaşga ötiş")
            }
            return .init(id: id, kind: .open(place), title: title)
        }
    }

    private var weighsMemory: Bool { if case .memory? = bars.first?.amount { true } else { false } }
    /// Where there are rows to tick, they say it already.
    private var lines: [Plan.Bar] {
        guard safe.isEmpty, look.isEmpty, bars.count > 1 || (kindShowsOne && !bars.isEmpty) else { return [] }
        let most = max(1e-9, bars.map(\.amount.weight).max() ?? 1)
        return bars.map { .init(name: name($0.label), figure: figure($0.amount), share: $0.amount.weight / most) }
    }
    private var kindShowsOne: Bool { switch kind { case .grew, .slow, .heat, .battery: true; default: false } }
    private func name(_ l: Bar.Label) -> String { switch l { case .owner(let o): HistoryText.name(o); case .program(let p): BarText.name(p); case .name(let n): n } }
    private var cores: Double { Double(max(1, vitals?.load.cores.count ?? 1)) }
    private func figure(_ a: Bar.Amount) -> String {
        switch a {
        case .size(let b): Format.size(b)
        case .grown(let b): HistoryText.added(b)
        case .memory(let b): Format.memory(b)
        // Of the whole processor, as in the panel: nobody knows what 410% means.
        case .cores(let c): BarText.percent(c / cores)
        case .watts(let w): BarText.watts(w)
        }
    }
}

extension Plan {
    /// Neither Cubeam nor anyone it can ask knows this.
    @MainActor static func unknown() -> Plan {
        var p = Plan(answer: tr("Buni özim bilmayman"))
        p.detail = tr("Bunday savolga AI yaxşiroq javob beradi. Kalitini bir marta ulaysiz, keyin undan söraymiz.")
        p.isOwn = true
        p.isUnsure = true
        p.followups = Finding.examples.prefix(2).map(\.text)
        return p
    }
}

private extension String {
    var lowercasedFirst: String { prefix(1).lowercased() + dropFirst() }
    /// Two proofs in one sentence.
    var lowercasedAfterFirst: String { split(separator: ", ", maxSplits: 1).enumerated().map { $0 == 0 ? String($1) : String($1).lowercasedFirst }.joined(separator: ", ") }
}

extension OriginTrace.Reason {
    /// Nobody else would have it.
    var settles: Bool {
        switch self {
        case .innerName, .partName, .siblingName, .helperName, .longerName, .container, .declared, .samePackage, .signedPart, .teamInside, .runsFrom, .crashReport: true
        default: false
        }
    }
    /// What told it, for somebody who never heard of inner names and signatures.
    var words: Phrase {
        switch self {
        case .runsFrom: "Ilova şu yerdan işlagan"
        case .innerName, .partName, .siblingName, .helperName, .longerName: "Papka ilovaning içki nomi bilan atalgan"
        case .crashReport: "Bu uning xato hisoboti"
        case .container: "macOS bu papkani unga açgan"
        case .declared: "Ilovaning özi bu papkani özimniki deydi"
        case .launches: "Bu fayl uni işga tuşiradi"
        case .onlyServes: "Faqat unga xizmat qiladi"
        case .samePackage: "U bilan birga örnatilgan"
        case .signedPart: "Içida uning imzosi bor"
        case .teamInside: "Içida uni çiqargan kompaniyaning imzosi bor"
        case .namedInside: "Içida uning nomi yozilgan"
        case .saysAddress: "Içida uning manzili yozilgan"
        case .partsAgree: "Içidagi hamma narsa uniki"
        case .mark, .agent, .markAgainst: "Fayllarida macOS qöygan belgi şu ilovaniki"
        case .sameName, .nameAndVersion: "Nomi ilovaning nomi bilan bir xil"
        case .likeName: "Nomi ilovaning nomiga öxşaydi"
        case .makerName, .sameMaker: "Uni çiqargan kompaniyaning nomi bilan atalgan"
        case .speaksPlace, .speaksName: "Ilovaning özida şu papka yozilgan"
        case .listed: "Oçiq röyxatda bu papka şu ilovaniki deb yozilgan"
        case .openNow: "Ilova uni hozir işlatyapti"
        case .workedTogether: "Ilova işlagan paytlarda özgargan"
        case .inItsFolder: "Ilovaning papkasi içida turibdi"
        case .cameAlong: "Ilova bilan birga paydo bölgan"
        }
    }
}
