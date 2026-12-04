//
//  SiteDocumentFileTests.swift
//  Systems InspectorTests
//

import XCTest
@testable import Systems_Inspector

final class SiteDocumentFileTests: XCTestCase {
    func testBytesMatchTheFile() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).pdf")
        let payload = Data("site-doc".utf8)
        try payload.write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        let data = await SiteDocumentFile.bytes(from: url)
        XCTAssertEqual(data, payload)
    }
}
