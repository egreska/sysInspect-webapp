//
//  LatestCallTests.swift
//  Systems InspectorTests
//

import XCTest
@testable import Systems_Inspector

final class LatestCallTests: XCTestCase {
    func testALaterCallMakesTheEarlierOneStale() {
        let latest = LatestCall()
        let first = latest.begin()
        XCTAssertTrue(latest.isCurrent(first))
        let second = latest.begin()
        XCTAssertFalse(latest.isCurrent(first))
        XCTAssertTrue(latest.isCurrent(second))
        XCTAssertEqual(latest.token, second)
    }

    func testReadingTheTokenDoesNotStartACall() {
        let latest = LatestCall()
        let call = latest.begin()
        XCTAssertEqual(latest.token, call)
        XCTAssertTrue(latest.isCurrent(latest.token))
        XCTAssertEqual(latest.token, call)
    }
}
