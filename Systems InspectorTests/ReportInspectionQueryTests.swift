//
//  ReportInspectionQueryTests.swift
//  Systems InspectorTests
//

import CoreData
import XCTest
@testable import Systems_Inspector

final class ReportInspectionQueryTests: XCTestCase {
    private var container: NSPersistentContainer!
    private var context: NSManagedObjectContext!

    override func setUp() {
        super.setUp()
        guard let model = NSManagedObjectModel.mergedModel(from: [Bundle(for: CoreDataManager.self)]) else {
            XCTFail("Missing Core Data model")
            return
        }
        container = NSPersistentContainer(name: "Systems_Inspector", managedObjectModel: model)
        let description = NSPersistentStoreDescription()
        description.type = NSInMemoryStoreType
        description.shouldAddStoreAsynchronously = false
        container.persistentStoreDescriptions = [description]
        var loadError: Error?
        container.loadPersistentStores { _, error in
            loadError = error
        }
        XCTAssertNil(loadError)
        context = container.viewContext
    }

    override func tearDown() {
        context = nil
        container = nil
        super.tearDown()
    }

    func testReportListKeepsThisSessionAndDropsAMissingStamp() throws {
        let session = UUID()
        let other = UUID()
        _ = makeInspection(userId: session, customerName: "Acme")
        _ = makeInspection(userId: other, customerName: "Acme")
        _ = makeInspection(userId: nil, customerName: "Acme")

        let request: NSFetchRequest<Inspection> = Inspection.fetchRequest()
        request.predicate = ReportInspectionQuery.predicate(sessionUserId: session, filters: [])
        let rows = try context.fetch(request)
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows.first?.userId, session)
    }

    func testReportListIsEmptyWithoutASession() throws {
        _ = makeInspection(userId: UUID(), customerName: "Acme")
        let request: NSFetchRequest<Inspection> = Inspection.fetchRequest()
        request.predicate = ReportInspectionQuery.predicate(sessionUserId: nil, filters: [])
        XCTAssertTrue(try context.fetch(request).isEmpty)
    }

    func testCustomerFilterStillRequiresTheStamp() throws {
        let session = UUID()
        _ = makeInspection(userId: session, customerName: "Acme")
        _ = makeInspection(userId: session, customerName: "Other")
        _ = makeInspection(userId: nil, customerName: "Acme")

        let request: NSFetchRequest<Inspection> = Inspection.fetchRequest()
        request.predicate = ReportInspectionQuery.predicate(
            sessionUserId: session,
            filters: [Filter(key: "customer", value: "Acme")]
        )
        let rows = try context.fetch(request)
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows.first?.customer?.name, "Acme")
    }

    func testLast7DaysKeepsTheInstantSevenDaysAgoAndDropsTheMinuteBefore() throws {
        let session = UUID()
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = Date(timeIntervalSince1970: 1_765_123_200) // 2025-12-07 16:00 UTC
        let inside = calendar.date(byAdding: .day, value: -7, to: now)!
        let before = inside.addingTimeInterval(-60)
        _ = makeInspection(userId: session, customerName: "Acme", date: inside)
        _ = makeInspection(userId: session, customerName: "Acme", date: before)
        _ = makeInspection(userId: session, customerName: "Acme", date: now)

        let request: NSFetchRequest<Inspection> = Inspection.fetchRequest()
        request.predicate = ReportInspectionQuery.predicate(
            sessionUserId: session,
            filters: [Filter(key: "date", value: "7days")],
            now: now,
            calendar: calendar
        )
        let rows = try context.fetch(request)
        XCTAssertEqual(rows.count, 2)
        XCTAssertFalse(rows.contains { $0.date == before })
    }

    func testBareISODateDoesNotNarrowTheList() throws {
        let session = UUID()
        _ = makeInspection(userId: session, customerName: "Acme", date: Date(timeIntervalSince1970: 0))
        _ = makeInspection(userId: session, customerName: "Acme", date: Date(timeIntervalSince1970: 1_765_123_200))

        let request: NSFetchRequest<Inspection> = Inspection.fetchRequest()
        request.predicate = ReportInspectionQuery.predicate(
            sessionUserId: session,
            filters: [Filter(key: "date", value: "2026-12-07")]
        )
        XCTAssertEqual(try context.fetch(request).count, 2)
    }

    private func makeInspection(userId: UUID?, customerName: String, date: Date? = nil) -> Inspection {
        let customer = Customer(context: context)
        customer.id = UUID()
        customer.name = customerName
        let inspection = Inspection(context: context)
        inspection.id = UUID()
        inspection.userId = userId
        inspection.date = date
        inspection.customer = customer
        return inspection
    }
}
