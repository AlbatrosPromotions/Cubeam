import ChinniCore
import SwiftUI

/// What stands beside the icon, how long the Mac stays awake, and whether the panel comes up with the Mac.
struct BarSettings: View {
    @Environment(BarModel.self) private var model

    var body: some View {
        SideHead(tr("Sozlamalar"))
        Text(tr("Belgi yonidagi son")).font(.panelText).paint(.soft).line().padding(.top, 10).padding(.bottom, 6).accessibilityAddTraits(.isHeader)
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible())], spacing: 6) {
            ForEach(BarModel.Beside.allCases, id: \.self) { b in
                BesideBox(beside: b, isOn: model.beside == b) { model.beside = b; BarControl.tellChanged() }
            }
        }
        SideRule().padding(.top, 4)
        // The person decided how long, and the Mac goes to sleep by itself again after that.
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 0) {
                Text(tr("Uyqu rejimini bloklaş")).font(.panelText).paint(.text).line()
                if let until = model.awakeUntil { Text(until == .distantFuture ? tr("Öçirilguniça") : tr("\(BarText.time(until)) gaça")).font(.panelText).paint(.soft).line() }
            }
            Spacer(minLength: 0)
            if model.awakeUntil == nil {
                ForEach([1.0, 3], id: \.self) { h in WordButton(title: tr("\(Int(h)) soat"), id: "awake-\(Int(h))") { model.stayAwake(h) }.padding(.leading, 8) }
                WordButton(title: "∞", id: "awake") { model.stayAwake(nil) }.padding(.leading, 8).accessibilityLabel(tr("Öçirilguniça"))
            } else { PanelSwitch(isOn: true, isBusy: false, title: tr("Uyqu rejimiga ruxsat beriş"), id: "awake") { model.letSleep() } }
        }
        .frame(height: 46)
        HStack(spacing: 6) {
            Text(tr("Mac yonganda işga tuşiriş")).font(.panelText).paint(.text).lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            PanelSwitch(isOn: model.startsAtLogin, isBusy: false, title: tr("Mac yonganda işga tuşiriş"), id: "login") { model.setLogin(!model.startsAtLogin) }
        }
        .frame(height: 34)
        SideRule()
        VStack(alignment: .leading, spacing: 2) {
            WordButton(title: tr("Menyu qatoridan olib taşlaş"), id: "remove") { BarControl.remove() }
            Text(tr("Cubeam sozlamalarida qayta yoqiladi")).font(.panelText).paint(.soft).lineLimit(2)
        }
        .padding(.vertical, 6)
    }
}
private struct BesideBox: View {
    let beside: BarModel.Beside, isOn: Bool
    let run: @MainActor () -> Void
    @Environment(BarModel.self) private var model
    @State private var hovering = false
    var body: some View {
        Button(action: run) {
            VStack(spacing: 4) {
                BesidePicker.sample(beside, free: model.disk?.free).paint(.text).frame(height: 20)
                Text(BarText.short(beside)).font(.panelSmall).paint(.soft).lineLimit(1).minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 6).frame(maxWidth: .infinity).frame(height: 56)
            .background(isOn ? Ink.chosen : hovering ? .over : .cell, in: RoundedRectangle(cornerRadius: 9, style: .continuous)).contentShape(Rectangle())
        }
        .buttonStyle(.plain).pointed($hovering).place("beside-\(beside.rawValue)", corner: 11, gap: 1, run: run)
        .accessibilityElement(children: .ignore).accessibilityLabel(BarText.title(beside)).accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
    }
}
