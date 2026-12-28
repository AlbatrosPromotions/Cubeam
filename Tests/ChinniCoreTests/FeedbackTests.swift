import Foundation
import Testing
@testable import ChinniCore

@Suite struct FeedbackTests {
    /// The window shows these three parts, so nothing else may be in the message.
    @Test func theMessageIsWhatTheWindowShows() {
        let f = Feedback(kind: .bug, text: "  Xarita oçilmadi\n", facts: ["Cubeam 0.7.1, macOS 27.3", "Mac16,1"])
        #expect(f.message == "\(f.heading)\n\nXarita oçilmadi\n\nCubeam 0.7.1, macOS 27.3\nMac16,1")
        #expect(Feedback(kind: .idea, text: "Salom").message.hasSuffix("\n\nSalom"))
    }

    /// The bot keeps the address only when this number says that the window led to the page that speaks of it.
    @Test func theBotHearsThatTheNoticeWasThere() throws {
        let f = Feedback(kind: .bug, text: "Salom", facts: ["Cubeam 0.21.0, macOS 27.3"])
        let sent = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(f.packet)) as? [String: Any])
        #expect(Set(sent.keys) == ["text", "notice"] && sent["text"] as? String == f.message && sent["notice"] as? Int == 2)
        let window = try String(contentsOf: URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../Sources/Chinni/FeedbackSheet.swift").standardizedFileURL, encoding: .utf8)
        let writing = try #require(window.range(of: "if !f.isSent {").map { window[$0.upperBound...] }), link = try #require(writing.range(of: "PrivacyLink()"))
        #expect(!writing[..<link.lowerBound].contains("private func"), "the link stands beside the words, not somewhere else in the file")
    }

    /// `bot/worker.js` turns away any other first line.
    @Test func theBotKnowsEveryHeading() throws {
        for kind in Feedback.Kind.allCases {
            for language in Language.allCases {
                let heading = "#chinni \(kind.title.text(in: language))"
                #expect(heading.wholeMatch(of: /#chinni [^\n#·]{1,40}/) != nil, "\(heading)")
            }
        }
        let bot = try String(contentsOf: URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../bot/worker.js").standardizedFileURL, encoding: .utf8)
        let most = try #require(bot.firstMatch(of: /const MOST = (\d+);/).flatMap { Int($0.1) })
        #expect(bot.contains("/^#chinni [^\\n#·]{1,40}$/"))
        let longest = Feedback(kind: .other, text: String(repeating: "a", count: Feedback.limit), facts: Feedback.facts(version: "10.10.10", section: "Dasturçi axlati", access: .unknown))
        #expect(longest.canGo && longest.message.utf16.count <= most)
    }

    @Test func whatCannotGo() {
        #expect(!Feedback(kind: .bug, text: " \n ").canGo)
        #expect(!Feedback(kind: .bug, text: String(repeating: "a", count: Feedback.limit + 1)).canGo)
        // The bot counts an emoji as several letters.
        #expect(Feedback(kind: .bug, text: String(repeating: "👍", count: Feedback.limit)).excess == Feedback.limit)
    }

    @Test func factsNameNobody() {
        let all = Feedback.facts(version: "0.7.1", section: "Boş sahifa", access: .given).joined(separator: "\n")
        #expect(all.contains("0.7.1") && all.contains("macOS"))
        #expect(!all.contains(NSUserName()) && !all.contains(NSFullUserName()) && !all.contains(ProcessInfo.processInfo.hostName))
    }

    @Test func opensOnlyTelegram() {
        func link(_ s: String) -> URL? { Feedback.replyLink(Data(#"{"reply":"\#(s)"}"#.utf8)) }
        #expect(link("https://t.me/chinni_bot?start=5_ab")?.absoluteString == "https://t.me/chinni_bot?start=5_ab")
        for bad in ["http://t.me/a", "https://t.me.evil.com/a", "https://evil.com/t.me", "file:///etc/passwd", "tg://resolve?domain=a", ""] { #expect(link(bad) == nil, "\(bad)") }
        #expect(Feedback.replyLink(Data("salom".utf8)) == nil)
    }

    @Test func noAddressMeansNoButton() {
        #expect(Feedback.address(nil) == nil && Feedback.address("") == nil && Feedback.address("salom") == nil && Feedback.address("http://example.com") == nil)
        #expect(Feedback.address("https://chinni-fikr.sinov.workers.dev") != nil)
    }
}
