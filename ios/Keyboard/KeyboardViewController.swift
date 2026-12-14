import UIKit
import SwiftUI

final class KeyboardViewController: UIInputViewController {
    private let model = PickerModel(historyHost: .nativeKeyboard)
    private lazy var keyboardHeight = view.heightAnchor.constraint(equalToConstant: 312)
    override func viewDidLoad() {
        super.viewDidLoad()
        let content = KeyboardRoot(model: model, insert: { [weak self] in self?.textDocumentProxy.insertText($0) }, transform: { [weak self] command in
            guard let self else { return "Keyboard unavailable" }
            return self.replaceSelection(using: command)
        }, delete: { [weak self] in self?.textDocumentProxy.deleteBackward() }, hideKeyboard: { [weak self] in self?.dismissKeyboard() }, globe: { [weak self] button, event in self?.handleInputModeList(from: button, with: event) }, showGlobe: needsInputModeSwitchKey)
        let host = UIHostingController(rootView: content)
        addChild(host)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(host.view)
        keyboardHeight.priority = .init(999)
        keyboardHeight.identifier = "Unimagic.keyboardHeight"
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor), host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor), host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            keyboardHeight
        ])
        host.didMove(toParent: self)
    }
    private func replaceSelection(using command: Transformer) -> String {
        let proxy = textDocumentProxy
        guard let selection = proxy.selectedText, !selection.isEmpty else { return "Select text in your editor first" }
        do {
            let result = try command.apply(to: selection)
            guard !result.isEmpty else { return "Empty result · Selection kept" }
            guard !result.utf8.elementsEqual(selection.utf8) else { return "No change needed" }
            guard let current = proxy.selectedText, current.utf8.elementsEqual(selection.utf8) else {
                return "Selection changed · Try again"
            }
            proxy.insertText(result)
            return "Sent \(command.name) to your editor"
        } catch { return error.localizedDescription }
    }
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        model.refreshConfiguration()
    }
    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        // Reserve one collection row and one complete glyph row above the query keys.
        // Both modes use the same height, so Browse and Search keep their rail in place.
        let height: CGFloat = traitCollection.verticalSizeClass == .compact ? 252 : 312
        if keyboardHeight.constant != height { keyboardHeight.constant = height }
    }
}
