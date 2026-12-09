//
//  LatestCall.swift
//  Systems Inspector
//

/// Answers whether a list call is still the latest. It does not fetch or replace rows.
final class LatestCall {
    private var generation = 0

    func begin() -> Int {
        generation += 1
        return generation
    }

    var token: Int { generation }

    func isCurrent(_ token: Int) -> Bool {
        token == generation
    }
}
