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

    private func makeInspection(userId: UUID?, customerName: String) -> Inspection {
        let customer = Customer(context: context)
        customer.id = UUID()
        customer.name = customerName
        let inspection = Inspection(context: context)
        inspection.id = UUID()
        inspection.userId = userId
        inspection.customer = customer
        return inspection
    }
}
