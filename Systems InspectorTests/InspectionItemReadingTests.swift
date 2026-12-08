//
//  InspectionItemReadingTests.swift
//  Systems InspectorTests
//

import XCTest
@testable import Systems_Inspector

final class InspectionItemReadingTests: XCTestCase {
    func testBlankLocationAndBayReadNA() {
        for value in [nil, "", "  ", "\n"] as [String?] {
            let reading = InspectionItemReading.read(location: value, bay: value, issueLabels: [])
            XCTAssertEqual(reading.location, "N/A")
            XCTAssertEqual(reading.bay, "N/A")
            XCTAssertNil(reading.recordedBay)
        }
    }

    func testRecordedLocationAndBayAreTrimmed() {
        let reading = InspectionItemReading.read(location: "  Aisle 1  ", bay: "  B2 ", issueLabels: ["• Beam"])
        XCTAssertEqual(reading.location, "Aisle 1")
        XCTAssertEqual(reading.bay, "B2")
        XCTAssertEqual(reading.recordedBay, "B2")
    }

    func testEmptyIssueListReadsNoIssues() {
        let reading = InspectionItemReading.read(location: "Aisle", bay: nil, issueLabels: [])
        XCTAssertTrue(reading.issuesAreEmpty)
        XCTAssertEqual(reading.issueLines, ["No issues"])
        XCTAssertEqual(reading.issueText, "No issues")
        XCTAssertEqual(reading.csvIssues, "No issues")
    }

    func testIssueLabelsJoinWithANewlineAndASemicolon() {
        let reading = InspectionItemReading.read(
            location: "Aisle",
            bay: "B2",
            issueLabels: ["• Beam", "• Anchor"]
        )
        XCTAssertFalse(reading.issuesAreEmpty)
        XCTAssertEqual(reading.issueLines, ["• Beam", "• Anchor"])
        XCTAssertEqual(reading.issueText, "• Beam\n• Anchor")
        XCTAssertEqual(reading.csvIssues, "• Beam; • Anchor")
    }
}
