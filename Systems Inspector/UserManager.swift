//
//  UserManager.swift
//  Systems Inspector
//
//  Created by Eric Greska on 5/22/25.
//

import Foundation
import CoreData
import CryptoKit
import UIKit
import CommonCrypto

class UserManager {
    /// UserDefaults is thread-safe. This SDK does not mark the class Sendable.
    private struct SendableUserDefaults: @unchecked Sendable {
        let raw: UserDefaults
    }

    static let shared = UserManager()
    
    private let coreDataManager: CoreDataManager
    private var defaults: UserDefaults
    private(set) var secrets: SessionSecretStore = KeychainSessionSecretStore()

    private enum SessionKeys {
        static let sessionUserId = "currentUserID"
        static let lastUserId = "lastUserID"
        static let legacyEmail = "currentUserEmail"
        static let legacyLoggedIn = "isLoggedIn"
    }
    
    private init() {
        self.coreDataManager = CoreDataManager.shared
        self.defaults = .standard
        migrateLegacySessionKeysIfNeeded()
        sessionUserId = storedSessionUserId
    }

    private(set) var sessionUserId: UUID?

    var lastUserId: UUID? {
        storedUUID(for: SessionKeys.lastUserId)
    }

    func use(_ defaults: UserDefaults) {
        self.defaults = defaults
        migrateLegacySessionKeysIfNeeded()
        sessionUserId = storedSessionUserId
    }

    func use(secrets: SessionSecretStore) {
        self.secrets = secrets
    }
    
    // MARK: - User Creation
    func performUserCreationOffMain(
        email: String,
        password: String,
        securityQuestion: String,
        securityAnswer: String,
        in context: NSManagedObjectContext
    ) async -> Bool {
        let prelude = context.performAndWait {
            Self.creationPrelude(
                email: email,
                securityAnswer: securityAnswer,
                in: context
            )
        }
        guard case .ready(let answer) = prelude else { return false }
        async let passwordRecord = hashPasswordSecureOffMain(password)
        async let answerRecord = hashPasswordSecureOffMain(answer)
        guard let passwordRecord = await passwordRecord,
              let answerRecord = await answerRecord else {
            return false
        }
        let secrets = secrets
        let userId = context.performAndWait {
            Self.insertCreatedUser(
                email: email,
                securityQuestion: securityQuestion,
                password: passwordRecord,
                answer: answerRecord,
                secrets: secrets,
                in: context
            )
        }
        guard let userId else { return false }
        AnalyticsManager.shared.logAccountCreated()
        startSession(userId: userId)
        return true
    }

    private enum CreationPrelude {
        case refused
        case ready(answer: String)
    }

    private static func creationPrelude(
        email: String,
        securityAnswer: String,
        in context: NSManagedObjectContext
    ) -> CreationPrelude {
        if userExists(email: email, in: context) {
            #if DEBUG
            print("❌ Error creating user: User already exists with this email.")
            #endif
            return .refused
        }
        return .ready(answer: SessionSecretRules.normalizedAnswer(securityAnswer))
    }

    private static func insertCreatedUser(
        email: String,
        securityQuestion: String,
        password passwordRecord: (hash: String, salt: Data),
        answer answerRecord: (hash: String, salt: Data),
        secrets: SessionSecretStore,
        in context: NSManagedObjectContext
    ) -> UUID? {
        let user = User(context: context)
        let userId = UUID()
        user.id = userId
        user.userId = userId
        user.createdDate = Date()
        user.lastLoginDate = Date()
        user.isActive = true
        user.email = email.lowercased()

        var secret = SessionSecret()
        secret.passwordHash = passwordRecord.hash
        secret.passwordSalt = passwordRecord.salt
        secret.passwordIterations = SessionSecretRules.iterations
        secret.securityQuestion = securityQuestion
        secret.securityAnswerHash = answerRecord.hash
        secret.securityAnswerSalt = answerRecord.salt
        secret.securityAnswerIterations = SessionSecretRules.iterations
        guard secrets.save(secret, userId: userId) else {
            context.delete(user)
            return nil
        }

        do {
            try context.save()
            return userId
        } catch {
            secrets.delete(userId: userId)
            context.delete(user)
            #if DEBUG
            print("❌ Error creating user: \(error)")
            #endif
            return nil
        }
    }

    // MARK: - Password check
    // The Email lock and the notice live on SessionOpening. This only matches a secret.

    func checkPassword(
        _ password: String,
        forEmail email: String,
        in context: NSManagedObjectContext
    ) async -> PasswordCheck {
        let secrets = secrets
        let defaults = SendableUserDefaults(raw: defaults)
        let gate = context.performAndWait {
            Self.loginGate(email: email, secrets: secrets, defaults: defaults, in: context)
        }
        return await resolve(gate, password: password, in: context, loggingIn: true)
    }

    func checkSessionPassword(_ password: String, in context: NSManagedObjectContext) async -> PasswordCheck {
        let sessionUserId = sessionUserId
        let secrets = secrets
        let defaults = SendableUserDefaults(raw: defaults)
        let gate: LoginGate? = context.performAndWait {
            guard let id = sessionUserId,
                  let user = Self.fetchActiveUser(id: id, in: context),
                  let email = user.email else {
                return nil
            }
            return Self.loginGate(email: email, secrets: secrets, defaults: defaults, in: context)
        }
        guard let gate else { return .absent }
        return await resolve(gate, password: password, in: context, loggingIn: false)
    }

    func beginSession(userID: UUID, in context: NSManagedObjectContext, method: String) -> Bool {
        let saved = context.performAndWait { () -> Bool in
            guard let user = Self.fetchActiveUser(id: userID, in: context) else { return false }
            user.lastLoginDate = Date()
            do {
                try context.save()
                return true
            } catch {
                #if DEBUG
                print("❌ Error during authentication: \(error.localizedDescription)")
                #endif
                return false
            }
        }
        guard saved else { return false }
        startSession(userId: userID)
        AnalyticsManager.shared.logLogin(method: method, success: true)
        AnalyticsManager.shared.setUserID(userID.uuidString)
        return true
    }

    private func resolve(
        _ gate: LoginGate,
        password: String,
        in context: NSManagedObjectContext,
        loggingIn: Bool
    ) async -> PasswordCheck {
        switch gate {
        case .noUser:
            return .absent
        case .waiting:
            return .waiting
        case .ready(let userID, let hash, let salt, let iterations):
            let matches = await passwordIsValid(password, hash: hash, salt: salt, iterations: iterations)
            guard matches else {
                if loggingIn {
                    AnalyticsManager.shared.logLogin(method: "password", success: false)
                }
                return .mismatch
            }
            if iterations == nil {
                await upgradeLegacyPassword(password, userID: userID, in: context)
            }
            return .match(userID: userID)
        }
    }

    private enum LoginGate {
        case noUser
        case waiting
        case ready(userID: UUID, hash: String, salt: Data?, iterations: Int?)
    }

    private static func loginGate(
        email: String,
        secrets: SessionSecretStore,
        defaults: SendableUserDefaults,
        in context: NSManagedObjectContext
    ) -> LoginGate {
        let fetchRequest: NSFetchRequest<User> = User.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "email == %@ AND isActive == YES", email.lowercased())
        guard let user = try? context.fetch(fetchRequest).first else { return .noUser }
        absorbSyncedSecrets(for: user, secrets: secrets, defaults: defaults, in: context)
        guard let userId = user.id,
              let secret = secrets.load(userId: userId),
              secret.hasPassword,
              let hash = secret.passwordHash else {
            return .waiting
        }
        return .ready(userID: userId, hash: hash, salt: secret.passwordSalt, iterations: secret.passwordIterations)
    }

    private func passwordIsValid(
        _ password: String,
        hash: String,
        salt: Data?,
        iterations: Int?
    ) async -> Bool {
        if let salt, let iterations {
            return await verifyPasswordSecureOffMain(password, hash: hash, salt: salt, iterations: iterations)
        }
        return hashesMatch(hash, hashPasswordLegacy(password))
    }

    private func upgradeLegacyPassword(
        _ password: String,
        userID: UUID,
        in context: NSManagedObjectContext
    ) async {
        guard let record = await hashPasswordSecureOffMain(password) else { return }
        let secrets = secrets
        context.performAndWait {
            let existing = secrets.load(userId: userID) ?? SessionSecret()
            _ = Self.storeDerivedPassword(record, userId: userID, preserving: existing, secrets: secrets)
        }
    }
    
    // MARK: - User Queries
    func userExists(email: String) -> Bool {
        guard coreDataManager.isStoreLoaded else {
            #if DEBUG
            print("CoreDataManager: Cannot check user existence - stores not loaded yet (UserManager.userExists)")
            #endif
            return false
        }
        return Self.userExists(email: email, in: CoreDataManager.shared.context)
    }

    static func userExists(email: String, in context: NSManagedObjectContext) -> Bool {
        let fetchRequest: NSFetchRequest<User> = User.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "email == %@", email.lowercased())
        do {
            let count = try context.count(for: fetchRequest)
            return count > 0
        } catch {
            #if DEBUG
            print("Error checking if user exists: \(error.localizedDescription)")
            #endif
            return false
        }
    }
    
    func getCurrentUser() -> User? {
        guard coreDataManager.isStoreLoaded else {
            #if DEBUG
            print("CoreDataManager: Cannot get current user - stores not loaded yet (UserManager.getCurrentUser)")
            #endif
            return nil
        }
        guard let id = sessionUserId ?? storedSessionUserId else {
            return nil
        }
        return Self.fetchActiveUser(id: id, in: CoreDataManager.shared.context)
    }
    
    // MARK: - Session Management
    func startSession(userId: UUID) {
        sessionUserId = userId
        defaults.set(userId.uuidString, forKey: SessionKeys.sessionUserId)
        defaults.set(userId.uuidString, forKey: SessionKeys.lastUserId)
    }

    func clearSession() {
        sessionUserId = nil
        defaults.removeObject(forKey: SessionKeys.sessionUserId)
    }

    func wipeSession() {
        clearSession()
        defaults.removeObject(forKey: SessionKeys.lastUserId)
    }

    func isUserLoggedIn() -> Bool {
        migrateLegacySessionKeysIfNeeded()
        guard let id = storedSessionUserId else {
            sessionUserId = nil
            return false
        }
        sessionUserId = id
        return true
    }
    
    func logoutUser() async {
        AnalyticsManager.shared.logLogout()
        if let userId = sessionUserId {
            CustomerSearchIndex.removeSession(userId: userId)
        }
        clearSession()
        #if DEBUG
        print("User logged out successfully")
        #endif
    }

    private var storedSessionUserId: UUID? {
        storedUUID(for: SessionKeys.sessionUserId)
    }

    private func storedUUID(for key: String) -> UUID? {
        guard let raw = defaults.string(forKey: key) else { return nil }
        return UUID(uuidString: raw)
    }

    private func migrateLegacySessionKeysIfNeeded() {
        if defaults.string(forKey: SessionKeys.lastUserId) == nil,
           let session = defaults.string(forKey: SessionKeys.sessionUserId) {
            defaults.set(session, forKey: SessionKeys.lastUserId)
        }
        defaults.removeObject(forKey: SessionKeys.legacyLoggedIn)
        defaults.removeObject(forKey: SessionKeys.legacyEmail)
    }

    private static func fetchActiveUser(id: UUID, in context: NSManagedObjectContext) -> User? {
        let fetchRequest: NSFetchRequest<User> = User.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "id == %@ AND isActive == YES", id as CVarArg)
        fetchRequest.fetchLimit = 1
        return try? context.fetch(fetchRequest).first
    }

    func absorbSyncedSecrets(for user: User, defaults: UserDefaults, in context: NSManagedObjectContext) {
        Self.absorbSyncedSecrets(for: user, secrets: secrets, defaults: SendableUserDefaults(raw: defaults), in: context)
    }

    private static func absorbSyncedSecrets(
        for user: User,
        secrets: SessionSecretStore,
        defaults: SendableUserDefaults,
        in context: NSManagedObjectContext
    ) {
        guard let userId = user.id else { return }
        var secret = secrets.load(userId: userId) ?? SessionSecret()
        var dirty = false
        if secret.passwordHash == nil, let hash = user.passwordHash {
            secret.passwordHash = hash
            secret.passwordSalt = user.passwordSalt
            secret.passwordIterations = user.passwordSalt == nil ? nil : SessionSecretRules.iterations
            dirty = true
        }
        if !secret.hasSecurityAnswer {
            if let hash = user.securityAnswerHash {
                secret.securityQuestion = user.securityQuestion
                secret.securityAnswerHash = hash
                secret.securityAnswerSalt = user.securityAnswerSalt
                secret.securityAnswerIterations = user.securityAnswerSalt == nil ? nil : SessionSecretRules.iterations
                dirty = true
            } else if let email = user.email?.lowercased(),
                      let hash = defaults.raw.string(forKey: "securityAnswer_\(email)") {
                secret.securityQuestion = defaults.raw.string(forKey: "securityQuestion_\(email)")
                secret.securityAnswerHash = hash
                secret.securityAnswerSalt = defaults.raw.data(forKey: "securityAnswerSalt_\(email)")
                secret.securityAnswerIterations = secret.securityAnswerSalt == nil ? nil : SessionSecretRules.iterations
                dirty = true
            }
        }
        if dirty, !secrets.save(secret, userId: userId) {
            return
        }
        let hadColumns = user.passwordHash != nil
            || user.passwordSalt != nil
            || user.securityQuestion != nil
            || user.securityAnswerHash != nil
            || user.securityAnswerSalt != nil
        if hadColumns {
            user.passwordHash = nil
            user.passwordSalt = nil
            user.securityQuestion = nil
            user.securityAnswerHash = nil
            user.securityAnswerSalt = nil
            try? context.save()
        }
        if let email = user.email?.lowercased() {
            defaults.raw.removeObject(forKey: "securityQuestion_\(email)")
            defaults.raw.removeObject(forKey: "securityAnswer_\(email)")
            defaults.raw.removeObject(forKey: "securityAnswerSalt_\(email)")
        }
    }
    
    // MARK: - Password Helpers

    private func hashPasswordLegacy(_ password: String) -> String {
        let hashed = SHA256.hash(data: Data(password.utf8))
        return hashed.compactMap { String(format: "%02x", $0) }.joined()
    }

    private func generateSalt() -> Data? {
        var bytes = [UInt8](repeating: 0, count: 32)
        guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess else {
            return nil
        }
        return Data(bytes)
    }

    private func hashPasswordSecureOffMain(_ password: String, salt: Data? = nil) async -> (hash: String, salt: Data)? {
        guard let saltData = salt ?? generateSalt() else { return nil }
        guard let derivedKey = await PBKDF2.deriveKeyOffMain(
            password: Data(password.utf8),
            salt: saltData,
            iterations: SessionSecretRules.iterations,
            keyLength: 32
        ) else {
            return nil
        }
        return (derivedKey.base64EncodedString(), saltData)
    }

    private func verifyPasswordSecureOffMain(
        _ password: String,
        hash: String,
        salt: Data,
        iterations: Int = SessionSecretRules.iterations
    ) async -> Bool {
        guard let derivedKey = await PBKDF2.deriveKeyOffMain(
            password: Data(password.utf8),
            salt: salt,
            iterations: iterations,
            keyLength: 32
        ) else {
            return false
        }
        return hashesMatch(derivedKey.base64EncodedString(), hash)
    }
    
    private static func storeDerivedPassword(
        _ record: (hash: String, salt: Data),
        userId: UUID,
        preserving secret: SessionSecret,
        secrets: SessionSecretStore
    ) -> Bool {
        var updated = secret
        updated.passwordHash = record.hash
        updated.passwordSalt = record.salt
        updated.passwordIterations = SessionSecretRules.iterations
        return secrets.save(updated, userId: userId)
    }

    private func hashesMatch(_ lhs: String, _ rhs: String) -> Bool {
        let left = Array(lhs.utf8)
        let right = Array(rhs.utf8)
        guard left.count == right.count else { return false }
        var difference: UInt8 = 0
        for index in left.indices {
            difference |= left[index] ^ right[index]
        }
        return difference == 0
    }
    
    func resetPasswordOffMain(
        email: String,
        newPassword: String,
        securityAnswer: String,
        in context: NSManagedObjectContext?
    ) async -> PasswordResetOutcome {
        guard let context else {
            AnalyticsManager.shared.logPasswordReset(method: "security_question", success: false)
            return .unknownEmail
        }
        let secrets = secrets
        let defaults = SendableUserDefaults(raw: defaults)
        let loaded: (userID: UUID, secret: SessionSecret)? = context.performAndWait {
            let request: NSFetchRequest<User> = User.fetchRequest()
            request.predicate = NSPredicate(format: "email == %@", email.lowercased())
            request.fetchLimit = 1
            guard let user = try? context.fetch(request).first, let userId = user.id else { return nil }
            Self.absorbSyncedSecrets(for: user, secrets: secrets, defaults: defaults, in: context)
            guard let secret = secrets.load(userId: userId) else { return nil }
            return (userId, secret)
        }
        guard let loaded else {
            AnalyticsManager.shared.logPasswordReset(method: "security_question", success: false)
            return .unknownEmail
        }
        guard loaded.secret.securityAnswerHash != nil else {
            AnalyticsManager.shared.logPasswordReset(method: "security_question", success: false)
            return .answerRefused
        }
        guard await securityAnswerMatches(securityAnswer, secret: loaded.secret) else {
            AnalyticsManager.shared.logPasswordReset(method: "security_question", success: false)
            return .answerRefused
        }
        if loaded.secret.securityAnswerIterations == nil {
            await upgradeLegacySecurityAnswer(securityAnswer, userID: loaded.userID, secret: loaded.secret, in: context)
        }
        guard await replacePasswordOffMain(email: email, newPassword: newPassword, in: context) else {
            return .writeFailed
        }
        AnalyticsManager.shared.logPasswordReset(method: "security_question", success: true)
        return .replaced
    }

    private func securityAnswerMatches(_ answer: String, secret: SessionSecret) async -> Bool {
        guard let storedHash = secret.securityAnswerHash else { return false }
        let candidate = SessionSecretRules.normalizedAnswer(answer)
        if let salt = secret.securityAnswerSalt, let iterations = secret.securityAnswerIterations {
            return await verifyPasswordSecureOffMain(
                candidate,
                hash: storedHash,
                salt: salt,
                iterations: iterations
            )
        }
        let data = Data(candidate.utf8)
        let legacy = SHA256.hash(data: data).compactMap { String(format: "%02x", $0) }.joined()
        return hashesMatch(legacy, storedHash)
    }

    private func upgradeLegacySecurityAnswer(
        _ answer: String,
        userID: UUID,
        secret: SessionSecret,
        in context: NSManagedObjectContext
    ) async {
        let candidate = SessionSecretRules.normalizedAnswer(answer)
        guard let record = await hashPasswordSecureOffMain(candidate) else { return }
        let secrets = secrets
        context.performAndWait {
            var upgraded = secrets.load(userId: userID) ?? secret
            upgraded.securityAnswerHash = record.hash
            upgraded.securityAnswerSalt = record.salt
            upgraded.securityAnswerIterations = SessionSecretRules.iterations
            _ = secrets.save(upgraded, userId: userID)
        }
    }

    func replacePasswordOffMain(
        email: String,
        newPassword: String,
        in context: NSManagedObjectContext
    ) async -> Bool {
        guard let record = await hashPasswordSecureOffMain(newPassword) else { return false }
        let secrets = secrets
        return context.performAndWait {
            let fetchRequest: NSFetchRequest<User> = User.fetchRequest()
            fetchRequest.predicate = NSPredicate(format: "email == %@ AND isActive == YES", email.lowercased())
            do {
                guard let user = try context.fetch(fetchRequest).first else {
                    #if DEBUG
                    print("❌ User not found: \(email)")
                    #endif
                    return false
                }
                guard Self.writeDerivedPassword(record, to: user, secrets: secrets) else { return false }
                try context.save()
                return true
            } catch {
                #if DEBUG
                print("❌ Error replacing password: \(error.localizedDescription)")
                #endif
                return false
            }
        }
    }

    private static func writeDerivedPassword(
        _ record: (hash: String, salt: Data),
        to user: User,
        secrets: SessionSecretStore
    ) -> Bool {
        guard let userId = user.id else { return false }
        let existing = secrets.load(userId: userId) ?? SessionSecret()
        guard storeDerivedPassword(record, userId: userId, preserving: existing, secrets: secrets) else { return false }
        user.passwordHash = nil
        user.passwordSalt = nil
        return true
    }
}

enum PasswordResetOutcome: Equatable {
    case answerRefused
    case unknownEmail
    case replaced
    case writeFailed
}

enum PasswordCheck: Equatable {
    case match(userID: UUID)
    case waiting
    case absent
    case mismatch
}

// MARK: - PBKDF2 Key Derivation

/// PBKDF2 Key Derivation for secure password hashing
struct PBKDF2 {
    enum Error: Swift.Error {
        case invalidInput
        case derivationFailed
    }
    
    /// Derive a key using PBKDF2-HMAC-SHA256
    static func deriveKey(
        password: Data,
        salt: Data,
        iterations: Int,
        keyLength: Int
    ) throws -> Data {
        var derivedKeyData = Data(count: keyLength)
        
        let derivationStatus = derivedKeyData.withUnsafeMutableBytes { derivedKeyBytes in
            salt.withUnsafeBytes { saltBytes in
                password.withUnsafeBytes { passwordBytes in
                    CCKeyDerivationPBKDF(
                        CCPBKDFAlgorithm(kCCPBKDF2),
                        passwordBytes.baseAddress?.assumingMemoryBound(to: Int8.self),
                        password.count,
                        saltBytes.baseAddress?.assumingMemoryBound(to: UInt8.self),
                        salt.count,
                        CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                        UInt32(iterations),
                        derivedKeyBytes.baseAddress?.assumingMemoryBound(to: UInt8.self),
                        keyLength
                    )
                }
            }
        }
        
        guard derivationStatus == kCCSuccess else {
            throw Error.derivationFailed
        }
        
        return derivedKeyData
    }

    static func deriveKeyOffMain(
        password: Data,
        salt: Data,
        iterations: Int,
        keyLength: Int
    ) async -> Data? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: try? deriveKey(
                    password: password,
                    salt: salt,
                    iterations: iterations,
                    keyLength: keyLength
                ))
            }
        }
    }
}
