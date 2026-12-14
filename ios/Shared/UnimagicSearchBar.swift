import SwiftUI
import UIKit

struct UnimagicSearchBar: View {
    @ObservedObject var model: PickerModel
    let searchToken: Int
    var filter: Binding<String>?
    private var displayed: Binding<String> { filter ?? $model.query }
    @State private var focused = false
    @Environment(\.openTransformers) private var openTransformers
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "sparkle.magnifyingglass").foregroundStyle(Color.earthAccent).accessibilityHidden(true)
            SearchInput(model: model, text: displayed, searchToken: searchToken, focusChanged: { focused = $0 })
                .frame(maxWidth: .infinity)
            if displayed.wrappedValue.isEmpty {
                Color.clear.frame(width: 40, height: 40).accessibilityHidden(true)
            } else {
                Button { displayed.wrappedValue = "" } label: {
                    Image(systemName: "xmark.circle.fill").frame(width: 40, height: 40)
                }.buttonStyle(QuietIconStyle()).accessibilityLabel("Clear search")
            }
            if let openTransformers, filter == nil {
                Button {
                    NotificationCenter.default.post(name: .pickerFocusEnded, object: model)
                    openTransformers()
                } label: {
                    Image(systemName: "textformat.size").frame(width: 44, height: 44)
                }.buttonStyle(QuietIconStyle()).accessibilityLabel("Transformers").accessibilityIdentifier("transformers-open")
            }
        }.padding(.leading, 14).padding(.trailing, 2).frame(minHeight: 44)
            .background(
                Capsule().fill(LinearGradient(colors: [.earthPebble, .earthPaperRaised], startPoint: .top, endPoint: .bottom))
                    .overlay(Capsule().strokeBorder(focused ? Color.earthAccent.opacity(0.75) : Color.earthInk.opacity(0.14), lineWidth: 1)))
            .padding(.horizontal, 12).padding(.top, 4).padding(.bottom, 8)
    }
}

private struct SearchInput: UIViewRepresentable {
    let model: PickerModel
    @Binding var text: String
    let searchToken: Int
    let focusChanged: (Bool) -> Void

    final class Field: UITextField, UITextFieldDelegate {
        weak var model: PickerModel?
        var synchronizedQuery: String?
        var sendText: (String) -> Void = { _ in }
        var token = 0
        var focusChanged: (Bool) -> Void = { _ in }

        override func didMoveToWindow() { super.didMoveToWindow(); requestFocus() }

        func requestFocus() {
            guard window != nil, let model, model.lastSearchFocusToken != token else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self, window != nil, model.lastSearchFocusToken != token, becomeFirstResponder() else { return }
                model.lastSearchFocusToken = token
            }
        }
        @objc func edited() {
            let value = text ?? ""
            synchronizedQuery = value
            sendText(value)
        }
        @objc func endSearchFocus() { resignFirstResponder() }
        func textFieldDidBeginEditing(_ textField: UITextField) { focusChanged(true) }
        func textFieldDidEndEditing(_ textField: UITextField) { focusChanged(false) }
        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            resignFirstResponder()
            NotificationCenter.default.post(name: .glyphSearchSubmitted, object: nil)
            return false
        }
    }

    func makeUIView(context: Context) -> Field {
        let field = Field()
        field.delegate = field
        field.autocapitalizationType = .none; field.autocorrectionType = .no
        field.returnKeyType = .search
        field.font = .preferredFont(forTextStyle: .body); field.adjustsFontForContentSizeCategory = true
        field.textColor = EarthPalette.ink; field.tintColor = EarthPalette.accent
        field.attributedPlaceholder = NSAttributedString(string: "Search characters", attributes: [.foregroundColor: EarthPalette.inkMuted])
        field.accessibilityIdentifier = "glyph-search"
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.addTarget(field, action: #selector(Field.edited), for: .editingChanged)
        return field
    }
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: Field, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? uiView.intrinsicContentSize.width, height: uiView.intrinsicContentSize.height)
    }
    func updateUIView(_ field: Field, context: Context) {
        if field.model !== model {
            NotificationCenter.default.removeObserver(field, name: .pickerFocusEnded, object: nil)
            field.model = model
            field.synchronizedQuery = nil
            NotificationCenter.default.addObserver(field, selector: #selector(Field.endSearchFocus), name: .pickerFocusEnded, object: model)
        }
        field.sendText = { value in if text != value { text = value } }
        field.token = searchToken; field.focusChanged = focusChanged
        if field.synchronizedQuery != text {
            field.synchronizedQuery = text
            if field.text != text { field.text = text }
        }
        field.requestFocus()
    }
}

enum PickerHost {
    case standaloneApp, keyboard, agentAlerts
    var inserts: Bool { self == .keyboard }
}

extension EnvironmentValues {
    @Entry var openTransformers: (() -> Void)? = nil
}
