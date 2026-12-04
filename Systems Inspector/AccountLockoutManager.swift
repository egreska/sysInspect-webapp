//
//  AccountLockoutManager.swift
//  Systems Inspector
//
//  Email lock count for this phone. Session opening is the only caller.
//

import CryptoKit
import Foundation

/// This phone's Email lock count. Session opening applies the rules.
class AccountLockoutManager {
    static let shared = AccountLockoutManager()

    private let maxAttempts = 5
    private let lockoutDuration: TimeInterval = 15 * 60
    private let attemptResetTime: TimeInterval = 30 * 60
    private let defaults: UserDefaults
    private let now: () -> Date

    private enum Keys {
        static func failedAttempts(for email: String) -> String {
            "failedAttempts_\(digest(for: email))"
        }

        static func lockoutTime(for email: String) -> String {
            "lockoutTime_\(digest(for: email))"
        }

        static func lastAttemptTime(for email: String) -> String {
            "lastAttemptTime_\(digest(for: email))"
        }

        static func legacyFailedAttempts(for email: String) -> String {
            "failedAttempts_\(email.lowercased())"
        }

        static func legacyLockoutTime(for email: String) -> String {
            "lockoutTime_\(email.lowercased())"
        }

        static func legacyLastAttemptTime(for email: String) -> String {
            "lastAttemptTime_\(email.lowercased())"
        }

        private static func digest(for email: String) -> String {
            let hash = SHA256.hash(data: Data(email.lowercased().utf8))
            return hash.map { String(format: "%02x", $0) }.joined()
        }
    }

    init(defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init) {
        self.defaults = defaults
        self.now = now
    }

    func isAccountLocked(email: String) -> Bool {
        adoptLegacyKeys(for: email)
        let lockoutTimeKey = Keys.lockoutTime(for: email)
        guard let lockoutTime = defaults.object(forKey: lockoutTimeKey) as? Date else {
            return false
        }

        let timeSinceLockout = now().timeIntervalSince(lockoutTime)
        if timeSinceLockout >= lockoutDuration {
            clearLockout(for: email)
            return false
        }
        return true
    }

    func getRemainingLockoutTime(email: String) -> TimeInterval {
        adoptLegacyKeys(for: email)
        let lockoutTimeKey = Keys.lockoutTime(for: email)
        guard let lockoutTime = defaults.object(forKey: lockoutTimeKey) as? Date else {
            return 0
        }
        return max(0, lockoutDuration - now().timeIntervalSince(lockoutTime))
    }

    func recordFailedAttempt(email: String) {
        adoptLegacyKeys(for: email)
        let failedAttemptsKey = Keys.failedAttempts(for: email)
        let lastAttemptTimeKey = Keys.lastAttemptTime(for: email)
        let lockoutTimeKey = Keys.lockoutTime(for: email)
        let moment = now()

        if let lastAttemptTime = defaults.object(forKey: lastAttemptTimeKey) as? Date,
           moment.timeIntervalSince(lastAttemptTime) >= attemptResetTime {
            defaults.set(1, forKey: failedAttemptsKey)
            defaults.set(moment, forKey: lastAttemptTimeKey)
            #if DEBUG
            print("🔒 Account lockout: Reset failed attempts counter for \(email) (time elapsed)")
            #endif
            return
        }

        let newAttempts = defaults.integer(forKey: failedAttemptsKey) + 1
        defaults.set(newAttempts, forKey: failedAttemptsKey)
        defaults.set(moment, forKey: lastAttemptTimeKey)

        #if DEBUG
        print("🔒 Account lockout: Failed attempt \(newAttempts)/\(maxAttempts) for \(email)")
        #endif

        if newAttempts >= maxAttempts {
            defaults.set(moment, forKey: lockoutTimeKey)
            #if DEBUG
            print("⛔ Account locked for \(email) - too many failed attempts")
            #endif
            AnalyticsManager.shared.logAccountLocked(attempts: newAttempts)
        }
    }

    /// Clears the count only while this email is not locked.
    func clearCountIfUnlocked(email: String) {
        adoptLegacyKeys(for: email)
        guard !isAccountLocked(email: email) else { return }
        clearLockout(for: email)
        #if DEBUG
        print("✅ Account lockout: Cleared lockout data for \(email)")
        #endif
    }

    func getRemainingAttempts(email: String) -> Int {
        adoptLegacyKeys(for: email)
        return max(0, maxAttempts - defaults.integer(forKey: Keys.failedAttempts(for: email)))
    }

    func formatRemainingTime(_ seconds: TimeInterval) -> String {
        let minutes = Int(seconds) / 60
        let remainingSeconds = Int(seconds) % 60
        if minutes > 0 {
            return "\(minutes) minute\(minutes == 1 ? "" : "s"), \(remainingSeconds) second\(remainingSeconds == 1 ? "" : "s")"
        }
        return "\(remainingSeconds) second\(remainingSeconds == 1 ? "" : "s")"
    }

    private func adoptLegacyKeys(for email: String) {
        moveLegacy(Keys.legacyFailedAttempts(for: email), to: Keys.failedAttempts(for: email))
        moveLegacy(Keys.legacyLockoutTime(for: email), to: Keys.lockoutTime(for: email))
        moveLegacy(Keys.legacyLastAttemptTime(for: email), to: Keys.lastAttemptTime(for: email))
    }

    private func moveLegacy(_ legacy: String, to key: String) {
        guard defaults.object(forKey: legacy) != nil else { return }
        if defaults.object(forKey: key) == nil {
            defaults.set(defaults.object(forKey: legacy), forKey: key)
        }
        defaults.removeObject(forKey: legacy)
    }

    private func clearLockout(for email: String) {
        defaults.removeObject(forKey: Keys.failedAttempts(for: email))
        defaults.removeObject(forKey: Keys.lockoutTime(for: email))
        defaults.removeObject(forKey: Keys.lastAttemptTime(for: email))
    }
}
