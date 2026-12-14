import SwiftUI

/// Zero is the persistent "All" setting, including rows added in the future.
struct HistoryLineLimits: Equatable {
    var recents = 0
    var frequency = 0

    func rows(for category: BrowseCategory, available: Int) -> Int {
        guard case .utility(let utility) = category.source else { return available }
        let limit = utility == .recents ? recents : frequency
        return limit > 0 ? min(available, limit) : available
    }
}

struct HistoryLineTuners: View {
    @Binding var recents: Int
    @Binding var frequency: Int
    @ObservedObject var model: PickerModel
    let columns: Int
    let keyboard: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            field("Recents", id: "utility:recents", value: $recents)
            field("by Frequency of Use", id: "utility:frequent", value: $frequency)
        }
        .padding(.horizontal, 12).padding(.bottom, 4)
    }

    private func field(_ label: String, id: String, value: Binding<Int>) -> some View {
        let count = model.sections.first { $0.id == id }?.displayCount ?? 0
        let available = max(1, (count + columns - 1) / columns)
        return HistoryLineField(label: label, value: value, available: available, keyboard: keyboard)
    }
}

private struct HistoryLineField: View {
    let label: String
    @Binding var value: Int
    let available: Int
    let keyboard: Bool
    @State private var origin: (value: Int, top: Int)?
    @State private var entry = ""
    @State private var selection: TextSelection?
    @FocusState private var editing: Bool

    private var display: String { value == 0 ? "All" : String(value) }
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundStyle(Color.earthInkMuted)
            HStack(spacing: 0) {
                Image(systemName: "dial.medium")
                    .frame(width: 44, height: 40).contentShape(Rectangle())
                    .accessibilityHidden(true)
                    .gesture(DragGesture(minimumDistance: 1)
                        .onChanged { drag in
                            let top = max(value, available) + 1
                            let anchor = origin ?? (value: value == 0 ? top : value, top: top)
                            origin = anchor
                            let position = min(anchor.top, max(1, anchor.value + Int(drag.translation.width.rounded())))
                            value = position == anchor.top ? 0 : position
                        }
                        .onEnded { _ in origin = nil })
                Divider().frame(height: 19)
                if keyboard {
                    Menu {
                        Button("One line") { value = 1 }
                        Button("One more line") { if value > 0 { value = value >= available ? 0 : value + 1 } }
                        Button("One fewer line") { value = max(1, value == 0 ? available : value - 1) }
                        Button("All") { value = 0 }
                    } label: { Text(display).frame(maxWidth: .infinity, minHeight: 40) }
                    .accessibilityLabel(label + " lines").accessibilityValue(display)
                } else {
                    TextField("All", text: $entry, selection: $selection)
                        .multilineTextAlignment(.center).focused($editing)
                        .autocorrectionDisabled().textInputAutocapitalization(.never)
                        .submitLabel(.done).onSubmit { editing = false }
                        .onAppear { entry = display }
                        .onChange(of: value) { _, _ in entry = display }
                        .onChange(of: editing) { _, focused in
                            if focused { selection = TextSelection(range: entry.startIndex..<entry.endIndex) }
                            else { commit() }
                        }
                        .onKeyPress(keys: [.upArrow, .downArrow]) { key in
                            let amount = key.modifiers.contains(.shift) ? 10 : 1
                            let starting = Int(entry) ?? max(1, available)
                            let next = key.key == .upArrow ? starting + amount : starting - amount
                            entry = String(max(1, min(Int(Int32.max), next)))
                            commit()
                            selection = TextSelection(range: entry.startIndex..<entry.endIndex)
                            return .handled
                        }
                        .onKeyPress(.escape) { entry = display; editing = false; return .handled }
                        .accessibilityLabel(label + " lines")
                        .accessibilityIdentifier("history-lines-" + label)
                }
            }
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.earthInkMuted.opacity(0.3)))
            .font(.callout.monospacedDigit())
        }
        .frame(maxWidth: .infinity)
    }

    private func commit() {
        let raw = entry.trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.isEmpty || raw.lowercased() == "all" { value = 0 }
        else if let number = Int(raw), number > 0 {
            value = min(number, Int(Int32.max))
        }
        entry = display
    }
}
