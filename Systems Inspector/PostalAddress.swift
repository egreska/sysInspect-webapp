//
//  PostalAddress.swift
//  Systems Inspector
//

import Foundation

/// The street line and the city line from street, city, state, and zip.
enum PostalAddress {
    struct Lines: Equatable {
        var street: String?
        var cityLine: String?
        var oneLine: String?
    }

    static func lines(street: String?, city: String?, state: String?, zip: String?) -> Lines {
        let street = trimmed(street)
        let city = trimmed(city)
        let state = trimmed(state)
        let zip = trimmed(zip)
        var cityLine = [city, state].compactMap { $0 }.joined(separator: ", ")
        if let zip {
            cityLine = cityLine.isEmpty ? zip : "\(cityLine) \(zip)"
        }
        let cityText = cityLine.isEmpty ? nil : cityLine
        let parts = [street, cityText].compactMap { $0 }
        return Lines(
            street: street,
            cityLine: cityText,
            oneLine: parts.isEmpty ? nil : parts.joined(separator: ", ")
        )
    }

    private static func trimmed(_ value: String?) -> String? {
        let text = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.isEmpty ? nil : text
    }
}
