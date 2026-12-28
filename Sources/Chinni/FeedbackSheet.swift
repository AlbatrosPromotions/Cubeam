import AppKit
import ChinniCore
import SwiftUI

/// Where the feedback goes and what is written so far. The draft outlives the window, so closing it by mistake loses nothing.
@MainActor @Observable
final class FeedbackModel {
    /// `sent` holds the way to an answer.
    enum Stage: Equatable { case writing, sending, sent(URL?) }

    var isShown = false
    var kind = Feedback.Kind.bug
    var text = ""
    var hasFacts = true
    private(set) var facts: [String] = []
    private(set) var stage = Stage.writing
    private(set) var trouble: Feedback.Trouble?
    @ObservationIgnored private var task: Task<Void, Never>?

    /// The bot's address in Info.plist. Empty until there is one, and then nothing about feedback is shown.
    static let address: URL? = {
        #if DEBUG
        if let test = ProcessInfo.processInfo.environment["CHINNI_FEEDBACK_URL"] { return Feedback.address(test) }
        #endif
        return Feedback.address(Bundle.main.object(forInfoDictionaryKey: "ChinniFeedback") as? String)
    }()

    var draft: Feedback { Feedback(kind: kind, text: text, facts: hasFacts ? facts : []) }
    var isSent: Bool { if case .sent = stage { true } else { false } }

    func open(at section: Section, access: FullAccess) {
        facts = Feedback.facts(version: Updates.current, section: section.title, access: access)
        stage = .writing
        trouble = nil
        isShown = true
    }

    func send() {
        guard stage == .writing, draft.canGo, let address = Self.address else { return }
        let draft = draft
        stage = .sending
        trouble = nil
        task = Task {
            do throws(Feedback.Trouble) {
                let reply = try await draft.send(to: address)
                // It has arrived, even if the window was closed meanwhile.
                text = ""
                if !Task.isCancelled { stage = .sent(reply) }
            } catch {
                guard !Task.isCancelled else { return }
                trouble = error
                stage = .writing
            }
        }
    }
    func close() {
        task?.cancel()
        isShown = false
    }
}

/// Beside the language, in the same dress: the sidebar has no room for one more row.
struct FeedbackButton: View {
    @Environment(AppModel.self) private var model
    @State private var hovering = false

    var body: some View {
        Button { model.showFeedback() } label: {
            Text(tr("Fikr"))
                .font(.ui(.small, .semibold))
                .foregroundStyle(hovering ? AnyShapeStyle(.primary) : AnyShapeStyle(.soft))
                .padding(.horizontal, 8)
                .frame(height: 22)
                .background(.primary.opacity(hovering ? 0.09 : 0.05), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .fixedSize()
        .onHover { hovering = $0 }
        .help(tr("Fikr bildiriş"))
        .accessibilityLabel(tr("Fikr bildiriş"))
    }
}

struct FeedbackSheet: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let f = app.feedback
        VStack(alignment: .leading, spacing: 0) {
            Text(f.isSent ? tr("Fikringiz qabul qilindi") : tr("Fikringizni yozing")).display(.medium).accessibilityAddTraits(.isHeader)
            Text(f.isSent ? tr("Rahmat. Javob oliş yoki ekran rasmini yuboriş uçun Telegramda davom eting. Şunda ismingiz körinadi.")
                 : tr("Xabar Cubeam muallifiga yuboriladi"))
                .font(.ui(.body)).lineSpacing(3).foregroundStyle(.soft).fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)
            if !f.isSent {
                Group {
                    KindPicker().padding(.top, 18)
                    MessageCard().padding(.top, 10)
                }
                .disabled(f.stage == .sending)
                footnote(f).padding(.top, 10)
            }
            buttons(f).padding(.top, f.isSent ? 26 : 20)
        }
        .padding(28)
        .frame(width: 520, alignment: .leading)
        .interactiveDismissDisabled()
        .animation(.easeOut(duration: 0.2), value: f.stage)
    }

    private func footnote(_ f: FeedbackModel) -> some View {
        let trouble: String? = if f.draft.excess > 0 { tr("Matn \(f.draft.excess) belgiga uzun. Qisqartiriş kerak.") } else {
            switch f.trouble {
            case .offline: tr("Internetga ulanib bölmadi. Keyinroq qayta urinib köring.")
            case .refused: tr("Xabar yuborilmadi. Bir daqiqadan keyin qayta urinib köring.")
            case .blocked: tr("Bu tarmoqdan xabar qabul qilinmaydi.")
            case nil: nil
            }
        }
        return Text(trouble ?? tr("Ismingiz va fayl nomlari qöşilmaydi."))
            .font(.ui(.note, trouble == nil ? .regular : .medium, digits: true))
            .foregroundStyle(trouble == nil ? AnyShapeStyle(.soft) : AnyShapeStyle(Warn()))
            .fixedSize(horizontal: false, vertical: true)
    }

    /// What is kept besides the letters in the card. Small and out of the way, but always there to read before sending: `Feedback.notice` tells the bot that it was.
    private var notice: some View {
        Text(tr("Matn saqlanadi va Cubeamʼni yaxşilaş uçun örganiladi. Xavfsizlik uçun yuborilgan vaqt va IP manzil ham saqlanadi."))
            .font(.ui(.small)).lineSpacing(1).foregroundStyle(.faint)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func buttons(_ f: FeedbackModel) -> some View {
        HStack(alignment: .bottom, spacing: 20) {
            if !f.isSent { notice }
            Spacer(minLength: 0)
            HStack(spacing: 12) {
                if case .sent(let reply) = f.stage {
                    if let reply { Button(tr("Telegramda davom etiş")) { NSWorkspace.shared.open(reply); f.close() }.buttonStyle(QuietButtonStyle()) }
                    Button(tr("Tayyor")) { f.close() }.buttonStyle(GlazeButtonStyle()).keyboardShortcut(.defaultAction)
                } else {
                    Button(tr("Yopiş")) { f.close() }.buttonStyle(QuietButtonStyle()).keyboardShortcut(.cancelAction)
                    // It stays lit while the message is on its way: a grey button would look as if nothing had happened, and somebody would press again. `send` lets only one go.
                    Button { f.send() } label: { SendLabel(isSending: f.stage == .sending) }.buttonStyle(GlazeButtonStyle())
                        .keyboardShortcut(.return, modifiers: .command)
                        .allowsHitTesting(f.stage != .sending)
                        .disabled(!f.draft.canGo)
                }
            }
            .fixedSize()
        }
    }
}

/// As wide as the longer of its two words, so that nothing beside it moves.
private struct SendLabel: View {
    let isSending: Bool
    var body: some View {
        ZStack {
            Text(tr("Yuboriş")).opacity(isSending ? 0 : 1).accessibilityHidden(isSending)
            HStack(spacing: 8) {
                ProgressView().controlSize(.small).environment(\.colorScheme, .dark)
                Text(tr("Yuborilmoqda"))
            }
            .opacity(isSending ? 1 : 0).accessibilityHidden(!isSending)
        }
    }
}

private struct KindPicker: View {
    @Environment(AppModel.self) private var app
    @Namespace private var marker

    var body: some View {
        let f = app.feedback
        HStack(spacing: 2) {
            ForEach(Feedback.Kind.allCases, id: \.self) { kind in
                let isOn = f.kind == kind
                Button { withAnimation(.spring(duration: 0.3, bounce: 0.12)) { f.kind = kind } } label: {
                    Text(kind.title.text)
                        .font(.ui(.body, .medium))
                        .foregroundStyle(isOn ? AnyShapeStyle(.primary) : AnyShapeStyle(.soft))
                        .padding(.horizontal, 13)
                        .frame(height: 30)
                        .background { if isOn { Capsule().fill(.primary.opacity(0.09)).matchedGeometryEffect(id: "kind", in: marker) } }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }
}

/// The message itself, as it will arrive: the person writes inside it, and what Cubeam adds stands below in the same card.
private struct MessageCard: View {
    @Environment(AppModel.self) private var app
    @Environment(\.colorScheme) private var scheme
    @FocusState private var focused: Bool

    var body: some View {
        @Bindable var f = app.feedback
        VStack(alignment: .leading, spacing: 0) {
            Text(f.draft.heading).font(.ui(.note, .semibold)).foregroundStyle(Palette.mark(scheme))
                .contentTransition(.opacity)
                .padding(.horizontal, 16).padding(.top, 14)
            // The hidden text gives the height, and the editor scrolls once it is full.
            Text(f.text.isEmpty ? " " : f.text + " ").font(.ui(.strong)).lineSpacing(4).hidden()
                .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
                .frame(maxHeight: 210)
                .fixedSize(horizontal: false, vertical: true)
                .overlay(alignment: .topLeading) {
                    TextEditor(text: $f.text)
                        .font(.ui(.strong)).lineSpacing(4)
                        .scrollContentBackground(.hidden)
                        // With a mouse macOS would keep a scroller standing here all the time.
                        .scrollIndicators(.never)
                        .focused($focused)
                        .tint(Palette.mark(scheme))
                        // The editor keeps five points on each side for itself.
                        .padding(.horizontal, -5)
                        .accessibilityLabel(tr("Xabar matni"))
                }
                .overlay(alignment: .topLeading) {
                    if f.text.isEmpty { Text(hint(f.kind)).font(.ui(.strong)).foregroundStyle(.faint).allowsHitTesting(false).accessibilityHidden(true) }
                }
                .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 12)
            Divider().opacity(0.6).padding(.horizontal, 16)
            Button { f.hasFacts.toggle() } label: {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(f.facts, id: \.self) { Text($0).font(.ui(.note)).foregroundStyle(.soft) }
                    }
                    .opacity(f.hasFacts ? 1 : 0.45)
                    Spacer(minLength: 12)
                    Tick(isOn: f.hasFacts)
                }
                .padding(.horizontal, 16).padding(.vertical, 13)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(f.hasFacts ? tr("Bu qatorlarsiz yuboriş") : tr("Bu qatorlarni qöşiş"))
            .accessibilityAddTraits(f.hasFacts ? .isSelected : [])
        }
        .background(.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .animation(.easeOut(duration: 0.15), value: f.hasFacts)
        .onAppear { focused = true }
    }

    private func hint(_ kind: Feedback.Kind) -> String {
        switch kind {
        case .bug: tr("Masalan: tekşiriş yarmida töxtab qoldi")
        case .idea: tr("Masalan: har hafta avtomatik tekşirilsa, yaxşi bölardi")
        case .other: tr("Masalan: töliq disk ruxsati nima uçun kerak?")
        }
    }
}
