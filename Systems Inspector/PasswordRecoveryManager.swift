//
//  PasswordRecoveryManager.swift
//  Systems Inspector
//
//  Manages password recovery through security questions
//  Created on 1/29/26.
//

import Foundation
import CoreData

/// Manages password recovery functionality
class PasswordRecoveryManager {
    static let shared = PasswordRecoveryManager()
    
    // MARK: - Security Questions
    static let availableQuestions = [
        "What was the name of your first pet?",
        "What city were you born in?",
        "What is your mother's maiden name?",
        "What was the name of your first school?",
        "What is your favorite book?",
        "What was your childhood nickname?",
        "In what city did you meet your spouse/significant other?",
        "What is the name of your favorite childhood friend?",
        "What street did you live on in third grade?",
        "What is the middle name of your oldest child?"
    ]
    
    private init() {}
    
    // MARK: - Security Question Management

    func recoveryState(for email: String) -> RecoveryState {
        recoveryState(for: email, in: loadedSharedContext())
    }

    func recoveryState(for email: String, in context: NSManagedObjectContext?) -> RecoveryState {
        guard let context else { return .unavailable }
        let normalized = email.lowercased()
        guard let user = fetchUser(email: normalized, in: context) else { return .unavailable }
        UserManager.shared.absorbSyncedSecrets(for: user, defaults: .standard, in: context)
        guard let userId = user.id,
              let secret = UserManager.shared.secrets.load(userId: userId) else {
            return .waiting
        }
        if !secret.hasSecurityAnswer {
            return secret.hasPassword ? .unavailable : .waiting
        }
        guard let question = secret.securityQuestion, !question.isEmpty else { return .unavailable }
        return .question(question)
    }

    func clearSecurityQuestion(for email: String) {
        clearSecurityQuestion(for: email, in: loadedSharedContext())
    }

    func clearSecurityQuestion(for email: String, in context: NSManagedObjectContext?) {
        let normalized = email.lowercased()
        if let context, let user = fetchUser(email: normalized, in: context) {
            UserManager.shared.absorbSyncedSecrets(for: user, defaults: .standard, in: context)
            if let userId = user.id, var secret = UserManager.shared.secrets.load(userId: userId) {
                secret.securityQuestion = nil
                secret.securityAnswerHash = nil
                secret.securityAnswerSalt = nil
                secret.securityAnswerIterations = nil
                _ = UserManager.shared.secrets.save(secret, userId: userId)
            }
            clearSyncedAnswer(on: user, in: context)
        }
        clearDefaults(for: normalized)
    }

    /// Copy a phone-only answer into the Keychain once. A secret that already has an answer keeps it.
    func adoptPhoneAnswers() {
        guard let context = loadedSharedContext() else { return }
        let request: NSFetchRequest<User> = User.fetchRequest()
        guard let users = try? context.fetch(request) else { return }
        for user in users {
            guard user.email != nil else { continue }
            adoptPhoneAnswer(for: user.email ?? "", in: context)
        }
    }

    func adoptPhoneAnswer(for email: String, in context: NSManagedObjectContext) {
        guard let user = fetchUser(email: email.lowercased(), in: context) else { return }
        UserManager.shared.absorbSyncedSecrets(for: user, defaults: .standard, in: context)
    }

    // MARK: - Helper Methods
    
    private func loadedSharedContext() -> NSManagedObjectContext? {
        guard CoreDataManager.shared.isStoreLoaded else { return nil }
        return CoreDataManager.shared.context
    }

    private func fetchUser(email: String, in context: NSManagedObjectContext) -> User? {
        let request: NSFetchRequest<User> = User.fetchRequest()
        request.predicate = NSPredicate(format: "email == %@", email)
        request.fetchLimit = 1
        return try? context.fetch(request).first
    }

    private func clearDefaults(for email: String) {
        UserDefaults.standard.removeObject(forKey: "securityQuestion_\(email)")
        UserDefaults.standard.removeObject(forKey: "securityAnswer_\(email)")
        UserDefaults.standard.removeObject(forKey: "securityAnswerSalt_\(email)")
    }

    private func clearSyncedAnswer(on user: User, in context: NSManagedObjectContext) {
        guard user.securityQuestion != nil || user.securityAnswerHash != nil || user.securityAnswerSalt != nil else {
            return
        }
        user.securityQuestion = nil
        user.securityAnswerHash = nil
        user.securityAnswerSalt = nil
        try? context.save()
    }

    private func normalizedAnswer(_ answer: String) -> String {
        SessionSecretRules.normalizedAnswer(answer)
    }

    /// A new Security Answer, counted after the same trim used when it is stored.
    /// An answer already saved is not checked again.
    func validateSecurityAnswer(_ answer: String) -> (isValid: Bool, message: String) {
        if normalizedAnswer(answer).count < 8 {
            return (false, "Security answer must be at least 8 characters long.")
        }
        return (true, "Security answer meets requirements.")
    }

    /// Validate password strength
    func validatePasswordStrength(_ password: String) -> (isValid: Bool, message: String) {
        if password.count < 8 {
            return (false, "Password must be at least 8 characters long.")
        }
        
        let hasUppercase = password.rangeOfCharacter(from: .uppercaseLetters) != nil
        let hasLowercase = password.rangeOfCharacter(from: .lowercaseLetters) != nil
        let hasNumber = password.rangeOfCharacter(from: .decimalDigits) != nil
        
        if !hasUppercase {
            return (false, "Password must contain at least one uppercase letter.")
        }
        
        if !hasLowercase {
            return (false, "Password must contain at least one lowercase letter.")
        }
        
        if !hasNumber {
            return (false, "Password must contain at least one number.")
        }
        
        return (true, "Password meets requirements.")
    }
}

enum RecoveryState: Equatable {
    case waiting
    case question(String)
    case unavailable
}
