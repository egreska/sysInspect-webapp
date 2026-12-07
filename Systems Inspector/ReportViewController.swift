//
//  ReportViewController.swift
//  Systems Inspector
//
//  Created by Eric Greska on 5/22/25.
import UIKit
import CoreData
import QuickLook
import MessageUI

class ReportViewController: UIViewController {
    
    // MARK: - Properties
    private let reportGenerator = ReportGenerator()
    private var inspections: [Inspection] = []
    private var selectedInspection: Inspection?
    /// Checkmarked inspections used for PDF and CSV export.
    private var selectedInspections: [Inspection] = [] {
        didSet { selectedInspectionIDs = Set(selectedInspections.map(\.objectID)) }
    }
    private var selectedInspectionIDs: Set<NSManagedObjectID> = []
    private var selectedSortCriteria: SortCriteria = .entryOrder
    private var activeFilters: [Filter] = []
    private var isLoadingInspections = false
    private static let skeletonRowCount = 6
    private lazy var progressOverlay = ReportProgressOverlay()
    private var currentPreviewURL: URL?
    
    // MARK: - UI Components
    private let tableView = UITableView()
    private let filterButton = UIButton(type: .system)
    private let sortButton = UIButton(type: .system)
    private let filterChipsScrollView = UIScrollView()
    private let filterChipsStack = UIStackView()
    private var filterChipsScrollViewHeightConstraint: NSLayoutConstraint?
    private let generatePDFButton = UIButton(type: .system)
    private let generateCSVButton = UIButton(type: .system)
    private lazy var reportsEmptyStateView: EmptyStateView = {
        let view = EmptyStateView()
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    // MARK: - Color and Style Constants

    // MARK: - View Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        installSortMenu()
        rebuildFilterChips()
        fetchInspections()
        setupAccessibilityOrder()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        fetchInspections()
    }
    
    private func setupAccessibilityOrder() {
        view.accessibilityElements = [filterButton, sortButton, filterChipsScrollView, tableView, generatePDFButton, generateCSVButton]
    }
    
    // MARK: - UI Setup
    private func setupUI() {
        title = "Reports"
        view.backgroundColor = AppTheme.background
        
        tableView.register(SubtitleCell.self, forCellReuseIdentifier: "InspectionCell")
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 60
        tableView.register(SkeletonCell.self, forCellReuseIdentifier: SkeletonCell.reuseId)
        tableView.dataSource = self
        tableView.delegate = self
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.tableFooterView = UIView()
        tableView.allowsMultipleSelection = true
        
        // Setup Filter Button
        configureChoiceButton(filterButton, title: "Filter", symbolName: "line.3.horizontal.decrease")
        filterButton.accessibilityLabel = "Filter"
        filterButton.addTarget(self, action: #selector(showFilterOptions), for: .touchUpInside)
        filterButton.translatesAutoresizingMaskIntoConstraints = false
        
        // Setup Sort Button
        configureChoiceButton(sortButton, title: "Entry Order", symbolName: "arrow.up.arrow.down")
        sortButton.accessibilityLabel = "Sort"
        sortButton.accessibilityValue = "Entry Order"
        sortButton.showsMenuAsPrimaryAction = true
        sortButton.translatesAutoresizingMaskIntoConstraints = false
        
        // Setup Generate PDF Button
        generatePDFButton.setTitle("Generate PDF Report", for: .normal)
        generatePDFButton.accessibilityLabel = "Generate PDF report"
        generatePDFButton.addTarget(self, action: #selector(generatePDFReport), for: .touchUpInside)
        generatePDFButton.backgroundColor = AppTheme.primary
        generatePDFButton.setTitleColor(AppTheme.primaryContrast, for: .normal)
        generatePDFButton.layer.cornerRadius = 8
        generatePDFButton.translatesAutoresizingMaskIntoConstraints = false
        applyPDFButtonWrapping()
        
        // Setup Generate CSV Button
        configureCSVButton()
        generateCSVButton.accessibilityLabel = "Generate CSV report"
        generateCSVButton.addTarget(self, action: #selector(generateCSVReport), for: .touchUpInside)
        generateCSVButton.translatesAutoresizingMaskIntoConstraints = false
        
        // Create button stack
        let buttonStack = UIStackView(arrangedSubviews: [generatePDFButton, generateCSVButton])
        buttonStack.axis = .horizontal
        buttonStack.spacing = 8
        buttonStack.distribution = .fillEqually
        buttonStack.translatesAutoresizingMaskIntoConstraints = false
        
        let filterSortStack = UIStackView(arrangedSubviews: [filterButton, sortButton])
        filterSortStack.axis = .horizontal
        filterSortStack.spacing = 8
        filterSortStack.distribution = .fillEqually
        filterSortStack.translatesAutoresizingMaskIntoConstraints = false
        
        filterChipsStack.axis = .horizontal
        filterChipsStack.spacing = 8
        filterChipsStack.alignment = .center
        filterChipsStack.translatesAutoresizingMaskIntoConstraints = false
        
        filterChipsScrollView.showsHorizontalScrollIndicator = false
        filterChipsScrollView.translatesAutoresizingMaskIntoConstraints = false
        filterChipsScrollView.addSubview(filterChipsStack)
        
        view.addSubview(filterSortStack)
        view.addSubview(filterChipsScrollView)
        view.addSubview(tableView)
        view.addSubview(buttonStack)
        
        filterChipsScrollViewHeightConstraint = filterChipsScrollView.heightAnchor.constraint(equalToConstant: 0)
        
        NSLayoutConstraint.activate([
            filterSortStack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            filterSortStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            filterSortStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            
            filterChipsScrollView.topAnchor.constraint(equalTo: filterSortStack.bottomAnchor, constant: 8),
            filterChipsScrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            filterChipsScrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            filterChipsScrollViewHeightConstraint!,
            
            filterChipsStack.leadingAnchor.constraint(equalTo: filterChipsScrollView.contentLayoutGuide.leadingAnchor, constant: 16),
            filterChipsStack.trailingAnchor.constraint(equalTo: filterChipsScrollView.contentLayoutGuide.trailingAnchor, constant: -16),
            filterChipsStack.topAnchor.constraint(equalTo: filterChipsScrollView.contentLayoutGuide.topAnchor),
            filterChipsStack.bottomAnchor.constraint(equalTo: filterChipsScrollView.contentLayoutGuide.bottomAnchor),
            filterChipsStack.heightAnchor.constraint(equalToConstant: 44),
            
            tableView.topAnchor.constraint(equalTo: filterChipsScrollView.bottomAnchor, constant: 8),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: buttonStack.topAnchor, constant: -16),
            
            buttonStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            buttonStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            buttonStack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16),
            generatePDFButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
            generateCSVButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
        ])
    }
    
    private func updateEmptyState() {
        guard inspections.isEmpty else {
            tableView.backgroundView = nil
            return
        }
        let container = UIView(frame: tableView.bounds)
        container.backgroundColor = AppTheme.background
        container.addSubview(reportsEmptyStateView)
        NSLayoutConstraint.activate([
            reportsEmptyStateView.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            reportsEmptyStateView.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            reportsEmptyStateView.leadingAnchor.constraint(greaterThanOrEqualTo: container.leadingAnchor, constant: 32),
            reportsEmptyStateView.trailingAnchor.constraint(lessThanOrEqualTo: container.trailingAnchor, constant: -32)
        ])
        if !activeFilters.isEmpty {
            reportsEmptyStateView.configure(
                symbolNames: ["line.3.horizontal.decrease.circle"],
                symbolPointSize: 52,
                title: "No inspections match your filters",
                message: "Clear filters to see all inspections, or add a new inspection from a customer.",
                buttonTitle: "Clear filters",
                buttonAction: { [weak self] in self?.clearFiltersTapped() }
            )
        } else {
            reportsEmptyStateView.configure(
                symbolNames: ["doc.text", "clipboard"],
                symbolPointSize: 48,
                title: "No inspections yet",
                message: "Add your first inspection from a customer to generate PDF or CSV reports.",
                buttonTitle: nil,
                buttonAction: nil
            )
        }
        tableView.backgroundView = container
    }
    
    @objc private func clearFiltersTapped() {
        activeFilters = []
        rebuildFilterChips()
        fetchInspections()
    }
    
    private func rebuildFilterChips() {
        filterChipsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let chipHeight: CGFloat = 44
        for (index, filter) in activeFilters.enumerated() {
            let label = displayLabel(for: filter)
            let keyLabel = filter.key == "inspector"
                ? "Inspector Name"
                : filter.key.prefix(1).uppercased() + filter.key.dropFirst()
            let chip = FilterChipView(title: "\(keyLabel): \(label)")
            chip.onRemove = { [weak self] in
                self?.removeFilter(at: index)
            }
            chip.translatesAutoresizingMaskIntoConstraints = false
            filterChipsStack.addArrangedSubview(chip)
            chip.heightAnchor.constraint(equalToConstant: chipHeight).isActive = true
        }
        filterChipsScrollViewHeightConstraint?.constant = activeFilters.isEmpty ? 0 : 44
        filterChipsScrollView.isHidden = activeFilters.isEmpty
    }
    
    private func dateRangeDescriptionFromFilters() -> String? {
        guard let dateFilter = activeFilters.first(where: { $0.key == "date" }) else { return nil }
        return displayLabel(for: dateFilter)
    }
    
    private func displayLabel(for filter: Filter) -> String {
        switch filter.key {
        case "date":
            if filter.value == "7days" { return "Last 7 days" }
            if filter.value == "30days" { return "Last 30 days" }
            if filter.value.hasPrefix("custom:") {
                let parts = filter.value.split(separator: ":")
                if parts.count >= 3 { return "\(parts[1]) – \(parts[2])" }
            }
            return filter.value
        default:
            return filter.value
        }
    }
    
    private func removeFilter(at index: Int) {
        guard index < activeFilters.count else { return }
        activeFilters.remove(at: index)
        rebuildFilterChips()
        fetchInspections()
    }
    
    private func fetchInspections() {
        isLoadingInspections = true
        tableView.reloadData()
        
        let fetchRequest: NSFetchRequest<Inspection> = Inspection.fetchRequest()
        fetchRequest.predicate = ReportInspectionQuery.predicate(
            sessionUserId: UserManager.shared.sessionUserId,
            filters: activeFilters
        )
        CoreDataManager.shared.performBackgroundTask { [weak self] context in
            guard let self = self else { return }
            do {
                let result = try context.fetch(fetchRequest)
                let objectIDs = result.map(\.objectID)
                DispatchQueue.main.async {
                    let mainContext = CoreDataManager.shared.context
                    let mainResult = objectIDs.compactMap { try? mainContext.existingObject(with: $0) as? Inspection }
                    self.isLoadingInspections = false
                    self.inspections = ReportOrder.inspections(
                        mainResult,
                        by: self.selectedSortCriteria,
                        date: { $0.date },
                        customerName: { $0.customer?.name ?? "" }
                    )
                    let resultIDs = Set(objectIDs)
                    if let selected = self.selectedInspection, !resultIDs.contains(selected.objectID) {
                        self.selectedInspection = nil
                    }
                    self.selectedInspections.removeAll { !resultIDs.contains($0.objectID) }
                    self.tableView.reloadSections(IndexSet(integer: 0), with: .automatic)
                    self.restoreTableSelection()
                    self.updateEmptyState()
                }
            } catch {
                DispatchQueue.main.async {
                    self.isLoadingInspections = false
                    self.tableView.reloadData()
                    #if DEBUG
                    print("Error fetching inspections: \(error)")
                    #endif
                }
            }
        }
    }
    
    // MARK: - Button Actions
    @objc private func showFilterOptions() {
        let sheet = NarrowingSheetViewController(filters: activeFilters)
        sheet.onApply = { [weak self] filters in
            guard let self else { return }
            self.activeFilters = filters
            self.rebuildFilterChips()
            self.fetchInspections()
        }
        let navigation = UINavigationController(rootViewController: sheet)
        if let presentation = navigation.sheetPresentationController {
            presentation.detents = [.large()]
            presentation.prefersGrabberVisible = true
        }
        present(navigation, animated: true)
    }

    private func installSortMenu() {
        func choice(_ title: String, _ criteria: SortCriteria, buttonTitle: String) -> UIAction {
            UIAction(title: title, state: selectedSortCriteria == criteria ? .on : .off) { [weak self] _ in
                self?.updateSortCriteria(criteria, title: buttonTitle)
            }
        }
        let item = UIMenu(title: "Item", options: .displayInline, children: [
            choice("As Entered", .entryOrder, buttonTitle: "Entry Order"),
            choice("Importance", .importance, buttonTitle: "Importance"),
            choice("Primary Location", .primaryLocation, buttonTitle: "Primary Location"),
            choice("Issue Type", .issue, buttonTitle: "Issue Type")
        ])
        let inspection = UIMenu(title: "Inspection", options: .displayInline, children: [
            choice("Date", .date, buttonTitle: "Date"),
            choice("Customer", .customer, buttonTitle: "Customer")
        ])
        sortButton.menu = UIMenu(children: [item, inspection])
    }

    private func updateSortCriteria(_ criteria: SortCriteria, title: String) {
        selectedSortCriteria = criteria
        configureChoiceButton(sortButton, title: title, symbolName: "arrow.up.arrow.down")
        sortButton.accessibilityLabel = "Sort"
        sortButton.accessibilityValue = title
        installSortMenu()
        fetchInspections()
    }

    private func configureChoiceButton(_ button: UIButton, title: String, symbolName: String) {
            var config = UIButton.Configuration.plain()
            config.title = title
            config.image = UIImage(systemName: symbolName)
            config.imagePlacement = .leading
            config.imagePadding = 6
            config.baseForegroundColor = AppTheme.primary
            config.background.backgroundColor = AppTheme.surface
            config.background.cornerRadius = 8
            config.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 10, bottom: 10, trailing: 10)
            config.titleLineBreakMode = .byTruncatingTail
            config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
                var outgoing = incoming
                outgoing.font = AppTheme.font(.subheadline)
                return outgoing
            }
            button.configuration = config
        }

        private func applyPDFButtonWrapping() {
            var config = UIButton.Configuration.plain()
            config.title = "Generate PDF Report"
            config.baseForegroundColor = AppTheme.primaryContrast
            config.background.backgroundColor = AppTheme.primary
            config.background.cornerRadius = 8
            config.titleLineBreakMode = .byWordWrapping
            config.titleAlignment = .center
            config.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 8, bottom: 12, trailing: 8)
            generatePDFButton.configuration = config
            generatePDFButton.titleLabel?.numberOfLines = 0
            generatePDFButton.titleLabel?.textAlignment = .center
            generatePDFButton.setContentCompressionResistancePriority(.required, for: .vertical)
        }

        private func configureCSVButton() {
            var config = UIButton.Configuration.plain()
            config.title = "Generate CSV Report"
            config.image = UIImage(systemName: "square.and.arrow.up")
            config.imagePadding = 6
            config.baseForegroundColor = AppTheme.primary
            config.background.backgroundColor = .clear
            config.background.strokeColor = AppTheme.primary
            config.background.strokeWidth = 1
            config.background.cornerRadius = 8
            config.titleLineBreakMode = .byWordWrapping
            config.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 8, bottom: 12, trailing: 8)
            config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
                var outgoing = incoming
                outgoing.font = AppTheme.fontMedium(.subheadline)
                return outgoing
            }
            generateCSVButton.configuration = config
            generateCSVButton.titleLabel?.numberOfLines = 0
            generateCSVButton.titleLabel?.textAlignment = .center
            generateCSVButton.setContentCompressionResistancePriority(.required, for: .vertical)
        }
        
        // MARK: - Report
        private func reportSelection() -> ReportFromInspections.Selection {
            ReportFromInspections.Selection(
                list: inspections,
                checked: selectedInspections,
                highlighted: selectedInspection
            )
        }

        @objc private func generatePDFReport() {
            let selection = reportSelection()
            guard !ReportFromInspections.inspections(for: selection, format: .pdf).isEmpty else {
                showAlert(message: "No inspection selected. Please select an inspection from the list.")
                return
            }
            guard ReportFromInspections.canJoin(selection) else {
                showAlert(message: CombinedPDFJoinRule.mixedSelectionMessage)
                return
            }
            let optionsVC = ReportPDFLayoutOptionsViewController()
            optionsVC.delegate = self
            let nav = UINavigationController(rootViewController: optionsVC)
            if let sheet = nav.sheetPresentationController {
                sheet.detents = [.medium(), .large()]
                sheet.prefersGrabberVisible = true
            }
            present(nav, animated: true)
        }

        private func generatePDFWithLayoutOptions(_ layoutOptions: PDFLayoutOptions) {
            let selection = reportSelection()
            guard !ReportFromInspections.inspections(for: selection, format: .pdf).isEmpty else {
                showAlert(message: "No inspection selected. Please select an inspection from the list.")
                return
            }
            progressOverlay.show(in: self, message: "Generating PDF…")
            generatePDFButton.isEnabled = false
            generateCSVButton.isEnabled = false
            ReportFromInspections.run(
                selection,
                format: .pdf,
                sortCriteria: selectedSortCriteria,
                layoutOptions: layoutOptions,
                dateRangeDescription: dateRangeDescriptionFromFilters(),
                header: ReportNames.shared.header(),
                generator: reportGenerator
            ) { [weak self] result in
                guard let self else { return }
                self.finishExport(result: result) { package in
                    self.saveAndSharePDFReport(package)
                }
            }
        }

        @objc private func generateCSVReport() {
            let selection = reportSelection()
            let toExport = ReportFromInspections.inspections(for: selection, format: .csv)
            guard !toExport.isEmpty else {
                showAlert(message: "No inspections available to generate a report.")
                return
            }
            progressOverlay.show(in: self, message: "Generating CSV…")
            generatePDFButton.isEnabled = false
            generateCSVButton.isEnabled = false
            ReportFromInspections.run(
                selection,
                format: .csv,
                sortCriteria: selectedSortCriteria,
                dateRangeDescription: dateRangeDescriptionFromFilters(),
                header: ReportNames.shared.header(),
                generator: reportGenerator
            ) { [weak self] result in
                guard let self else { return }
                self.finishExport(result: result) { package in
                    self.saveAndShareReportPackage(package, inspectionCount: toExport.count)
                }
            }
        }
    
    private func finishExport(result: ReportExportResult, onPackage: ((ReportPackage) -> Void)? = nil) {
        progressOverlay.hide()
        generatePDFButton.isEnabled = true
        generateCSVButton.isEnabled = true
        switch result {
        case .package(let package):
            onPackage?(package)
        case .joinFailed:
            showAlert(message: CombinedPDFJoinRule.mixedSelectionMessage)
        case .empty, .failed:
            showAlert(message: "Couldn't generate the report. Try again.")
        }
    }
    
    // New method to handle report package sharing
    private func saveAndShareReportPackage(_ reportPackage: ReportPackage, inspectionCount: Int = 0) {
        let tempDirectory = FileManager.default.temporaryDirectory
        let csvURL = tempDirectory.appendingPathComponent(reportPackage.fileName)
        
        var itemsToShare: [Any] = []
        
        do {
            try reportPackage.data.write(to: csvURL)
            itemsToShare.append(csvURL)
            
            if let zipData = reportPackage.companionData, let zipName = reportPackage.companionFileName {
                let zipURL = tempDirectory.appendingPathComponent(zipName)
                try zipData.write(to: zipURL)
                itemsToShare.append(zipURL)
            }
            
            let summary = "Systems Inspector Report – \(inspectionCount) inspection\(inspectionCount == 1 ? "" : "s"). Generated \(DateFormatters.format(Date(), using: DateFormatters.mediumDateTime))."
            itemsToShare.append(summary)
            
            let customActivities: [UIActivity] = [
                CopySummaryActivity(),
                EmailReportActivity(presenter: self)
            ]
            
            HapticManager.success()
            ToastView.show(on: self, message: "Report ready", duration: 2.0)
            
            // Present activity controller with both files
            let activityViewController = UIActivityViewController(
                activityItems: itemsToShare,
                applicationActivities: customActivities
            )
            
            // Customize the activity controller
            activityViewController.setValue("Systems Inspector Report", forKey: "subject")
            
            // For iPad support
            if let popoverController = activityViewController.popoverPresentationController {
                popoverController.sourceView = view
                popoverController.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
                popoverController.permittedArrowDirections = []
            }
            
            present(activityViewController, animated: true)
            
        } catch {
            #if DEBUG
            print("Error saving report package: \(error)")
            #endif
            showAlert(message: "Couldn't save the report files. Try again.")
        }
    }

    private func saveAndSharePDFReport(_ package: ReportPackage) {
        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent(package.fileName)
        do {
            try package.data.write(to: fileURL)
            currentPreviewURL = fileURL
            HapticManager.success()
            ToastView.show(on: self, message: "Report ready", duration: 2.0)
            let ql = QLPreviewController()
            ql.dataSource = self
            present(ql, animated: true)
        } catch {
            #if DEBUG
            print("Error saving report: \(error)")
            #endif
            showAlert(message: "Couldn't save the report. Try again.")
        }
    }

    
    // MARK: - Helper Methods
    private func showAlert(message: String) {
        let alert = UIAlertController(title: "Error", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}

// MARK: - UITableViewDataSource
extension ReportViewController: UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if isLoadingInspections && inspections.isEmpty { return Self.skeletonRowCount }
        return inspections.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if isLoadingInspections && inspections.isEmpty {
            return tableView.dequeueReusableCell(withIdentifier: SkeletonCell.reuseId, for: indexPath)
        }
        let cell = tableView.dequeueReusableCell(withIdentifier: "InspectionCell", for: indexPath)
        let inspection = inspections[indexPath.row]
        
        // Configure cell
        let dateString = inspection.date.map { DateFormatters.format($0, using: DateFormatters.mediumDateTime) } ?? "Unknown Date"
                cell.textLabel?.text = "Inspection on \(dateString)"

        let customerName = inspection.customer?.name ?? "Unknown Customer"
                cell.detailTextLabel?.text = "Customer: \(customerName)"
        
        cell.accessoryType = selectedInspectionIDs.contains(inspection.objectID) ? .checkmark : .none
        
        return cell
    }
    
    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        return "Select inspection(s) for reports"
    }
}

// MARK: - UITableViewDelegate
extension ReportViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        guard !isLoadingInspections, indexPath.row < inspections.count else {
            tableView.deselectRow(at: indexPath, animated: true)
            return
        }
        let inspection = inspections[indexPath.row]
        selectedInspection = inspection
        if !selectedInspectionIDs.contains(inspection.objectID) {
            selectedInspections.append(inspection)
        }
        tableView.cellForRow(at: indexPath)?.accessoryType = .checkmark
    }
    
    func tableView(_ tableView: UITableView, didDeselectRowAt indexPath: IndexPath) {
        guard !isLoadingInspections, indexPath.row < inspections.count else { return }
        let inspection = inspections[indexPath.row]
        selectedInspections.removeAll { $0.objectID == inspection.objectID }
        tableView.cellForRow(at: indexPath)?.accessoryType = .none
    }
    
    private func restoreTableSelection() {
        let selectedIDs = Set(selectedInspections.map(\.objectID))
        for (index, inspection) in inspections.enumerated() {
            if selectedIDs.contains(inspection.objectID) {
                tableView.selectRow(at: IndexPath(row: index, section: 0), animated: false, scrollPosition: .none)
            }
        }
    }
}

// MARK: - ReportPDFLayoutOptionsDelegate
extension ReportViewController: ReportPDFLayoutOptionsDelegate {
    func reportPDFLayoutOptions(_ controller: ReportPDFLayoutOptionsViewController, didChoose options: PDFLayoutOptions) {
        generatePDFWithLayoutOptions(options)
    }
}

// MARK: - QLPreviewControllerDataSource
extension ReportViewController: QLPreviewControllerDataSource {
    func numberOfPreviewItems(in controller: QLPreviewController) -> Int {
        currentPreviewURL != nil ? 1 : 0
    }
    
    func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
        (currentPreviewURL ?? URL(fileURLWithPath: "")) as QLPreviewItem
    }
}
