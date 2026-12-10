//
//  Catalog.swift
//  Systems Inspector
//

import CoreData
import Foundation

enum CatalogKind: String {
    case deckType
    case uprightBeamManufacturer
    /// Distinct from the pre-split wire-deck kind (`wireDeckManufacturer`) so retiring that kind leaves later additions in place.
    case wireDeckManufacturer = "wireDeckManufacturers"
    case crossBarManufacturer
    case anchorManufacturer
    case rowSpacerManufacturer
}

enum CatalogAddResult: Equatable {
    case added(String)
    case duplicate
    case blank
}

enum Catalog {
    static let uprightBeamManufacturerSeed: [String] = [
        "Mecalux",
        "Steel King Industries",
        "Ridg-U-Rak",
        "Frazier Industrial Company",
        "UNARCO Material Handling",
        "Husky Rack & Wire",
        "Speedrack Products Group",
        "Penco Products",
        "Republic Storage Products"
    ]
    static let deckTypeSeed: [String] = [
        "Upturned WF",
        "Inside WF",
        "Flat Flush",
        "Inverted Flare",
        "Inverted U-Channel",
        "Standard U-Channel",
        "Flared Channel",
        "Welded Wire Decking"
    ]
    static let wireDeckManufacturerSeed: [String] = [
        "Nashville Wire Products",
        "J&L Wire Products",
        "Nelson Wire",
        "H & J Products",
        "Worldwide Material Handling",
        "Husky Rack & Wire (Wireway Husky)"
    ]
    static let crossBarManufacturerSeed: [String] = [
        "Unirak",
        "Worldwide Material Handling",
        "Interlake Mecalux",
        "Steel King Industries",
        "Ridg-U-Rak",
        "Husky Rack & Wire",
        "Frazier Industrial Company",
        "UNARCO Material Handling"
    ]
    static let anchorManufacturerSeed: [String] = [
        "Hilti",
        "DeWalt / Powers Fasteners",
        "Red Head (ITW Polymers & Fluids)",
        "Wej-It Fastening Systems"
    ]
    static let rowSpacerManufacturerSeed: [String] = [
        "Unirak",
        "Interlake Mecalux",
        "Ridg-U-Rak",
        "Steel King Industries",
        "Husky Rack & Wire",
        "UNARCO Material Handling",
        "Frazier Industrial Company",
        "Worldwide Material Handling",
        "Speedrack Products Group"
    ]
    private static let retiredDeckTypeSeed: [String] = ["wire", "particle", "bar grate", "other"]
    private static let legacyManufacturerKinds = ["manufacturer", "wireDeckManufacturer"]

    static func names(kind: CatalogKind, userId: UUID, in context: NSManagedObjectContext) -> [String] {
        retireLegacyManufacturerLists(userId: userId, in: context)
        switch kind {
        case .deckType:
            ensureDeckTypes(userId: userId, in: context)
        case .uprightBeamManufacturer, .wireDeckManufacturer, .crossBarManufacturer, .anchorManufacturer, .rowSpacerManufacturer:
            ensureSeeded(kind: kind, seed: seed(for: kind), userId: userId, in: context)
        }
        let fetched = fetch(kind: kind, userId: userId, in: context).compactMap(\.name)
        switch kind {
        case .deckType:
            return fetched.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        case .uprightBeamManufacturer, .wireDeckManufacturer, .crossBarManufacturer, .anchorManufacturer, .rowSpacerManufacturer:
            return ordered(fetched, seed: seed(for: kind))
        }
    }

    static func add(
        name: String,
        kind: CatalogKind,
        userId: UUID,
        in context: NSManagedObjectContext
    ) -> CatalogAddResult {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .blank }
        let existing = fetch(kind: kind, userId: userId, in: context)
        if existing.contains(where: { ($0.name ?? "").caseInsensitiveCompare(trimmed) == .orderedSame }) {
            return .duplicate
        }
        insert(name: trimmed, kind: kind, userId: userId, in: context)
        return .added(trimmed)
    }

    private static func seed(for kind: CatalogKind) -> [String] {
        switch kind {
        case .deckType:
            return deckTypeSeed
        case .uprightBeamManufacturer:
            return uprightBeamManufacturerSeed
        case .wireDeckManufacturer:
            return wireDeckManufacturerSeed
        case .crossBarManufacturer:
            return crossBarManufacturerSeed
        case .anchorManufacturer:
            return anchorManufacturerSeed
        case .rowSpacerManufacturer:
            return rowSpacerManufacturerSeed
        }
    }

    private static func retireLegacyManufacturerLists(userId: UUID, in context: NSManagedObjectContext) {
        let request = CatalogName.fetchRequest()
        request.predicate = NSPredicate(
            format: "userId == %@ AND kind IN %@",
            userId as CVarArg,
            legacyManufacturerKinds
        )
        for row in (try? context.fetch(request)) ?? [] {
            context.delete(row)
        }
        context.processPendingChanges()
    }

    private static func ensureDeckTypes(userId: UUID, in context: NSManagedObjectContext) {
        let retired = Set(retiredDeckTypeSeed.map { $0.lowercased() })
        for row in fetch(kind: .deckType, userId: userId, in: context) {
            if retired.contains((row.name ?? "").lowercased()) {
                context.delete(row)
            }
        }
        context.processPendingChanges()
        ensureSeeded(kind: .deckType, seed: deckTypeSeed, userId: userId, in: context)
    }

    private static func ensureSeeded(
        kind: CatalogKind,
        seed: [String],
        userId: UUID,
        in context: NSManagedObjectContext
    ) {
        let remaining = fetch(kind: kind, userId: userId, in: context)
        let have = Set(remaining.compactMap(\.name).map { $0.lowercased() })
        for name in seed where !have.contains(name.lowercased()) {
            insert(name: name, kind: kind, userId: userId, in: context)
        }
    }

    private static func ordered(_ names: [String], seed: [String]) -> [String] {
        let byLower = Dictionary(names.map { ($0.lowercased(), $0) }, uniquingKeysWith: { first, _ in first })
        var used = Set<String>()
        var result: [String] = []
        for seedName in seed {
            let key = seedName.lowercased()
            if let actual = byLower[key] {
                result.append(actual)
                used.insert(key)
            }
        }
        let extras = names
            .filter { !used.contains($0.lowercased()) }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        return result + extras
    }

    private static func fetch(
        kind: CatalogKind,
        userId: UUID,
        in context: NSManagedObjectContext
    ) -> [CatalogName] {
        let request = CatalogName.fetchRequest()
        request.predicate = NSPredicate(format: "userId == %@ AND kind == %@", userId as CVarArg, kind.rawValue)
        return (try? context.fetch(request)) ?? []
    }

    private static func insert(
        name: String,
        kind: CatalogKind,
        userId: UUID,
        in context: NSManagedObjectContext
    ) {
        let row = CatalogName(context: context)
        row.id = UUID()
        row.kind = kind.rawValue
        row.name = name
        row.userId = userId
    }
}
