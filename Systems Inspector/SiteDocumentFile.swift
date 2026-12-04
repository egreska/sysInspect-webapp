//
//  SiteDocumentFile.swift
//  Systems Inspector
//

import Foundation

struct SiteDocumentFile: Equatable {
    var id: UUID?
    var filename: String
    var contentType: String
    var data: Data

    /// Reads a security-scoped file off the main thread. The caller keeps the scope until this returns.
    static func bytes(from url: URL) async -> Data? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: try? Data(contentsOf: url))
            }
        }
    }
}
