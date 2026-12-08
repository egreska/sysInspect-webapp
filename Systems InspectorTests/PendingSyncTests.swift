//
//  PendingSyncTests.swift
//  Systems InspectorTests
//

import CoreData
import XCTest
@testable import Systems_Inspector

final class PendingSyncTests: XCTestCase {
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

    func testSyncedResultClearsEveryPendingMark() {
        let pending = Customer(context: context)
        pending.name = "Paused"
        pending.pendingSync = true
        let settled = Customer(context: context)
        settled.name = "Synced"
        settled.pendingSync = false

        PendingSync.clearMarks(in: context)

        XCTAssertFalse(pending.pendingSync)
        XCTAssertFalse(settled.pendingSync)
    }
}
