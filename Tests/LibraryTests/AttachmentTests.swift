@testable import AppDesignSystem
import XCTest

/// How far an attachment is, whatever number the app has for it.
final class AttachmentTests: XCTestCase {
    func testProgressIsBetweenNothingAndAll() {
        for (given, expected) in [(0.45, 0.45), (-1, 0), (2, 1), (.nan, 0), (.infinity, 0)] as [(Double, Double)] {
            XCTAssertEqual(AttachmentStatus.uploading(given).progress, expected, "\(given)")
            XCTAssertEqual(AttachmentStatus.failed(progress: given).progress, expected, "\(given)")
        }
        XCTAssertNil(AttachmentStatus.ready.progress)
        XCTAssertNil(AttachmentStatus.uploading(nil).progress)
        XCTAssertNil(AttachmentStatus.failed().progress)
    }

    func testOnlyAFailureHasAReason() {
        XCTAssertNil(AttachmentStatus.ready.failure)
        XCTAssertNil(AttachmentStatus.uploading(1).failure)
        XCTAssertEqual(AttachmentStatus.failed(reason: "超過50 MB").failure, "超過50 MB")
        XCTAssertEqual(AttachmentStatus.failed().failure?.isEmpty, false)
    }
}
