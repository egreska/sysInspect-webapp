//
//  ForgotPasswordViewController.swift
//  Systems Inspector
//
//  Handles password recovery flow
//  Created on 1/29/26.
//

import UIKit

class ForgotPasswordViewController: UIViewController {
    
    // MARK: - UI Components
    private let scrollView = UIScrollView()
    private let contentView = UIView()
    
    private let titleLabel: UILabel = {
        let label = UILabel()
        label.text = "Reset Password"
        label.font = .preferredFont(forTextStyle: .title1)
        label.adjustsFontForContentSizeCategory = true
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private let instructionLabel: UILabel = {
        let label = UILabel()
        label.text = "Enter your email and answer your security question to reset your password."
        label.font = .preferredFont(forTextStyle: .subheadline)
        label.adjustsFontForContentSizeCategory = true
        label.textAlignment = .center
        label.numberOfLines = 0
        label.textColor = .secondaryLabel
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private let emailTextField: UITextField = {
        let textField = UITextField()
        textField.placeholder = "Email"
        textField.borderStyle = .roundedRect
        textField.keyboardType = .emailAddress
        textField.textContentType = .username
        textField.clearButtonMode = .whileEditing
        textField.autocapitalizationType = .none
        textField.font = AppTheme.font(.body)
        textField.adjustsFontForContentSizeCategory = true
        textField.translatesAutoresizingMaskIntoConstraints = false
        return textField
    }()
    
    private let emailErrorLabel = ForgotPasswordViewController.fieldErrorLabel()
    private let resetErrorLabel = ForgotPasswordViewController.fieldErrorLabel()

    private static func fieldErrorLabel() -> UILabel {
        let label = UILabel()
        label.font = AppTheme.font(.footnote)
        label.textColor = AppTheme.destructive
        label.numberOfLines = 0
        label.isHidden = true
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }

    private let checkEmailButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle("Check Email", for: .normal)
        button.backgroundColor = AppTheme.primary
        button.setTitleColor(AppTheme.primaryContrast, for: .normal)
        button.layer.cornerRadius = 8
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()
    
    // Security question section (hidden initially)
    private let securityQuestionContainerView = UIView()
    
    private let securityQuestionLabel: UILabel = {
        let label = UILabel()
        label.font = .preferredFont(forTextStyle: .subheadline)
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private let securityAnswerTextField: UITextField = {
        let textField = UITextField()
        textField.placeholder = "Your Answer"
        textField.borderStyle = .roundedRect
        textField.isSecureTextEntry = true
        textField.textContentType = .password
        textField.clearButtonMode = .whileEditing
        textField.autocapitalizationType = .none
        textField.font = AppTheme.font(.body)
        textField.adjustsFontForContentSizeCategory = true
        textField.translatesAutoresizingMaskIntoConstraints = false
        return textField
    }()
    
    private let newPasswordTextField: UITextField = {
        let textField = UITextField()
        textField.placeholder = "New Password"
        textField.borderStyle = .roundedRect
        textField.isSecureTextEntry = true
        textField.textContentType = .newPassword
        textField.clearButtonMode = .whileEditing
        textField.font = AppTheme.font(.body)
        textField.adjustsFontForContentSizeCategory = true
        textField.translatesAutoresizingMaskIntoConstraints = false
        return textField
    }()
    
    private let confirmPasswordTextField: UITextField = {
        let textField = UITextField()
        textField.placeholder = "Confirm New Password"
        textField.borderStyle = .roundedRect
        textField.isSecureTextEntry = true
        textField.textContentType = .newPassword
        textField.clearButtonMode = .whileEditing
        textField.font = AppTheme.font(.body)
        textField.adjustsFontForContentSizeCategory = true
        textField.translatesAutoresizingMaskIntoConstraints = false
        return textField
    }()
    
    private let passwordRequirementsLabel: UILabel = {
        let label = UILabel()
        label.text = "Password must be at least 8 characters with uppercase, lowercase, and numbers."
        label.font = .preferredFont(forTextStyle: .caption1)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = .secondaryLabel
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private let resetPasswordButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle("Reset Password", for: .normal)
        button.backgroundColor = AppTheme.primary
        button.setTitleColor(AppTheme.primaryContrast, for: .normal)
        button.layer.cornerRadius = 8
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()
    
    private let cancelButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle("Cancel", for: .normal)
        button.setTitleColor(AppTheme.primary, for: .normal)
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()
    
    private let activityIndicator: UIActivityIndicatorView = {
        let indicator = UIActivityIndicatorView(style: .large)
        indicator.translatesAutoresizingMaskIntoConstraints = false
        indicator.hidesWhenStopped = true
        return indicator
    }()
    
    // MARK: - Properties
    private var currentEmail: String?
    private let secretCover = SecretScreenCover()

    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupActions()
        setupKeyboardHandling()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        secretCover.start(on: self)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        secretCover.stop()
    }

    deinit {
        secretCover.stop()
    }
    
    // MARK: - UI Setup
    private func setupUI() {
        view.backgroundColor = .systemBackground
        
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        contentView.translatesAutoresizingMaskIntoConstraints = false
        securityQuestionContainerView.translatesAutoresizingMaskIntoConstraints = false
        
        view.addSubview(scrollView)
        scrollView.addSubview(contentView)
        
        contentView.addSubview(titleLabel)
        contentView.addSubview(instructionLabel)
        contentView.addSubview(emailTextField)
        contentView.addSubview(emailErrorLabel)
        contentView.addSubview(checkEmailButton)
        contentView.addSubview(securityQuestionContainerView)
        contentView.addSubview(cancelButton)
        view.addSubview(activityIndicator)
        
        // Security question container
        securityQuestionContainerView.addSubview(securityQuestionLabel)
        securityQuestionContainerView.addSubview(securityAnswerTextField)
        securityQuestionContainerView.addSubview(newPasswordTextField)
        securityQuestionContainerView.addSubview(confirmPasswordTextField)
        securityQuestionContainerView.addSubview(passwordRequirementsLabel)
        securityQuestionContainerView.addSubview(resetErrorLabel)
        securityQuestionContainerView.addSubview(resetPasswordButton)
        
        // Initially hide security question section
        securityQuestionContainerView.isHidden = true
        
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            
            contentView.topAnchor.constraint(equalTo: scrollView.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.widthAnchor),
            
            titleLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 40),
            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 40),
            titleLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -40),
            
            instructionLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 16),
            instructionLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 40),
            instructionLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -40),
            
            emailTextField.topAnchor.constraint(equalTo: instructionLabel.bottomAnchor, constant: 32),
            emailTextField.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 40),
            emailTextField.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -40),
            emailTextField.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),

            emailErrorLabel.topAnchor.constraint(equalTo: emailTextField.bottomAnchor, constant: 8),
            emailErrorLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 40),
            emailErrorLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -40),

            checkEmailButton.topAnchor.constraint(equalTo: emailErrorLabel.bottomAnchor, constant: 16),
            checkEmailButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 40),
            checkEmailButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -40),
            checkEmailButton.heightAnchor.constraint(equalToConstant: 50),
            
            // Security question container
            securityQuestionContainerView.topAnchor.constraint(equalTo: checkEmailButton.bottomAnchor, constant: 32),
            securityQuestionContainerView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 40),
            securityQuestionContainerView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -40),
            
            securityQuestionLabel.topAnchor.constraint(equalTo: securityQuestionContainerView.topAnchor),
            securityQuestionLabel.leadingAnchor.constraint(equalTo: securityQuestionContainerView.leadingAnchor),
            securityQuestionLabel.trailingAnchor.constraint(equalTo: securityQuestionContainerView.trailingAnchor),
            
            securityAnswerTextField.topAnchor.constraint(equalTo: securityQuestionLabel.bottomAnchor, constant: 16),
            securityAnswerTextField.leadingAnchor.constraint(equalTo: securityQuestionContainerView.leadingAnchor),
            securityAnswerTextField.trailingAnchor.constraint(equalTo: securityQuestionContainerView.trailingAnchor),
            securityAnswerTextField.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
            
            newPasswordTextField.topAnchor.constraint(equalTo: securityAnswerTextField.bottomAnchor, constant: 16),
            newPasswordTextField.leadingAnchor.constraint(equalTo: securityQuestionContainerView.leadingAnchor),
            newPasswordTextField.trailingAnchor.constraint(equalTo: securityQuestionContainerView.trailingAnchor),
            newPasswordTextField.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
            
            confirmPasswordTextField.topAnchor.constraint(equalTo: newPasswordTextField.bottomAnchor, constant: 16),
            confirmPasswordTextField.leadingAnchor.constraint(equalTo: securityQuestionContainerView.leadingAnchor),
            confirmPasswordTextField.trailingAnchor.constraint(equalTo: securityQuestionContainerView.trailingAnchor),
            confirmPasswordTextField.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
            
            passwordRequirementsLabel.topAnchor.constraint(equalTo: confirmPasswordTextField.bottomAnchor, constant: 8),
            passwordRequirementsLabel.leadingAnchor.constraint(equalTo: securityQuestionContainerView.leadingAnchor),
            passwordRequirementsLabel.trailingAnchor.constraint(equalTo: securityQuestionContainerView.trailingAnchor),

            resetErrorLabel.topAnchor.constraint(equalTo: passwordRequirementsLabel.bottomAnchor, constant: 8),
            resetErrorLabel.leadingAnchor.constraint(equalTo: securityQuestionContainerView.leadingAnchor),
            resetErrorLabel.trailingAnchor.constraint(equalTo: securityQuestionContainerView.trailingAnchor),

            resetPasswordButton.topAnchor.constraint(equalTo: resetErrorLabel.bottomAnchor, constant: 16),
            resetPasswordButton.leadingAnchor.constraint(equalTo: securityQuestionContainerView.leadingAnchor),
            resetPasswordButton.trailingAnchor.constraint(equalTo: securityQuestionContainerView.trailingAnchor),
            resetPasswordButton.heightAnchor.constraint(equalToConstant: 50),
            resetPasswordButton.bottomAnchor.constraint(equalTo: securityQuestionContainerView.bottomAnchor),
            
            cancelButton.topAnchor.constraint(equalTo: securityQuestionContainerView.bottomAnchor, constant: 24),
            cancelButton.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            cancelButton.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -40),
            
            activityIndicator.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            activityIndicator.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }
    
    private func setupActions() {
        checkEmailButton.addTarget(self, action: #selector(checkEmailTapped), for: .touchUpInside)
        resetPasswordButton.addTarget(self, action: #selector(resetPasswordTapped), for: .touchUpInside)
        cancelButton.addTarget(self, action: #selector(cancelTapped), for: .touchUpInside)
    }
    
    private func setupKeyboardHandling() {
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tapGesture.cancelsTouchesInView = false
        view.addGestureRecognizer(tapGesture)
    }
    
    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }
    
    // MARK: - Actions
    @objc private func checkEmailTapped() {
        guard let email = emailTextField.text, !email.isEmpty else {
            showFieldError(emailErrorLabel, "Enter an email address.")
            return
        }
        emailErrorLabel.isHidden = true
        
        switch SessionOpening.live.recovery(for: email) {
        case .locked(let notice):
            showAlert(title: notice.title, message: notice.message)
        case .waiting(let notice):
            showAlert(title: notice.title, message: notice.message)
        case .question(let question):
            currentEmail = email
            securityQuestionLabel.text = question
            UIView.animate(withDuration: 0.3) {
                self.securityQuestionContainerView.isHidden = false
                self.checkEmailButton.isEnabled = false
                self.checkEmailButton.alpha = 0.5
                self.emailTextField.isEnabled = false
            }
        case .unavailable(let notice):
            showAlert(title: notice.title, message: notice.message)
        }
    }
    
    @objc private func resetPasswordTapped() {
        guard let email = currentEmail else { return }
        
        guard let answer = securityAnswerTextField.text, !answer.isEmpty else {
            showFieldError(resetErrorLabel, "Enter the security answer.")
            return
        }

        guard let newPassword = newPasswordTextField.text, !newPassword.isEmpty else {
            showFieldError(resetErrorLabel, "Enter a new password.")
            return
        }

        guard let confirmPassword = confirmPasswordTextField.text, !confirmPassword.isEmpty else {
            showFieldError(resetErrorLabel, "Confirm the new password.")
            return
        }

        guard newPassword == confirmPassword else {
            showFieldError(resetErrorLabel, "Passwords do not match.")
            return
        }
        resetErrorLabel.isHidden = true

        activityIndicator.startAnimating()
        
        Task { [weak self] in
            let result = await SessionOpening.live.reset(
                email: email,
                newPassword: newPassword,
                securityAnswer: answer
            )
            
            await MainActor.run {
                guard let self else { return }
                self.activityIndicator.stopAnimating()
                
                if result.success {
                    let alert = UIAlertController(
                        title: result.title,
                        message: result.message,
                        preferredStyle: .alert
                    )
                    alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
                        self.dismiss(animated: true)
                    })
                    self.present(alert, animated: true)
                } else {
                    self.showAlert(title: result.title, message: result.message)
                }
            }
        }
    }
    
    @objc private func cancelTapped() {
        dismiss(animated: true)
    }
    
    private func showFieldError(_ label: UILabel, _ message: String) {
        label.text = message
        label.isHidden = false
    }

    private func showAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}
