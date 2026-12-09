//
//  AccessCodeCoordinatorTests.swift
//  Systems InspectorTests
//

import XCTest
@testable import Systems_Inspector

@MainActor
final class AccessCodeCoordinatorTests: XCTestCase {
    private var suiteName: String!
    private var suite: UserDefaults!

    override func setUp() async throws {
        try await super.setUp()
        suiteName = "si.coordinator.\(UUID().uuidString)"
        suite = UserDefaults(suiteName: suiteName)!
        suite.removePersistentDomain(forName: suiteName)
        UserManager.shared.use(suite)
        AccessCodeCoordinator.shared.clearCustomerToOpen()
    }

    override func tearDown() async throws {
        AccessCodeCoordinator.shared.clearCustomerToOpen()
        UserManager.shared.use(.standard)
        suite.removePersistentDomain(forName: suiteName)
        suite = nil
        try await super.tearDown()
    }

    func testShowMainAppInstallsTheTabs() {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        AccessCodeCoordinator.shared.showMainApp(in: window)
        XCTAssertTrue(window.rootViewController is MainTabBarController)
    }

    func testShowMainAppLeavesTheTabsInPlace() {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        AccessCodeCoordinator.shared.showMainApp(in: window)
        let tabs = window.rootViewController
        AccessCodeCoordinator.shared.showMainApp(in: window)
        XCTAssertTrue(window.rootViewController === tabs)
    }

    func testBypassWithoutASessionInstallsLogin() {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        AccessCodeCoordinator.shared.showBypassRoot(in: window)
        let navigation = window.rootViewController as? UINavigationController
        let login = navigation?.viewControllers.first as? LoginViewController
        XCTAssertEqual(navigation?.viewControllers.count, 1)
        XCTAssertNotNil(login)
        XCTAssertEqual(login?.canCreateAccount, true)
    }

    func testBypassWithASessionInstallsTheTabs() {
        suite.set(UUID().uuidString, forKey: "currentUserID")
        UserManager.shared.use(suite)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        AccessCodeCoordinator.shared.showBypassRoot(in: window)
        XCTAssertTrue(window.rootViewController is MainTabBarController)
    }

    func testCustomerToOpenIsConsumedOnceAndClearedWithTheScene() {
        AccessCodeCoordinator.shared.noteCustomerToOpen("customer-1")
        XCTAssertEqual(AccessCodeCoordinator.shared.consumeCustomerToOpen(), "customer-1")
        XCTAssertNil(AccessCodeCoordinator.shared.consumeCustomerToOpen())
        AccessCodeCoordinator.shared.noteCustomerToOpen("customer-2")
        AccessCodeCoordinator.shared.clearCustomerToOpen()
        XCTAssertNil(AccessCodeCoordinator.shared.consumeCustomerToOpen())
    }
}
