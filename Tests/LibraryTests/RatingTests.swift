@testable import AppDesignSystem
import XCTest

/// What a product divides by the number of people who gave stars, also when there are none.
@MainActor
final class RatingTests: XCTestCase {
    func testAverageOfNobody() {
        let (sum, people) = (0.0, 0.0)
        for average in [sum / people, 5 / people, -5 / people] {
            XCTAssertEqual("\(Rating(average))", "\(Rating(0.0))")
        }
        XCTAssertNotEqual("\(Rating(4.0))", "\(Rating(0.0))")
    }

    /// Both say 4.5, and so both show as many stars. What is a little less says 4.4.
    func testStarsGoWithWhatIsWritten() {
        XCTAssertEqual("\(Rating(4.46))", "\(Rating(4.5))")
        XCTAssertNotEqual("\(Rating(4.44))", "\(Rating(4.5))")
    }
}
