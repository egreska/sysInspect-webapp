//
//  DateWindowTests.swift
//  Systems InspectorTests
//

import XCTest
@testable import Systems_Inspector

final class DateWindowTests: XCTestCase {
    private var calendar: Calendar!

    override func setUp() {
        super.setUp()
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        self.calendar = calendar
    }

    func testSentencesStayTheWordsTheScreenShows() {
        XCTAssertEqual(DateWindow.last7Days.sentence(calendar: calendar), "Last 7 days")
        XCTAssertEqual(DateWindow.last30Days.sentence(calendar: calendar), "Last 30 days")
        let start = day("2026-12-01")
        let end = day("2026-12-07")
        XCTAssertEqual(
            DateWindow.custom(start: start, end: end).sentence(calendar: calendar),
            "2026-12-01 – 2026-12-07"
        )
    }

    func testStoredPresetRoundTrips() {
        XCTAssertEqual(DateWindow.parse("7days", calendar: calendar), .last7Days)
        XCTAssertEqual(DateWindow.parse("30days", calendar: calendar), .last30Days)
        let window = DateWindow.custom(start: day("2026-12-07"), end: day("2026-12-07"))
        let stored = window.storedValue(calendar: calendar)
        XCTAssertEqual(stored, "custom:2026-12-07:2026-12-07")
        XCTAssertEqual(DateWindow.parse(stored, calendar: calendar), window)
    }

    func testBareISODateAndAReversedRangeAreNotAWindow() {
        XCTAssertNil(DateWindow.parse("2026-12-07", calendar: calendar))
        XCTAssertNil(DateWindow.parse("custom:2026-12-08:2026-12-01", calendar: calendar))
        XCTAssertNil(DateWindow.parse("custom:nope", calendar: calendar))
    }

    func testLast7DaysRunsFromThatInstantThroughNow() {
        let now = moment("2026-12-07 15:00")
        let window = DateWindow.last7Days
        XCTAssertTrue(window.contains(now, now: now, calendar: calendar))
        XCTAssertTrue(window.contains(moment("2026-11-30 15:00"), now: now, calendar: calendar))
        XCTAssertFalse(window.contains(moment("2026-11-30 14:59"), now: now, calendar: calendar))
        XCTAssertFalse(window.contains(moment("2026-12-07 15:01"), now: now, calendar: calendar))
    }

    func testASingleDayIncludesTheEveningAndStopsAtTheNextCalendarDay() {
        let window = DateWindow.custom(start: day("2026-03-08"), end: day("2026-03-08"))
        let now = moment("2026-03-08 12:00")
        XCTAssertTrue(window.contains(moment("2026-03-08 23:30"), now: now, calendar: calendar))
        XCTAssertFalse(window.contains(moment("2026-03-09 00:30"), now: now, calendar: calendar))
    }

    private func day(_ text: String) -> Date {
        moment(text + " 00:00")
    }

    private func moment(_ text: String) -> Date {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        formatter.isLenient = false
        return formatter.date(from: text)!
    }
}
