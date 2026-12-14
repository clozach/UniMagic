import SwiftUI

struct TransformerKeyboard: View {
    let query: String
    let transform: (Transformer) -> String
    @State private var library = TransformerLibrary()
    @State private var warning: String?
    @State private var feedback: String?

    var body: some View {
        let commands = library.search(query)
        VStack(alignment: .leading, spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(commands) { command in
                        Button {
                            feedback = transform(command)
                            if let feedback { AccessibilityNotification.Announcement(feedback).post() }
                        } label: {
                            VStack(spacing: 2) {
                                Text(command.icon).font(.system(size: 22, weight: .medium, design: .serif))
                                    .foregroundStyle(Color.earthAccent)
                                Text(command.name).font(.subheadline.weight(.semibold)).foregroundStyle(Color.earthInk)
                            }
                            .fixedSize().padding(.horizontal, 12).frame(minHeight: 58)
                            .background(Color.earthPebble, in: RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(command.name).accessibilityHint(command.summary)
                        .accessibilityIdentifier("keyboard-transform-\(command.id)")
                    }
                    if commands.isEmpty { Text("No matching transformers").font(.subheadline) }
                }.padding(.horizontal, 8).frame(minHeight: 58)
            }.modifier(KeyboardScrollEdges())
            ScrollView(.horizontal, showsIndicators: false) {
                Text(feedback ?? warning ?? "Tap to transform selected text")
                    .font(.caption).foregroundStyle(Color.earthInkMuted).fixedSize()
                    .padding(.horizontal, 8)
            }.fixedSize(horizontal: false, vertical: true).padding(.vertical, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .onAppear {
            feedback = nil
            do {
                library = try TransformerLibrary.load(keyboard: true)
                warning = nil
            } catch {
                library = TransformerLibrary()
                warning = "Using defaults · " + error.localizedDescription
            }
        }
        .onChange(of: query) { feedback = nil }
    }
}
