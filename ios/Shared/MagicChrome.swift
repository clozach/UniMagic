import SwiftUI

struct FourPointStar: Shape {
    func path(in rect: CGRect) -> Path { Path(Sparkle.path(in: rect)) }
}

struct Crescent: Shape {
    func path(in rect: CGRect) -> Path {
        Path(ellipseIn: rect).subtracting(Path(ellipseIn: rect.offsetBy(dx: rect.width * 0.3, dy: -rect.height * 0.1).insetBy(dx: rect.width * 0.06, dy: rect.height * 0.06)))
    }
}

struct PebbleButtonStyle: ButtonStyle {
    enum Form { case round, rounded }
    var form = Form.round
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: form == .round ? 20 : 19, style: form == .round ? .circular : .continuous)
        let lifted = enabled && !configuration.isPressed
        return configuration.label.foregroundStyle(Color.earthInk)
            .background(shape.fill(LinearGradient(colors: [Color.earthPebble, Color.earthPaperRaised], startPoint: .top, endPoint: .bottom))
                .shadow(color: Color.black.opacity(lifted ? 0.14 : 0), radius: 3, y: 1.5))
            .overlay(shape.strokeBorder(Color.earthInk.opacity(0.16), lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.93 : 1).opacity(enabled ? 1 : 0.45)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct QuietIconStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.foregroundStyle(Color.earthInkMuted).opacity(!enabled ? 0.3 : configuration.isPressed ? 0.45 : 1)
    }
}

struct PebbleIcon: View {
    let symbol: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 16, weight: .semibold)).frame(width: 40, height: 40)
        }.buttonStyle(PebbleButtonStyle()).frame(width: 44, height: 44)
    }
}

struct MagicTools: View {
    @ObservedObject var model: PickerModel
    let wordmark: Bool
    var toggleTuners: (() -> Void)?
    var toggleHeaders: (() -> Void)?
    var addToCollection: (() -> Void)?
    var legacyHelp = false
    var body: some View {
        HStack(spacing: 0) {
            PebbleIcon(symbol: model.settings && toggleHeaders != nil ? "square.grid.2x2" : "list.bullet.rectangle") {
                NotificationCenter.default.post(name: .pickerFocusEnded, object: model)
                if let toggleHeaders { toggleHeaders() } else { model.settings = true }
            }
                .accessibilityLabel(model.settings && toggleHeaders != nil ? "Show glyphs" : "Show category headers").accessibilityIdentifier("category-settings")
            if model.canReturnFromContext {
                PebbleIcon(symbol: "arrow.uturn.backward") { model.returnFromContext() }
                    .accessibilityLabel("Back to previous view").accessibilityIdentifier("app-context-back")
            } else {
                Color.clear.frame(width: 44, height: 44).accessibilityHidden(true)
            }
            Spacer(minLength: 0)
            if wordmark {
                Wordmark()
                Spacer(minLength: 0)
            }
            if let toggleTuners {
                PebbleIcon(symbol: "dial.medium", action: toggleTuners)
                    .accessibilityLabel("History line tuners").accessibilityIdentifier("history-line-tuners")
            } else if wordmark {
                Color.clear.frame(width: 44, height: 44).accessibilityHidden(true)
            }
            if let addToCollection {
                PebbleIcon(symbol: "rectangle.stack.badge.plus", action: addToCollection)
                    .accessibilityLabel("Add to collection").accessibilityIdentifier("add-to-collection")
            } else if legacyHelp {
                PebbleIcon(symbol: "questionmark") { model.help = true }.accessibilityLabel("Help")
            }
        }.frame(height: 48)
    }
}

struct Wordmark: View {
    var body: some View {
        HStack(alignment: .center, spacing: 6) {
            Crescent().fill(Color.earthMarigold).frame(width: 13, height: 13).rotationEffect(.degrees(-24)).offset(y: -5)
            Text("UniMagic").font(.custom("Cochin-BoldItalic", size: 28, relativeTo: .title2)).lineLimit(1).fixedSize()
                .foregroundStyle(LinearGradient(colors: [.earthInk, .earthAccent, .earthEmber], startPoint: .leading, endPoint: .trailing))
            ZStack {
                FourPointStar().fill(Color.earthCoral).frame(width: 13, height: 13).offset(y: -6)
                FourPointStar().fill(Color.earthPowder).frame(width: 7, height: 7).offset(x: 10, y: 5)
            }.frame(width: 13, height: 13)
        }.accessibilityElement(children: .ignore).accessibilityLabel("UniMagic").accessibilityAddTraits(.isHeader).accessibilityIdentifier("app-title")
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

struct TesseraStrip: View {
    var body: some View {
        Canvas { context, size in
            let colors: [Color] = [.earthCoral, .earthPowder, .earthMoss, .earthMarigold, .earthRose]
            var x: CGFloat = 0, index = 0
            while x < size.width {
                let width = CGFloat(9 + (index * 7 + index / 3 * 5) % 12), lift = CGFloat((index * 5) % 3) * 0.5
                let tile = CGRect(x: x, y: lift, width: min(width, size.width - x), height: size.height - 1)
                context.fill(Path(roundedRect: tile, cornerRadius: 1.6), with: .color(colors[(index * 3 + index / 4) % colors.count].opacity(0.92 - Double(index % 4) * 0.08)))
                x += width + 2; index += 1
            }
        }.frame(height: 6).accessibilityHidden(true)
    }
}

struct MagicBackdrop: View {
    var body: some View {
        LinearGradient(stops: EarthPalette.backdrop.map { .init(color: Color(uiColor: $0.color), location: $0.at) }, startPoint: .top, endPoint: .bottom)
    }
}

struct MagicStage: View {
    @ObservedObject var model: PickerModel
    let compact: Bool
    var body: some View {
        let layout = compact ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            Text(model.message).font(.caption).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: compact ? .center : .leading)
                .accessibilityIdentifier("glyph-status")
            if !compact { Color.clear.frame(width: HatChooser.Metrics.regular.hat.width + 8, height: 1).accessibilityHidden(true) }
            Group {
                if model.shouldUndoCollectionFirst {
                    Button { model.undoCollectionEdit() } label: {
                        Image(systemName: "arrow.uturn.backward").frame(width: 44, height: 44)
                    }.buttonStyle(PebbleButtonStyle()).accessibilityLabel("Undo collection edit")
                } else if model.canUndo { undoButton } else { undoButton.hidden() }
            }.frame(maxWidth: .infinity, minHeight: 44, alignment: compact ? .center : .trailing)
        }.padding(.horizontal, 12).frame(height: compact ? nil : HatChooser.Metrics.regular.hat.height + 4)
    }
    private var undoButton: some View {
        Button { model.undo() } label: {
            Text("Undo learning").font(.footnote.weight(.semibold)).multilineTextAlignment(.center)
                .padding(.horizontal, 12).frame(minHeight: 38)
        }.buttonStyle(PebbleButtonStyle(form: .rounded)).disabled(!model.canUndo)
    }
}
