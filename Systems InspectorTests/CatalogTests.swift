//
//  CatalogTests.swift
//  Systems InspectorTests
//

import CoreData
import XCTest
@testable import Systems_Inspector

final class CatalogTests: XCTestCase {
    var container: NSPersistentContainer!
    var context: NSManagedObjectContext!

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
        container.loadPersistentStores { _, error in loadError = error }
        XCTAssertNil(loadError)
        context = container.viewContext
    }

    override func tearDown() {
        context = nil
        container = nil
        super.tearDown()
    }

    func testModelIncludesCatalogNameAndSiteDocument() {
        XCTAssertNotNil(container.managedObjectModel.entitiesByName["CatalogName"])
        XCTAssertNotNil(container.managedObjectModel.entitiesByName["SiteDocument"])
        let customer = Customer(context: context)
        customer.siteRackingJSON = Data("{}".utf8)
        XCTAssertEqual(customer.siteRackingJSON, Data("{}".utf8))
        let doc = SiteDocument(context: context)
        doc.id = UUID()
        doc.customer = customer
        XCTAssertEqual(customer.siteDocuments?.count, 1)
    }

    func testFirstFetchSeedsUprightBeamManufacturersInListedOrder() {
        let userId = UUID()
        let names = Catalog.names(kind: .uprightBeamManufacturer, userId: userId, in: context)
        XCTAssertEqual(names, Catalog.uprightBeamManufacturerSeed)
        XCTAssertEqual(names.first, "Mecalux")
        XCTAssertEqual(names.last, "Republic Storage Products")
        _ = Catalog.names(kind: .uprightBeamManufacturer, userId: userId, in: context)
        let request = CatalogName.fetchRequest()
        request.predicate = NSPredicate(format: "userId == %@ AND kind == %@", userId as CVarArg, CatalogKind.uprightBeamManufacturer.rawValue)
        XCTAssertEqual(try context.count(for: request), Catalog.uprightBeamManufacturerSeed.count)
    }

    func testFirstFetchSeedsDeckTypes() {
        let userId = UUID()
        let names = Catalog.names(kind: .deckType, userId: userId, in: context)
        XCTAssertEqual(
            names,
            Catalog.deckTypeSeed.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        )
        XCTAssertFalse(names.contains("wire"))
        XCTAssertFalse(names.contains("particle"))
        XCTAssertFalse(names.contains("bar grate"))
        XCTAssertFalse(names.contains("other"))
    }

    func testRetiredDeckTypeSeedsAreReplacedAndCustomNamesKept() {
        let userId = UUID()
        for name in ["wire", "particle", "bar grate", "other", "Custom Deck"] {
            XCTAssertEqual(Catalog.add(name: name, kind: .deckType, userId: userId, in: context), .added(name))
        }
        let names = Catalog.names(kind: .deckType, userId: userId, in: context)
        XCTAssertFalse(names.contains("wire"))
        XCTAssertFalse(names.contains("particle"))
        XCTAssertFalse(names.contains("bar grate"))
        XCTAssertFalse(names.contains("other"))
        XCTAssertTrue(names.contains("Custom Deck"))
        XCTAssertTrue(names.contains("Welded Wire Decking"))
        XCTAssertTrue(names.contains("Upturned WF"))
    }

    func testSeedIsScopedByUser() {
        let a = UUID()
        let b = UUID()
        _ = Catalog.names(kind: .deckType, userId: a, in: context)
        _ = Catalog.names(kind: .deckType, userId: b, in: context)
        let request = CatalogName.fetchRequest()
        request.predicate = NSPredicate(format: "kind == %@", "deckType")
        XCTAssertEqual(try context.count(for: request), Catalog.deckTypeSeed.count * 2)
    }

    func testFirstFetchSeedsWireDeckManufacturersInListedOrder() {
        let userId = UUID()
        let names = Catalog.names(kind: .wireDeckManufacturer, userId: userId, in: context)
        XCTAssertEqual(names, Catalog.wireDeckManufacturerSeed)
        XCTAssertEqual(names.first, "Nashville Wire Products")
        XCTAssertEqual(names.last, "Husky Rack & Wire (Wireway Husky)")
        XCTAssertFalse(names.contains("UNARCO Material Handling"))
    }

    func testManufacturerListsAreSeparate() {
        let userId = UUID()
        let uprights = Catalog.names(kind: .uprightBeamManufacturer, userId: userId, in: context)
        let wireDeck = Catalog.names(kind: .wireDeckManufacturer, userId: userId, in: context)
        let crossBars = Catalog.names(kind: .crossBarManufacturer, userId: userId, in: context)
        let anchors = Catalog.names(kind: .anchorManufacturer, userId: userId, in: context)
        let rowSpacers = Catalog.names(kind: .rowSpacerManufacturer, userId: userId, in: context)
        XCTAssertEqual(crossBars, Catalog.crossBarManufacturerSeed)
        XCTAssertEqual(anchors, Catalog.anchorManufacturerSeed)
        XCTAssertEqual(rowSpacers, Catalog.rowSpacerManufacturerSeed)
        XCTAssertTrue(uprights.contains("Mecalux"))
        XCTAssertFalse(uprights.contains("Nashville Wire Products"))
        XCTAssertFalse(uprights.contains("Hilti"))
        XCTAssertTrue(wireDeck.contains("Nashville Wire Products"))
        XCTAssertFalse(wireDeck.contains("Mecalux"))
        XCTAssertTrue(crossBars.contains("Interlake Mecalux"))
        XCTAssertTrue(crossBars.contains("Unirak"))
        XCTAssertFalse(anchors.contains("Mecalux"))
        XCTAssertTrue(anchors.contains("Hilti"))
        XCTAssertTrue(rowSpacers.contains("Speedrack Products Group"))
        XCTAssertFalse(rowSpacers.contains("Hilti"))
    }

    func testAddedWireDeckManufacturerStaysAfterSeedNames() {
        let userId = UUID()
        _ = Catalog.names(kind: .wireDeckManufacturer, userId: userId, in: context)
        XCTAssertEqual(
            Catalog.add(name: "Custom Wire", kind: .wireDeckManufacturer, userId: userId, in: context),
            .added("Custom Wire")
        )
        let names = Catalog.names(kind: .wireDeckManufacturer, userId: userId, in: context)
        XCTAssertEqual(Array(names.prefix(Catalog.wireDeckManufacturerSeed.count)), Catalog.wireDeckManufacturerSeed)
        XCTAssertEqual(names.last, "Custom Wire")
    }

    func testAddDeDupesCaseInsensitive() {
        let userId = UUID()
        _ = Catalog.names(kind: .uprightBeamManufacturer, userId: userId, in: context)
        XCTAssertEqual(Catalog.add(name: "  mecalux  ", kind: .uprightBeamManufacturer, userId: userId, in: context), .duplicate)
        XCTAssertEqual(Catalog.add(name: "   ", kind: .uprightBeamManufacturer, userId: userId, in: context), .blank)
        XCTAssertEqual(Catalog.add(name: " CustomCo ", kind: .uprightBeamManufacturer, userId: userId, in: context), .added("CustomCo"))
        let names = Catalog.names(kind: .uprightBeamManufacturer, userId: userId, in: context)
        XCTAssertEqual(names, Catalog.uprightBeamManufacturerSeed + ["CustomCo"])
        XCTAssertFalse(Catalog.names(kind: .anchorManufacturer, userId: userId, in: context).contains("CustomCo"))
    }

    func testAddedManufacturersStayAfterTheSeedInAlphabeticalOrder() {
        let userId = UUID()
        _ = Catalog.names(kind: .crossBarManufacturer, userId: userId, in: context)
        XCTAssertEqual(Catalog.add(name: "zeta", kind: .crossBarManufacturer, userId: userId, in: context), .added("zeta"))
        XCTAssertEqual(Catalog.add(name: "Alpha", kind: .crossBarManufacturer, userId: userId, in: context), .added("Alpha"))
        let names = Catalog.names(kind: .crossBarManufacturer, userId: userId, in: context)
        XCTAssertEqual(names, Catalog.crossBarManufacturerSeed + ["Alpha", "zeta"])
        XCTAssertFalse(Catalog.names(kind: .rowSpacerManufacturer, userId: userId, in: context).contains("Alpha"))
    }

    func testLegacyManufacturerRowsAreRemovedAndLaterAdditionsStay() {
        let userId = UUID()
        insertLegacy(name: "Interlake", kind: "manufacturer", userId: userId)
        insertLegacy(name: "CustomCo", kind: "manufacturer", userId: userId)
        insertLegacy(name: "Nashville Wire", kind: "wireDeckManufacturer", userId: userId)
        insertLegacy(name: "ITC", kind: "wireDeckManufacturer", userId: userId)

        let uprights = Catalog.names(kind: .uprightBeamManufacturer, userId: userId, in: context)
        XCTAssertEqual(uprights, Catalog.uprightBeamManufacturerSeed)
        XCTAssertFalse(uprights.contains("Interlake"))
        XCTAssertFalse(uprights.contains("CustomCo"))

        let wire = Catalog.names(kind: .wireDeckManufacturer, userId: userId, in: context)
        XCTAssertEqual(wire, Catalog.wireDeckManufacturerSeed)
        XCTAssertFalse(wire.contains("Nashville Wire"))
        XCTAssertFalse(wire.contains("ITC"))

        XCTAssertEqual(
            Catalog.add(name: "After Split", kind: .uprightBeamManufacturer, userId: userId, in: context),
            .added("After Split")
        )
        insertLegacy(name: "Hannibal", kind: "manufacturer", userId: userId)
        let again = Catalog.names(kind: .uprightBeamManufacturer, userId: userId, in: context)
        XCTAssertEqual(again, Catalog.uprightBeamManufacturerSeed + ["After Split"])
        XCTAssertFalse(again.contains("Hannibal"))

        let request = CatalogName.fetchRequest()
        request.predicate = NSPredicate(
            format: "userId == %@ AND (kind == %@ OR kind == %@)",
            userId as CVarArg,
            "manufacturer",
            "wireDeckManufacturer"
        )
        XCTAssertEqual(try context.count(for: request), 0)
    }

    func testRetiringManufacturerListsLeavesDeckTypes() {
        let userId = UUID()
        _ = Catalog.names(kind: .deckType, userId: userId, in: context)
        insertLegacy(name: "Interlake", kind: "manufacturer", userId: userId)
        let names = Catalog.names(kind: .deckType, userId: userId, in: context)
        XCTAssertTrue(names.contains("Welded Wire Decking"))
        XCTAssertFalse(names.contains("Interlake"))
        let request = CatalogName.fetchRequest()
        request.predicate = NSPredicate(format: "userId == %@ AND kind == %@", userId as CVarArg, "deckType")
        XCTAssertEqual(try context.count(for: request), Catalog.deckTypeSeed.count)
    }

    private func insertLegacy(name: String, kind: String, userId: UUID) {
        let row = CatalogName(context: context)
        row.id = UUID()
        row.kind = kind
        row.name = name
        row.userId = userId
    }
}
