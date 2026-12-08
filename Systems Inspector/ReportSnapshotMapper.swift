//
//  ReportSnapshotMapper.swift
//  Systems Inspector
//

import CoreData

enum ReportSnapshotMapper {
    static func snapshots(from inspections: [Inspection], includePhotos: Bool = true) -> [ReportInspectionSnapshot] {
        inspections.map { snapshot(from: $0, includePhotos: includePhotos) }
    }

    static func snapshot(from inspection: Inspection, includePhotos: Bool = true) -> ReportInspectionSnapshot {
        let customer: ReportCustomerSnapshot?
        if let record = inspection.customer {
            let postal = PostalAddress.lines(
                street: record.address,
                city: record.city,
                state: record.state,
                zip: record.zipCode
            )
            customer = ReportCustomerSnapshot(
                id: record.id?.uuidString ?? record.objectID.uriRepresentation().absoluteString,
                name: record.name ?? "",
                site: record.site,
                address: postal.oneLine,
                street: postal.street,
                cityLine: postal.cityLine
            )
        } else {
            customer = nil
        }
        let items = RecordedOrder.sorted((inspection.items?.allObjects as? [InspectionItem]) ?? []) {
            $0.sequenceNumber
        }.map { itemSnapshot(from: $0, includePhotos: includePhotos) }
        return ReportInspectionSnapshot(
            date: inspection.date,
            inspectorName: inspection.inspectorName,
            customer: customer,
            items: items
        )
    }

    private static func itemSnapshot(from item: InspectionItem, includePhotos: Bool) -> ReportItemSnapshot {
        ReportItemSnapshot(
            id: item.id ?? UUID(),
            sequenceNumber: item.sequenceNumber,
            location: item.location ?? "",
            bayNumber: item.bayNumber,
            importance: Importance(stored: item.importance),
            comments: item.comments,
            issues: item.recordedIssues(),
            photos: includePhotos ? item.photoBytes() : []
        )
    }
}
