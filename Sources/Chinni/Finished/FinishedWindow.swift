import AppKit
import ChinniCore
import SwiftUI

/// The small window under the icon in the menu bar. It never takes the keyboard: whoever is typing goes on typing.
final class FinishedPanel: NSPanel {
    static let width: CGFloat = 380
    private var top = NSPoint.zero

    init(_ finished: FinishedGuard) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: Self.width, height: 200), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isReleasedWhenClosed = false
        animationBehavior = .none
        wear()
        let view = BarView(rootView: AnyView(FinishedView { [weak self] in self?.fit($0) }.environment(finished)))
        view.sizingOptions = []
        contentView = view
        fit(view.fittingSize.height)
        setAccessibilityTitle("Cubeam")
    }
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    func wear() { appearance = LookChoice.current.appearance }

    /// As high as its words. The upper edge stays where it is.
    private func fit(_ height: CGFloat) {
        guard height > 0, abs(height - frame.height) > 0.5 else { return }
        setFrame(NSRect(x: frame.minX, y: frame.maxY - height, width: Self.width, height: height), display: true)
        invalidateShadow()
    }

    func appear(under corner: NSPoint) {
        let calm = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        setFrameOrigin(NSPoint(x: corner.x, y: corner.y - frame.height))
        alphaValue = 0
        orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { c in
            c.duration = calm ? 0 : 0.18
            c.timingFunction = CAMediaTimingFunction(name: .easeOut)
            animator().alphaValue = 1
        }
    }
    func vanish() {
        NSAnimationContext.runAnimationGroup { c in
            c.duration = 0.12
            animator().alphaValue = 0
        } completionHandler: { MainActor.assumeIsolated { self.orderOut(nil); self.contentView = nil } }
    }
}

/// One sentence, what it is about, and the answers.
struct FinishedView: View {
    var resized: (CGFloat) -> Void = { _ in }
    @Environment(FinishedGuard.self) private var finished
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        content
            .padding(.horizontal, 14).padding(.top, 22).padding(.bottom, 16)
            .frame(width: FinishedPanel.width)
            .fixedSize(horizontal: false, vertical: true)
            .background { ground }
            .clipShape(RoundedRectangle(cornerRadius: BarFrame.corner, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: BarFrame.corner, style: .continuous).strokeBorder(Color(hex: 0x788cbe, 0.45), lineWidth: 0.5) }
            .environment(\.isByTheCube, true)
            .foregroundStyle(CubeInk.strong)
            .font(.ui(.body))
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { resized($0) }
            .frame(maxHeight: .infinity, alignment: .top)
    }

    private var ground: some View {
        let isDark = scheme == .dark
        return LinearGradient(colors: isDark ? [Color(hex: 0x121c38), Color(hex: 0x070c1c)] : [Color(hex: 0xc6d4f1), Color(hex: 0x8ea9e0)], startPoint: .top, endPoint: .bottom)
            .overlay { RadialGradient(colors: isDark ? [Color(hex: 0x3454a0, 0.55), Color(hex: 0x3454a0, 0)] : [Color(hex: 0xe2ebfc, 0.95), Color(hex: 0xe2ebfc, 0)], center: .center, startRadius: 0, endRadius: 330) }
    }

    @ViewBuilder private var content: some View {
        switch finished.scene {
        case .room(let word, let free, let offer): room(word, free, offer)
        case .ask(let works): ask(works)
        case .onlyHere(let w): onlyHere(w)
        case .busy(let isBack):
            page(isBack ? tr("Qaytarilmoqda…") : tr("Tozalanmoqda…"), "") { ProgressView().controlSize(.small).padding(.bottom, 6) }
        case .done(let out): done(out)
        case .back(let names):
            let w = FinishedText.back(names)
            page(w.title, w.line)
        case .trouble(let isBack, let why): page(isBack ? tr("Qaytmadi") : tr("Öçmadi"), why)
        case nil: Color.clear.frame(height: 1)
        }
    }

    private func page(_ title: String, _ line: String, isBad: Bool = false, @ViewBuilder rest: () -> some View = { EmptyView() }) -> some View {
        VStack(spacing: 14) {
            VStack(spacing: 3) {
                ViewThatFits(in: .horizontal) {
                    ForEach([26, 23, 20], id: \.self) { Text(title).font(.ui(fitting: $0, .light, digits: true)).tracking(-0.3).lineLimit(1).fixedSize() }
                    Text(title).font(.ui(fitting: 20, .light, digits: true)).multilineTextAlignment(.center).lineLimit(2).truncationMode(.middle).fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(isBad ? AnyShapeStyle(BarInk.bad) : AnyShapeStyle(CubeInk.strong))
                .accessibilityAddTraits(.isHeader)
                if !line.isEmpty {
                    Balanced { Text(line).font(.ui(.strong, digits: true)).foregroundStyle(CubeInk.soft).multilineTextAlignment(.center) }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 8)
            rest()
        }
    }
    private func deeds(@ViewBuilder _ all: () -> some View) -> some View { HStack(spacing: 8, content: all).frame(maxWidth: .infinity) }
    private func deed(_ title: String, isSoft: Bool = false, _ run: @escaping () -> Void) -> some View { Button(title, action: run).buttonStyle(BarDeedStyle(isSoft: isSoft, isNarrow: true)) }

    // MARK: Space runs short

    private func room(_ word: RoomRule.Word, _ free: Int64, _ o: RoomOffer) -> some View {
        let w = FinishedText.room(word, free: free, o, chosen: finished.chosen, withCaches: finished.withCaches, isList: finished.isList)
        return page(w.title, w.line, isBad: free < RoomRule.tight) {
            if finished.isList {
                offers(o)
                deeds {
                    deed(tr("Tozala · \(Format.size(w.freed))")) { finished.yes() }.disabled(w.freed == 0)
                    deed(tr("Keyinroq"), isSoft: true) { finished.later() }
                }
            } else {
                RoomGauge(now: free, after: free + w.freed, limit: finished.limitBytes)
                deeds {
                    deed(tr("Tozala")) { finished.yes() }
                    deed(tr("Köriş"), isSoft: true) { finished.isList = true }
                    deed(tr("Keyinroq"), isSoft: true) { finished.later() }
                }
            }
        }
    }

    private func offers(_ o: RoomOffer) -> some View {
        rows(o.works.count + (o.caches.isEmpty ? 0 : 1) + o.unfinished.count) {
            ForEach(o.works) { w in tick(w, o.sizes.own[w.path] ?? w.size) }
            let shared = o.sizes.shared(finished.chosen), n = finished.chosen.count
            if n > 1, shared > 50_000_000 {
                OfferRow(symbol: "folder", name: n == 2 ? tr("Ikkalasiga umumiy fayllar") : n == 3 ? tr("Uçalasiga umumiy fayllar") : tr("\(n) tasiga umumiy fayllar"), detail: tr("Hammasi birga öçsa böşaydi"), size: shared)
            }
            if !o.caches.isEmpty {
                OfferRow(isOn: finished.withCaches, symbol: "shippingbox", name: tr("Qayta yaratiladigan keş"), detail: FinishedText.names(o.caches), size: o.cacheBytes) { finished.withCaches.toggle() }
            }
            if !o.unfinished.isEmpty {
                Text(tr("Tugamagan, tegilmaydi")).font(.ui(.small, .semibold)).foregroundStyle(CubeInk.soft).frame(maxWidth: .infinity, alignment: .leading).padding(EdgeInsets(top: 10, leading: 6, bottom: 2, trailing: 6)).accessibilityAddTraits(.isHeader)
                ForEach(o.unfinished) { w in OfferRow(isLocked: true, symbol: "arrow.triangle.branch", name: w.name, detail: FinishedText.why(w), size: w.size) }
            }
        }
    }
    /// More than fit scroll under the hand.
    @ViewBuilder private func rows(_ count: Int, @ViewBuilder _ all: () -> some View) -> some View {
        if count > 7 { ScrollView { VStack(spacing: 0, content: all) }.frame(height: 290) } else { VStack(spacing: 0, content: all) }
    }
    private func tick(_ w: FinishedWork, _ size: Int64?) -> some View {
        OfferRow(isOn: finished.chosen.contains(w.path), symbol: "arrow.triangle.branch", name: w.name, detail: FinishedText.state(w), size: size) {
            if finished.chosen.remove(w.path) == nil { finished.chosen.insert(w.path) }
        }
    }

    // MARK: Work that is done

    private func ask(_ works: [FinishedWork]) -> some View {
        let w = FinishedText.ask(works)
        return page(w.title, w.line) {
            if works.count == 1 {
                deeds {
                    deed(tr("Ha, öçir")) { finished.yes() }
                    deed(tr("Hozir emas"), isSoft: true) { finished.later() }
                }
                Button(tr("Bu loyihada doim ha")) { finished.always() }.font(.ui(.body)).buttonStyle(.words)
            } else {
                let size = works.filter { finished.chosen.contains($0.path) }.reduce(0) { $0 + ($1.size ?? 0) }
                rows(works.count) { ForEach(works) { tick($0, $0.size) } }
                deeds {
                    deed(tr("Ha, öçir · \(Format.size(size))")) { finished.yes() }.disabled(finished.chosen.isEmpty)
                    deed(tr("Hozir emas"), isSoft: true) { finished.later() }
                }
            }
        }
    }

    private func onlyHere(_ work: FinishedWork) -> some View {
        let w = FinishedText.onlyHere(work)
        return page(w.title, w.line) {
            deeds {
                deed(tr("Joyida qolsin")) { finished.later() }
                deed(tr("Baribir öçir"), isSoft: true) { finished.yes() }
            }
        }
    }

    private func done(_ out: FinishedOutcome) -> some View {
        let w = FinishedText.done(out)
        return page(w.title, w.line) {
            if !out.gone.isEmpty { deeds { deed(tr("Qaytariş"), isSoft: true) { finished.undo() } } }
        }
    }
}

/// How much is free, how much would be, and the limit the person has set.
struct RoomGauge: View {
    let now: Int64, after: Int64, limit: Int64
    var body: some View {
        GeometryReader { geo in
            let top = Double(max(after, limit)) * 1.22, w = geo.size.width
            let x = { @Sendable (v: Int64) in w * Double(v) / top }
            ZStack(alignment: .topLeading) {
                Capsule().fill(BarInk.track).frame(height: 9).offset(y: 18)
                Capsule().fill(BarInk(light: Color(hex: 0x2563eb, 0.42), dark: Color(hex: 0x8db6ff, 0.42))).frame(width: max(9, x(after)), height: 9).offset(y: 18)
                Capsule().fill(BarInk.bar).frame(width: max(9, x(now)), height: 9).offset(y: 18)
                Capsule().fill(CubeInk.strong).frame(width: 2, height: 17).offset(x: x(limit) - 1, y: 14)
                Text(tr("çegara \(Int(limit / 1_000_000_000))")).fixedSize().foregroundStyle(CubeInk.soft).alignmentGuide(.leading) { d in -min(max(0, x(limit) - d.width / 2), w - d.width) }
                // Where they would run into each other the title has said it already.
                if x(after) - x(now) > 96 { Text(tr("hozir \(Format.parts(now).number)")).fixedSize().foregroundStyle(CubeInk.soft).alignmentGuide(.leading) { d in -max(0, x(now) - d.width) }.offset(y: 30) }
                Text(tr("keyin \(Format.size(after))")).fontWeight(.semibold).fixedSize().alignmentGuide(.leading) { d in -max(0, x(after) - d.width) }.offset(y: 30)
            }
            .font(.ui(.small, digits: true))
        }
        .frame(height: 47)
        .padding(.horizontal, 6)
        .accessibilityElement()
        .accessibilityLabel(tr("hozir \(Format.size(now))") + ", " + tr("keyin \(Format.size(after))"))
    }
}

/// One line of an offer: ticked or not, or only shown.
private struct OfferRow: View {
    /// nil where nothing can be chosen.
    var isOn: Bool?
    var isLocked = false
    let symbol: String, name: String, detail: String, size: Int64?
    var toggle: (() -> Void)?

    var body: some View {
        if let toggle, let isOn {
            Button(action: toggle) { row }.buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityAddTraits(isOn ? .isSelected : [])
        } else { row.opacity(isLocked ? 0.78 : 1).accessibilityElement(children: .combine) }
    }
    private var row: some View {
        HStack(spacing: 10) {
            Group {
                if let isOn { SquareTick(isOn: isOn, isByTheCube: true) } else if isLocked { Image(systemName: "lock.fill").font(.system(size: 12)).foregroundStyle(CubeInk.soft) } else { Color.clear }
            }
            .frame(width: 20, height: 20)
            Image(systemName: symbol).font(.system(size: 12, weight: .medium)).foregroundStyle(CubeInk.soft)
                .frame(width: 26, height: 26).background(BarInk.cell, in: RoundedRectangle(cornerRadius: 7, style: .continuous)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(name).font(.ui(.body, .medium)).truncationMode(.middle)
                Text(detail).font(.ui(.small)).foregroundStyle(CubeInk.soft)
            }
            .lineLimit(1)
            Spacer(minLength: 4)
            if let size { Text(Format.size(size)).font(.ui(.body, digits: true)).fixedSize() }
        }
        .padding(.horizontal, 6).padding(.vertical, 3)
        .frame(minHeight: 40)
        .contentShape(Rectangle())
    }
}

/// A box to tick, as large as a line of text.
struct SquareTick: View {
    let isOn: Bool
    var isByTheCube = false
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous), isDark = scheme == .dark
        ZStack {
            if isOn { shape.fill(Color(hex: 0x1c4fd6)); Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.white) }
            else {
                shape.fill(isByTheCube ? (isDark ? Color(hex: 0x0a1432, 0.35) : .white.opacity(0.6)) : .white.opacity(isDark ? 0.05 : 1))
                shape.strokeBorder(Color(hex: isByTheCube ? (isDark ? 0x5b6c9c : 0x8499cc) : isDark ? 0x6d7385 : 0xaab2c4), lineWidth: 1.6)
            }
        }
        .frame(width: 20, height: 20)
        .accessibilityHidden(true)
    }
}

/// Lines of about the same length instead of a long one and a single word.
struct Balanced: Layout {
    private func width(_ v: LayoutSubview, in room: CGFloat) -> CGFloat {
        let height = v.sizeThatFits(.init(width: room, height: nil)).height
        guard v.sizeThatFits(.unspecified).height < height else { return room }
        var (low, high) = (room / 2, room)
        while high - low > 4 {
            let mid = (low + high) / 2
            if v.sizeThatFits(.init(width: mid, height: nil)).height > height { low = mid } else { high = mid }
        }
        return high
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let v = subviews.first else { return .zero }
        return v.sizeThatFits(.init(width: width(v, in: proposal.width ?? 352), height: nil))
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: CGPoint(x: bounds.midX, y: bounds.minY), anchor: .top, proposal: .init(width: width(subviews[0], in: proposal.width ?? 352), height: nil))
    }
}
