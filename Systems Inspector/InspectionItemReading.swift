//
//  InspectionItemReading.swift
//  Systems Inspector
//

import Foundation

/// How an InspectionItem's location, bay, and Issue labels read on the list, the detail, and a Report.
enum InspectionItemReading {
    struct Text: Equatable {
        var location: String
        var bay: String
        /// Nil when the bay is missing or blank, so a Report can omit an empty column.
        var recordedBay: String?
        var issueLines: [String]
        var issuesAreEmpty: Bool

        var issueText: String { issueLines.joined(separator: "\n") }
        var csvIssues: String { issueLines.joined(separator: "; ") }
    }

    static func read(location: String?, bay: String?, issueLabels: [String]) -> Text {
        let recordedBay = shown(bay)
        let lines = issueLabels.isEmpty ? ["No issues"] : issueLabels
        return Text(
            location: shown(location) ?? "N/A",
            bay: recordedBay ?? "N/A",
            recordedBay: recordedBay,
            issueLines: lines,
            issuesAreEmpty: issueLabels.isEmpty
        )
    }

    private static func shown(_ value: String?) -> String? {
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }
}
