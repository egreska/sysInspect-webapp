//
//  SecretScreenCover.swift
//  Systems Inspector
//

import UIKit

/// Hides the window while a screen that shows the Security Answer is visible and the app is inactive.
final class SecretScreenCover {
    private weak var host: UIViewController?
    private var cover: UIView?
    private var resignObserver: NSObjectProtocol?
    private var activeObserver: NSObjectProtocol?

    func start(on host: UIViewController) {
        stop()
        self.host = host
        resignObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.willResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.show()
        }
        activeObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.hide()
        }
    }

    func stop() {
        hide()
        if let resignObserver {
            NotificationCenter.default.removeObserver(resignObserver)
        }
        if let activeObserver {
            NotificationCenter.default.removeObserver(activeObserver)
        }
        resignObserver = nil
        activeObserver = nil
        host = nil
    }

    private func show() {
        guard cover == nil, let window = host?.view.window else { return }
        let view = UIView(frame: window.bounds)
        view.backgroundColor = .systemBackground
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.isAccessibilityElement = true
        view.accessibilityLabel = "Hidden"
        window.addSubview(view)
        cover = view
    }

    private func hide() {
        cover?.removeFromSuperview()
        cover = nil
    }
}
