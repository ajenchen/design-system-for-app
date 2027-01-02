@testable import AppDesignSystem
import SwiftUI
import XCTest

/// How much room the sentence on the page before a permission has.
@MainActor
final class WelcomeTests: XCTestCase {
    @Observable
    final class Sentence {
        var words = ""
        var sheet = CGSize.zero
    }

    private struct Page: View {
        let sentence: Sentence

        var body: some View {
            WelcomePage("不遺漏任何提醒事項", message: "\(sentence.words)", picture: Color.gray) { Button("繼續") {} }
                .frame(width: sentence.sheet.width, height: sentence.sheet.height)
        }
    }

    /// The words of Reminders break into as many lines as there, in the three sheets that it has and in the one that iOS
    /// gives us on iPad: `permission-notifications`. So 72 is not too much. That it is 72 and not less only shows with
    /// letters that fill the line, because iOS makes the lines of a short text equally long.
    func testSentenceHasItsRoom() throws {
        let sentence = Sentence(), shown = try Shown(Page(sentence: sentence))
        defer { shown.close() }
        let height = { (words: String) throws -> CGFloat in
            sentence.words = words
            Shown.wait(0.2)
            return try XCTUnwrap(shown.all(UIScrollView.self).first).contentSize.height
        }
        let font = UIFont.preferredFont(forTextStyle: .title2)
        let letter = (String(repeating: "i", count: 100) as NSString).size(withAttributes: [.font: font]).width / 100
        for (width, high, expected) in [(402.0, 802.0, 3), (624, 840, 2), (653, 641, 2), (580, 640, 2)] {
            sentence.sheet = CGSize(width: width, height: high)
            let one = try height("在")
            let lines = { (words: String) in Int(((try height(words) - one) / font.lineHeight).rounded()) + 1 }
            let reminders = try lines("在提醒事項到期、指派給你，或者你靠近特定地點或與某人傳訊息時收到通知。")
            XCTAssertEqual(reminders, expected, "In a sheet of \(width)")
            let fitting = Int((width - 2 * 72) / letter)
            XCTAssertEqual(try lines(String(repeating: "i", count: fitting - 2)), 1, "In \(width) the sides have more than 72")
            XCTAssertEqual(try lines(String(repeating: "i", count: fitting + 2)), 2, "In \(width) the sides have less than 72")
        }
    }
}
