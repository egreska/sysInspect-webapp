import UIKit

/// Edits one Narrowing: a customer-name fragment, an inspector-name fragment, and a date window.
final class NarrowingSheetViewController: UIViewController {
    var onApply: (([Filter]) -> Void)?

    private let customerField = NarrowingSheetViewController.fragmentField(placeholder: "Customer name")
    private let inspectorField = NarrowingSheetViewController.fragmentField(placeholder: "Inspector name")
    private let dateControl = UISegmentedControl(items: ["None", "7 days", "30 days", "Custom"])
    private let startPicker = UIDatePicker()
    private let endPicker = UIDatePicker()
    private let dateErrorLabel = UILabel()
    private let presetNameField = NarrowingSheetViewController.fragmentField(placeholder: "Preset name")
    private let loadButton = UIButton(type: .system)
    private let saveButton = UIButton(type: .system)

    private let startingFilters: [Filter]

    init(filters: [Filter]) {
        startingFilters = filters
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        startingFilters = []
        super.init(coder: coder)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Narrow"
        view.backgroundColor = .systemBackground
        navigationItem.leftBarButtonItem = UIBarButtonItem(barButtonSystemItem: .cancel, target: self, action: #selector(cancelTapped))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Apply", style: .done, target: self, action: #selector(applyTapped))

        dateControl.selectedSegmentIndex = 0
        dateControl.addTarget(self, action: #selector(dateModeChanged), for: .valueChanged)
        [startPicker, endPicker].forEach {
            $0.datePickerMode = .date
            $0.preferredDatePickerStyle = .compact
        }
        dateErrorLabel.font = AppTheme.font(.footnote)
        dateErrorLabel.textColor = AppTheme.destructive
        dateErrorLabel.numberOfLines = 0
        dateErrorLabel.isHidden = true

        loadButton.setTitle("Load Preset", for: .normal)
        loadButton.showsMenuAsPrimaryAction = true
        saveButton.setTitle("Save Preset", for: .normal)
        saveButton.addTarget(self, action: #selector(savePresetTapped), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [
            labeled("Customer name", customerField),
            labeled("Inspector name", inspectorField),
            labeled("Date window", dateControl),
            startPicker,
            endPicker,
            dateErrorLabel,
            loadButton,
            presetNameField,
            saveButton
        ])
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16)
        ])
        restore(startingFilters)
        refreshPresetMenu()
        dateModeChanged()
    }

    @objc private func cancelTapped() {
        dismiss(animated: true)
    }

    @objc private func applyTapped() {
        switch draftedFilters() {
        case let filters?:
            onApply?(filters)
            dismiss(animated: true)
        case nil:
            break
        }
    }

    @objc private func dateModeChanged() {
        let custom = dateControl.selectedSegmentIndex == 3
        startPicker.isHidden = !custom
        endPicker.isHidden = !custom
        if !custom { dateErrorLabel.isHidden = true }
    }

    @objc private func savePresetTapped() {
        switch draftedFilters() {
        case nil:
            break
        case let filters?:
            let name = presetNameField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !name.isEmpty else {
                dateErrorLabel.text = "Enter a preset name."
                dateErrorLabel.isHidden = false
                return
            }
            FilterPresetStorage.add(FilterPreset(name: name, filters: filters))
            presetNameField.text = nil
            dateErrorLabel.isHidden = true
            refreshPresetMenu()
        }
    }

    private func refreshPresetMenu() {
        let actions = FilterPresetStorage.load().map { preset in
            UIAction(title: preset.name) { [weak self] _ in
                self?.restore(preset.filters)
            }
        }
        loadButton.menu = UIMenu(children: actions)
        loadButton.isEnabled = !actions.isEmpty
    }

    private func restore(_ filters: [Filter]) {
        customerField.text = filters.first { $0.key == "customer" }?.value
        inspectorField.text = filters.first { $0.key == "inspector" }?.value
        let date = filters.first { $0.key == "date" }?.value
        switch date {
        case "7days":
            dateControl.selectedSegmentIndex = 1
        case "30days":
            dateControl.selectedSegmentIndex = 2
        case let value? where value.hasPrefix("custom:"):
            dateControl.selectedSegmentIndex = 3
            let parts = value.split(separator: ":")
            if parts.count >= 3,
               let start = DateFormatters.date(from: String(parts[1]), using: DateFormatters.isoDate),
               let end = DateFormatters.date(from: String(parts[2]), using: DateFormatters.isoDate) {
                startPicker.date = start
                endPicker.date = end
            }
        default:
            dateControl.selectedSegmentIndex = 0
        }
        dateModeChanged()
    }

    private func draftedFilters() -> [Filter]? {
        var filters: [Filter] = []
        let customer = customerField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !customer.isEmpty { filters.append(Filter(key: "customer", value: customer)) }
        let inspector = inspectorField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !inspector.isEmpty { filters.append(Filter(key: "inspector", value: inspector)) }
        switch dateControl.selectedSegmentIndex {
        case 1:
            filters.append(Filter(key: "date", value: "7days"))
        case 2:
            filters.append(Filter(key: "date", value: "30days"))
        case 3:
            let calendar = Calendar.current
            let start = calendar.startOfDay(for: startPicker.date)
            let end = calendar.startOfDay(for: endPicker.date)
            guard start <= end else {
                dateErrorLabel.text = "The start date is after the end date."
                dateErrorLabel.isHidden = false
                return nil
            }
            let startText = DateFormatters.format(start, using: DateFormatters.isoDate)
            let endText = DateFormatters.format(end, using: DateFormatters.isoDate)
            filters.append(Filter(key: "date", value: "custom:\(startText):\(endText)"))
        default:
            break
        }
        dateErrorLabel.isHidden = true
        return filters
    }

    private func labeled(_ title: String, _ control: UIView) -> UIView {
        let label = UILabel()
        label.text = title
        label.font = AppTheme.font(.subheadline)
        label.adjustsFontForContentSizeCategory = true
        let stack = UIStackView(arrangedSubviews: [label, control])
        stack.axis = .vertical
        stack.spacing = 4
        return stack
    }

    private static func fragmentField(placeholder: String) -> UITextField {
        let field = UITextField()
        field.placeholder = placeholder
        field.borderStyle = .roundedRect
        field.autocapitalizationType = .none
        field.autocorrectionType = .no
        field.clearButtonMode = .whileEditing
        field.font = AppTheme.font(.body)
        field.adjustsFontForContentSizeCategory = true
        field.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        return field
    }
}
