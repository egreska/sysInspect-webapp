//
//  SceneDelegate.swift
//  Systems Inspector
//
//  Created by Eric Greska on 5/22/25.
//
import CoreData
import CoreSpotlight
import UIKit

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?
    private var storeLoadObserver: NSObjectProtocol?
    private var deleteExportObserver: NSObjectProtocol?
    
    /// When a customer deep link is received before login, store the customer ID and resolve after login.
    private var pendingDeepLinkCustomerId: String?
    
    /// Consumes and returns the pending customer deep link ID, if any. Call after login when main tab bar is shown.
    func consumePendingDeepLinkCustomerId() -> String? {
        let id = pendingDeepLinkCustomerId
        pendingDeepLinkCustomerId = nil
        return id
    }

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = (scene as? UIWindowScene) else {
            #if DEBUG
            print("SceneDelegate: ERROR - Could not cast scene to UIWindowScene")
            #endif
            return
        }
        
        #if DEBUG
        print("SceneDelegate: Creating window with windowScene")
        #endif
        
        // Create the window programmatically
        window = UIWindow(windowScene: windowScene)
        
        #if DEBUG
        print("SceneDelegate: Window created: \(String(describing: window))")
        #endif
        
        let splash = SplashViewController()
        splash.onComplete = { [weak self] in
            guard let self = self, let window = self.window else { return }
            if accessCodeGateBypassed() {
                self.showSessionRoot(in: window)
            } else {
                Task { await AccessCodeCoordinator.shared.showInitial(in: window) }
            }
        }
        window?.rootViewController = splash
        #if DEBUG
        print("SceneDelegate: Set root view controller to SplashViewController (0.3s brand moment)")
        #endif
        
        window?.makeKeyAndVisible()
        removeSceneObservers()
        storeLoadObserver = NotificationCenter.default.addObserver(
            forName: .coreDataStoreDidLoad,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let window = self?.window else { return }
            Task { await AccessCodeCoordinator.shared.recheck(in: window) }
        }
        deleteExportObserver = NotificationCenter.default.addObserver(
            forName: .deleteAccountExportAccepted,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let window = self?.window else { return }
            Task { await AccessCodeCoordinator.shared.recheck(in: window) }
        }
        #if DEBUG
        print("SceneDelegate: Made window key and visible")
        print("SceneDelegate: Final window state - isHidden: \(window?.isHidden ?? true), isKeyWindow: \(window?.isKeyWindow ?? false)")
        #endif
        
        // Handle any URLs that were passed to the app on launch
        if let urlContext = connectionOptions.urlContexts.first {
            handleIncomingURL(urlContext.url)
        }
        for activity in connectionOptions.userActivities {
            handleSearchActivity(activity)
        }
    }

    func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
        handleSearchActivity(userActivity)
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        removeSceneObservers()
    }

    private func removeSceneObservers() {
        if let storeLoadObserver {
            NotificationCenter.default.removeObserver(storeLoadObserver)
            self.storeLoadObserver = nil
        }
        if let deleteExportObserver {
            NotificationCenter.default.removeObserver(deleteExportObserver)
            self.deleteExportObserver = nil
        }
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        CustomerSearchIndex.refreshFromStore()
        guard let window else { return }
        Task { await AccessCodeCoordinator.shared.recheck(in: window) }
    }

    private func showSessionRoot(in window: UIWindow) {
        let root: UIViewController
        if SessionOpening.live.sessionAlreadyOpen() {
            root = MainTabBarController()
        } else {
            root = UINavigationController(rootViewController: AccessCodeCoordinator.shared.makeBypassLoginViewController())
        }
        UIView.transition(with: window, duration: 0.25, options: .transitionCrossDissolve) {
            window.rootViewController = root
        }
    }

    func sceneWillResignActive(_ scene: UIScene) {
        // Called when the scene will move from an active state to an inactive state.
        // This may occur due to temporary interruptions (ex. an incoming phone call).
        
        // Save any unsaved data when the app is about to resign active
        CoreDataManager.shared.saveContext()
    }

    func sceneWillEnterForeground(_ scene: UIScene) {
        // Called as the scene transitions from the background to the foreground.
        // Use this method to undo the changes made on entering the background.
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        // Called as the scene transitions from the foreground to the background.
        // Use this method to save data, release shared resources, and store enough scene-specific state information
        // to restore the scene back to its current state.
        
        // Save the context when entering background
        CoreDataManager.shared.saveContext()
    }
    
    // MARK: - URL Handling
    
    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        guard let url = URLContexts.first?.url else { return }
        handleIncomingURL(url)
    }
    
    private func handleIncomingURL(_ url: URL) {
        // Handle deep links or file opens
        
        // Example of handling a custom URL scheme (systemsinspector://customer/123)
        if url.scheme == "systemsinspector" {
            if url.host == "customer" {
                let customerId = url.lastPathComponent
                openCustomerDetails(with: customerId)
            }
        }
        
        // Example of handling a file open (e.g., a backup file)
        if url.pathExtension == "sibackup" {
            showRestoreDataPrompt(for: url)
        }
    }
    
    private func handleSearchActivity(_ activity: NSUserActivity) {
        guard activity.activityType == CSSearchableItemActionType,
              let identifier = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String,
              let customerId = CustomerSearchIndex.customerId(from: identifier),
              UserManager.shared.isUserLoggedIn() else { return }
        openCustomerDetails(with: customerId.uuidString)
    }

    private func openCustomerDetails(with customerId: String) {
        // If we're still on login, store for after login
        guard window?.rootViewController is UITabBarController else {
            pendingDeepLinkCustomerId = customerId
            return
        }
        
        performOpenCustomerDetails(customerId: customerId)
    }
    
    private func performOpenCustomerDetails(customerId: String) {
        let context = CoreDataManager.shared.context
        
        guard let uuid = UUID(uuidString: customerId) else {
            #if DEBUG
            print("Invalid customer ID format: \(customerId)")
            #endif
            return
        }
        
        guard let userId = UserManager.shared.sessionUserId else { return }
        
        let customer: Customer?
        do {
            customer = try fetchSessionCustomer(id: uuid, userId: userId, in: context)
        } catch {
            #if DEBUG
            print("Error finding customer: \(error)")
            #endif
            return
        }
        guard let customer else {
            #if DEBUG
            print("Customer not found with ID: \(customerId)")
            #endif
            return
        }
            
        guard let tabBarController = window?.rootViewController as? UITabBarController,
              let viewControllers = tabBarController.viewControllers,
              viewControllers.count > 0,
              let navigationController = viewControllers[0] as? UINavigationController else {
            return
        }

        tabBarController.selectedIndex = 0
        let customerDetailsVC = CustomerDetailsViewController(customer: customer)
        navigationController.pushViewController(customerDetailsVC, animated: true)
    }
    
    private func showRestoreDataPrompt(for url: URL) {
        let alert = UIAlertController(
            title: "Restore Backup",
            message: "Restore from backup is not available in this version.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        window?.rootViewController?.present(alert, animated: true)
    }
}
