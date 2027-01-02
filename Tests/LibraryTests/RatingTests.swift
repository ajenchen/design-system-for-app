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
}
