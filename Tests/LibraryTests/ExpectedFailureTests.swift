import XCTest

/// What XCTest does with a failure that is expected. `allowSlowEnd` in the tests of the screens rests on it: if a test ended
/// there, it would count as passed without having looked at anything after it.
@MainActor
final class ExpectedFailureTests: XCTestCase {
    private var hasGoneOn = false

    func testGoesOnAfterAnExpectedFailure() {
        continueAfterFailure = false
        // Runs also when the test has ended before its last line.
        addTeardownBlock { @MainActor in XCTAssertTrue(self.hasGoneOn, "XCTest ends a test at a failure that is expected") }
        expectSlowEnd()
        endSlowly()
        hasGoneOn = true
    }
}

/// Some of them expect it before the test begins.
final class ExpectedBeforeTests: XCTestCase {
    override func setUp() { expectSlowEnd() }

    func testCountsInTheTest() { endSlowly() }
}

final class ExpectedBeforeAsyncTests: XCTestCase {
    override func setUp() async throws { expectSlowEnd() }

    func testCountsInTheTest() { endSlowly() }
}

private extension XCTestCase {
    func expectSlowEnd() {
        let options = XCTExpectedFailure.Options()
        options.isStrict = false
        options.issueMatcher = { $0.compactDescription.contains("Failed to terminate") }
        XCTExpectFailure("As when an app takes long to end", options: options)
    }

    func endSlowly() { XCTFail("Failed to terminate dev.example.catalog:1: Failed to terminate dev.example.catalog:0") }
}
