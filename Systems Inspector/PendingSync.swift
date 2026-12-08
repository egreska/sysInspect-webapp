//
//  PendingSync.swift
//  Systems Inspector
//

import CoreData

/// A Customer recorded while Sync is paused, still only on this phone.
enum PendingSync {
    static func clearMarks(in context: NSManagedObjectContext) {
        let request = Customer.fetchRequest()
        request.predicate = NSPredicate(format: "pendingSync == YES")
        guard let customers = try? context.fetch(request), !customers.isEmpty else { return }
        customers.forEach { $0.pendingSync = false }
        guard context.hasChanges else { return }
        try? context.save()
    }
}
