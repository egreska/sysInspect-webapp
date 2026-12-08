//
//  PostalAddressTests.swift
//  Systems InspectorTests
//

import XCTest
@testable import Systems_Inspector

final class PostalAddressTests: XCTestCase {
    func testStreetOnly() {
        let lines = PostalAddress.lines(street: "  1 Main  ", city: nil, state: "", zip: "  ")
        XCTAssertEqual(lines.street, "1 Main")
        XCTAssertNil(lines.cityLine)
        XCTAssertEqual(lines.oneLine, "1 Main")
    }

    func testCityStandsWithoutAStreet() {
        let lines = PostalAddress.lines(street: nil, city: "Austin", state: "TX", zip: "78701")
        XCTAssertNil(lines.street)
        XCTAssertEqual(lines.cityLine, "Austin, TX 78701")
        XCTAssertEqual(lines.oneLine, "Austin, TX 78701")
    }

    func testOneLineJoinsStreetAndCity() {
        let lines = PostalAddress.lines(street: "1 Main", city: "Austin", state: "TX", zip: "78701")
        XCTAssertEqual(lines.street, "1 Main")
        XCTAssertEqual(lines.cityLine, "Austin, TX 78701")
        XCTAssertEqual(lines.oneLine, "1 Main, Austin, TX 78701")
    }

    func testNoPartsIsNoLine() {
        let lines = PostalAddress.lines(street: " ", city: nil, state: "", zip: "\n")
        XCTAssertNil(lines.street)
        XCTAssertNil(lines.cityLine)
        XCTAssertNil(lines.oneLine)
    }
}
