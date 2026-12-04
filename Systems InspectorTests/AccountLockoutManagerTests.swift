//
//  AccountLockoutManagerTests.swift
//  Systems InspectorTests
//

import XCTest
@testable import Systems_Inspector

final class AccountLockoutManagerTests: XCTestCase {
    private var suite: String!
    private var defaults: UserDefaults!
    private var lockout: AccountLockoutManager!
    private let moment = Date(timeIntervalSince1970: 1_700_000_000)

    override func setUp() {
        super.setUp()
        suite = "si.lock.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
        let moment = moment
        lockout = AccountLockoutManager(defaults: defaults, now: { moment.addingTimeInterval(30) })
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        lockout = nil
        defaults = nil
        super.tearDown()
    }

    func testLegacyCleartextKeyMovesToAHashAndStillLocks() {
        let email = "Person@Example.com"
        defaults.set(4, forKey: "failedAttempts_\(email.lowercased())")
        defaults.set(moment, forKey: "lockoutTime_\(email.lowercased())")

        XCTAssertTrue(lockout.isAccountLocked(email: email))
        XCTAssertNil(defaults.object(forKey: "failedAttempts_\(email.lowercased())"))
        XCTAssertNil(defaults.object(forKey: "lockoutTime_\(email.lowercased())"))
        XCTAssertTrue(lockout.isAccountLocked(email: "person@example.com"))
    }

    func testANewMissDoesNotStoreTheEmail() {
        lockout.recordFailedAttempt(email: "secret@example.com")
        XCTAssertEqual(lockout.getRemainingAttempts(email: "Secret@Example.com"), 4)
        XCTAssertNil(defaults.object(forKey: "failedAttempts_secret@example.com"))
    }

    func testAnExistingHashWinsOverALegacyKey() {
        lockout.recordFailedAttempt(email: "person@example.com")
        defaults.set(4, forKey: "failedAttempts_person@example.com")
        XCTAssertEqual(lockout.getRemainingAttempts(email: "person@example.com"), 4)
        XCTAssertNil(defaults.object(forKey: "failedAttempts_person@example.com"))
    }
}
