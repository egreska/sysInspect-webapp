# Strict concurrency starts on the leaf files

Complete checking is turned on per file. The first files are StoredPhoto, ImageCacheManager, SessionSecretStore, and PBKDF2 once PBKDF2 lives outside UserManager. The app target stays Swift 5. View controllers and Core Data, including UserManager, stay unchecked until a boundary exists. `@preconcurrency import` is only at that boundary. `@MainActor` is only for types that touch UIKit or the view context.

**Considered options:** Flip `SWIFT_STRICT_CONCURRENCY` to complete on the app target. Stay on Swift 5 for this work. Per-file checking, starting at those leaves (chosen).

**Consequences:** PBKDF2 cannot be checked inside `UserManager.swift`, because that file owns Session writes and managed objects. `UIImage` and `Data` must not cross an unchecked queue hop inside a checked file. `NSManagedObject` is not made `Sendable` here. Screens stay UIKit. This does not change the Claim, App Check, Crashlytics, or the Keychain class in ADR 0021.
