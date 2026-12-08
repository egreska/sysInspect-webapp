//
//  DateWindow.swift
//  Systems Inspector
//

import Foundation

/// The date limit inside a Narrowing. Preset strings stay `7days`, `30days`, and `custom:yyyy-MM-dd:yyyy-MM-dd`.
enum DateWindow: Equatable {
    case last7Days
    case last30Days
    case custom(start: Date, end: Date)

    func sentence(calendar: Calendar = .current) -> String {
        switch self {
        case .last7Days:
            return "Last 7 days"
        case .last30Days:
            return "Last 30 days"
        case .custom(let start, let end):
            return "\(Self.dayString(start, calendar: calendar)) – \(Self.dayString(end, calendar: calendar))"
        }
    }

    func storedValue(calendar: Calendar = .current) -> String {
        switch self {
        case .last7Days:
            return "7days"
        case .last30Days:
            return "30days"
        case .custom(let start, let end):
            return "custom:\(Self.dayString(start, calendar: calendar)):\(Self.dayString(end, calendar: calendar))"
        }
    }

    /// A string that is not a Date window, including a bare ISO date, is not a limit.
    static func parse(_ value: String, calendar: Calendar = .current) -> DateWindow? {
        switch value {
        case "7days":
            return .last7Days
        case "30days":
            return .last30Days
        case let raw where raw.hasPrefix("custom:"):
            let parts = raw.split(separator: ":")
            guard parts.count == 3,
                  let start = day(String(parts[1]), calendar: calendar),
                  let end = day(String(parts[2]), calendar: calendar),
                  start <= end else { return nil }
            return .custom(start: start, end: end)
        default:
            return nil
        }
    }

    func contains(_ date: Date, now: Date, calendar: Calendar = .current) -> Bool {
        guard let span = span(now: now, calendar: calendar) else { return false }
        return span.contains(date)
    }

    func predicate(now: Date, calendar: Calendar = .current) -> NSPredicate? {
        span(now: now, calendar: calendar)?.predicate
    }

    private func span(now: Date, calendar: Calendar) -> Span? {
        switch self {
        case .last7Days:
            return Span.rolling(days: 7, now: now, calendar: calendar)
        case .last30Days:
            return Span.rolling(days: 30, now: now, calendar: calendar)
        case .custom(let start, let end):
            let startDay = calendar.startOfDay(for: start)
            let endDay = calendar.startOfDay(for: end)
            guard startDay <= endDay,
                  let endExclusive = calendar.date(byAdding: .day, value: 1, to: endDay) else { return nil }
            return .halfOpen(startDay, endExclusive)
        }
    }

    private static func day(_ text: String, calendar: Calendar) -> Date? {
        let formatter = formatter(calendar: calendar)
        return formatter.date(from: text)
    }

    private static func dayString(_ date: Date, calendar: Calendar) -> String {
        formatter(calendar: calendar).string(from: calendar.startOfDay(for: date))
    }

    private static func formatter(calendar: Calendar) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.isLenient = false
        return formatter
    }

    private enum Span {
        case closed(Date, Date)
        case halfOpen(Date, Date)

        static func rolling(days: Int, now: Date, calendar: Calendar) -> Span? {
            guard let start = calendar.date(byAdding: .day, value: -days, to: now) else { return nil }
            return .closed(start, now)
        }

        func contains(_ date: Date) -> Bool {
            switch self {
            case let .closed(start, end):
                return date >= start && date <= end
            case let .halfOpen(start, end):
                return date >= start && date < end
            }
        }

        var predicate: NSPredicate {
            switch self {
            case let .closed(start, end):
                return NSPredicate(format: "date >= %@ AND date <= %@", start as NSDate, end as NSDate)
            case let .halfOpen(start, end):
                return NSPredicate(format: "date >= %@ AND date < %@", start as NSDate, end as NSDate)
            }
        }
    }
}
