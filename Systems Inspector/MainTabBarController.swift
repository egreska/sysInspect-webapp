//
//  MainTabBarController.swift
//  Systems Inspector
//
//  Created by Eric Greska on 5/22/25.
//

import UIKit
import CoreData

class MainTabBarController: UITabBarController, UITabBarControllerDelegate, UINavigationControllerDelegate {
    
    private let syncIndicatorView: UIImageView = {
        let iv = UIImageView(frame: CGRect(x: 0, y: 0, width: 28, height: 28))
        iv.contentMode = .scaleAspectFit
        iv.tintColor = .label
        iv.preferredSymbolConfiguration = UIImage.SymbolConfiguration(textStyle: .body)
        iv.isAccessibilityElement = false
        iv.isUserInteractionEnabled = false
        return iv
    }()

    private lazy var syncItem: UIBarButtonItem = {
        let item = UIBarButtonItem(customView: syncIndicatorView)
        item.accessibilityLabel = "Sync"
        return item
    }()

    /// Root of the tab that currently holds the Sync symbol. A pushed screen keeps the system Back button.
    private weak var syncHost: UIViewController?
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        delegate = self
        setupTabBar()
        setupViewControllers()
        setupSyncIndicator()
        setupObservers()
    }
    
    private func setupSyncIndicator() {
        updateSyncIndicator()
        placeSyncIndicator()
    }

    /// Puts the Sync symbol on the leading edge of the visible tab's root. One image view can live in only one bar.
    private func placeSyncIndicator() {
        guard let nav = selectedViewController as? UINavigationController,
              let root = nav.viewControllers.first else { return }
        guard syncHost !== root else { return }
        if syncHost?.navigationItem.leftBarButtonItem === syncItem {
            syncHost?.navigationItem.leftBarButtonItem = nil
        }
        root.navigationItem.leftBarButtonItem = syncItem
        syncHost = root
    }
    
    private func updateSyncIndicator() {
        applySyncIndicator(status: CoreDataManager.shared.currentCloudKitSyncStatus)
    }

    /// One label tint for every Sync state. The symbol carries the state. A palette tint here
    /// showed up in Crashlytics during CloudKit notifications.
    private func applySyncIndicator(status: CoreDataManager.CloudKitSyncStatus) {
        let symbolName: String
        switch status {
        case .succeeded:
            symbolName = "checkmark.icloud.fill"
        case .inProgress:
            symbolName = "arrow.triangle.2.circlepath.icloud"
        case .failed:
            symbolName = "exclamationmark.icloud.fill"
        case .notStarted:
            symbolName = "icloud"
        }
        syncIndicatorView.image = UIImage(systemName: symbolName)
        syncIndicatorView.tintColor = .label
        syncItem.accessibilityValue = status.displayString
    }
    
    private func setupObservers() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(cloudKitSyncStatusChanged(_:)),
            name: .cloudKitSyncStatusChanged,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(coreDataSaveDidFail(_:)),
            name: .coreDataSaveDidFail,
            object: nil
        )
    }
    
    private var cloudKitWasPaused = false

    @objc private func cloudKitSyncStatusChanged(_ notification: Notification) {
        guard let status = notification.object as? CoreDataManager.CloudKitSyncStatus else { return }
        // Defer one turn so we are not updating UIImageView inside Core Data / NotificationCenter
        // call stacks that may still be visiting tint (Crashlytics: objc_loadWeak in _tintColorDidChange).
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.applySyncIndicator(status: status)
            if case .failed = status { self.cloudKitWasPaused = true }
            if case .succeeded = status, self.cloudKitWasPaused {
                self.cloudKitWasPaused = false
                let vc = (self.selectedViewController as? UINavigationController)?.topViewController ?? self.selectedViewController ?? self
                ToastView.show(
                    on: vc,
                    message: CoreDataManager.CloudKitSyncStatus.succeeded.displayString,
                    duration: 2.5
                )
            }
        }
    }

    @objc private func coreDataSaveDidFail(_ notification: Notification) {
        let vc = (selectedViewController as? UINavigationController)?.topViewController ?? selectedViewController ?? self
        let alert = UIAlertController(
            title: "Save Failed",
            message: "Couldn't sync. Check iCloud in Settings to fix sync issues.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Open Settings", style: .default) { _ in
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url)
            }
        })
        alert.addAction(UIAlertAction(title: "OK", style: .cancel))
        vc.present(alert, animated: true)
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        placeSyncIndicator()
        openPendingDeepLinkIfNeeded()
    }
    
    func tabBarController(_ tabBarController: UITabBarController, didSelect viewController: UIViewController) {
        placeSyncIndicator()
    }
    
    func navigationController(_ navigationController: UINavigationController, didShow viewController: UIViewController, animated: Bool) {
        if navigationController.viewControllers.last === viewController {
            placeSyncIndicator()
        }
    }
    
    private func openPendingDeepLinkIfNeeded() {
        guard let sceneDelegate = view.window?.windowScene?.delegate as? SceneDelegate,
              let customerId = sceneDelegate.consumePendingDeepLinkCustomerId() else {
            return
        }
        let context = CoreDataManager.shared.context
        guard let uuid = UUID(uuidString: customerId) else { return }
        guard let userId = UserManager.shared.sessionUserId,
              let customer = try? fetchSessionCustomer(id: uuid, userId: userId, in: context) else { return }
        navigateToCustomerDetails(customer)
    }

    
    // MARK: - Setup
    private func setupTabBar() {
        tabBar.tintColor = AppTheme.primary
        tabBar.unselectedItemTintColor = AppTheme.textSecondary

        let appearance = UITabBarAppearance()
        appearance.configureWithDefaultBackground()
        tabBar.standardAppearance = appearance
        tabBar.scrollEdgeAppearance = appearance
    }
    
    private func setupViewControllers() {
        // Create customer directory tab
        let customerDirectoryVC = CustomerDirectoryViewController()
        let customerDirectoryNav = createNavigationController(
            rootViewController: customerDirectoryVC,
            title: "Customers",
            image: UIImage(systemName: "person.3"),
            selectedImage: UIImage(systemName: "person.3.fill")
        )
        customerDirectoryNav.tabBarItem.accessibilityLabel = "Customers"
        
        // Create reports tab
        let reportsVC = ReportViewController()
        let reportsNav = createNavigationController(
            rootViewController: reportsVC,
            title: "Reports",
            image: UIImage(systemName: "doc.text"),
            selectedImage: UIImage(systemName: "doc.text.fill")
        )
        reportsNav.tabBarItem.accessibilityLabel = "Reports"
        
        // Create settings tab
        let settingsVC = SettingsViewController()
        let settingsNav = createNavigationController(
            rootViewController: settingsVC,
            title: "Settings",
            image: UIImage(systemName: "gearshape"),
            selectedImage: UIImage(systemName: "gearshape.fill")
        )
        settingsNav.tabBarItem.accessibilityLabel = "Settings"
        
        // Set the view controllers
        viewControllers = [customerDirectoryNav, reportsNav, settingsNav]
        
        // Set the default selected tab
        selectedIndex = 0
    }
    
    private func createNavigationController(rootViewController: UIViewController, title: String, image: UIImage?, selectedImage: UIImage? = nil) -> UINavigationController {
        let navController = UINavigationController(rootViewController: rootViewController)
        navController.delegate = self
        
        // Configure navigation bar appearance
        configureNavigationBar(navController.navigationBar)
        
        // Set the tab bar item
        rootViewController.title = title
        rootViewController.navigationItem.largeTitleDisplayMode = .always
        navController.tabBarItem.title = title
        navController.tabBarItem.image = image
        
        if let selectedImage = selectedImage {
            navController.tabBarItem.selectedImage = selectedImage
        }
        
        return navController
    }
    
    private func configureNavigationBar(_ navigationBar: UINavigationBar) {
        navigationBar.prefersLargeTitles = true

        let appearance = UINavigationBarAppearance()
        appearance.configureWithDefaultBackground()

        navigationBar.standardAppearance = appearance
        navigationBar.scrollEdgeAppearance = appearance
        navigationBar.compactAppearance = appearance
    }
    
    // MARK: - Public Methods
    
    /// Navigate to a specific tab
    func navigateToTab(_ index: Int) {
        guard index >= 0 && index < (viewControllers?.count ?? 0) else { return }
        selectedIndex = index
    }
    
    func navigateToResumeInspection(_ inspection: Inspection) {
        // First switch to customers tab
        selectedIndex = 0
        
        // Get the navigation controller
        guard let navController = selectedViewController as? UINavigationController else { return }
        
        // Create and push the inspection form configured for resuming
        let inspectionFormVC = InspectionItemFormViewController(viewModel: InspectionFormViewModel(existingInspection: inspection))
        navController.pushViewController(inspectionFormVC, animated: true)
    }
    
    /// Navigate to customer details
    func navigateToCustomerDetails(_ customer: Customer, showAddedToast: Bool = false) {
        // First switch to customers tab
        selectedIndex = 0

        // Get the navigation controller
        guard let navController = selectedViewController as? UINavigationController else { return }

        let customerDetailsVC = CustomerDetailsViewController(customer: customer)
        navController.pushViewController(customerDetailsVC, animated: true)
        if showAddedToast {
            ToastView.show(on: customerDetailsVC, message: "Customer added")
        }
    }
}
