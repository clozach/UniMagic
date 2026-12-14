import AppKit
import SwiftUI

/// UniMagic's earth tones (the iPhone app's paper, ink and clay), in light and dark.
enum SettingsPalette {
  private static func dynamic(_ light: UInt32, _ dark: UInt32) -> NSColor {
    func color(_ hex: UInt32) -> NSColor {
      NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
    return NSColor(name: nil) {
      $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? color(dark) : color(light)
    }
  }
  static let paperColor = dynamic(0xF3EEE5, 0x221C17)
  static let inkColor = dynamic(0x3D2F25, 0xEBDDC8)
  static let mutedColor = dynamic(0x6E5D4F, 0xA8978A)
  static let accentColor = dynamic(0xA65A36, 0xD9946A)
  static let onAccentColor = dynamic(0xFFFFFF, 0x221C17)
  static let alertColor = dynamic(0xA3302A, 0xF08A7E)

  static let paper = Color(nsColor: paperColor)
  static let ink = Color(nsColor: inkColor)
  static let muted = Color(nsColor: mutedColor)
  static let accent = Color(nsColor: accentColor)
  static let onAccent = Color(nsColor: onAccentColor)
  static let alert = Color(nsColor: alertColor)
  /// A group's ground: ink at 5% (light) or 7% (dark) over the paper.
  static func group(_ scheme: ColorScheme) -> Color { ink.opacity(scheme == .dark ? 0.07 : 0.05) }
  static func hairline(_ scheme: ColorScheme) -> Color { ink.opacity(scheme == .dark ? 0.14 : 0.12) }
}

/// Three distances for three relationships (attached, related, separate), on a 4-point grid.
enum SettingsMetric {
  static let attached: CGFloat = 4
  static let related: CGFloat = 8
  static let inset: CGFloat = 12
  static let separate: CGFloat = 16
  static let margin: CGFloat = 20
  static let control: CGFloat = 22
  static let row: CGFloat = 28
  static let groupRadius: CGFloat = 10
  static let controlRadius: CGFloat = 6
}

/// A group: its title outside, 4 pt above a filled box whose rows sit either side of hairlines.
struct SettingsGroup<Rows: View>: View {
  let title: String
  var info: String? = nil
  @ViewBuilder var rows: Rows
  @Environment(\.colorScheme) private var scheme
  var body: some View {
    VStack(alignment: .leading, spacing: SettingsMetric.attached) {
      HStack(spacing: SettingsMetric.attached) {
        Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(SettingsPalette.ink)
        if let info { InfoMark(text: info) }
      }.padding(.leading, SettingsMetric.inset)
      VStack(alignment: .leading, spacing: 0) { rows }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
          SettingsPalette.group(scheme), in: RoundedRectangle(cornerRadius: SettingsMetric.groupRadius))
    }
  }
}

struct SettingsRow<Content: View>: View {
  @ViewBuilder var content: Content
  var body: some View {
    HStack(alignment: .center, spacing: SettingsMetric.related) { content }
      .padding(.horizontal, SettingsMetric.inset).padding(.vertical, SettingsMetric.related)
      .frame(maxWidth: .infinity, minHeight: SettingsMetric.control + 2 * SettingsMetric.related, alignment: .leading)
  }
}

struct SettingsHairline: View {
  @Environment(\.colorScheme) private var scheme
  var body: some View {
    SettingsPalette.hairline(scheme).frame(height: 1).padding(.horizontal, SettingsMetric.inset)
  }
}

/// Detail one layer up: a small ⓘ whose sentence shows on hover and is read out in full.
struct InfoMark: View {
  let text: String
  var body: some View {
    Image(systemName: "info.circle").font(.system(size: 11)).foregroundStyle(SettingsPalette.muted)
      .help(text).accessibilityLabel(text)
  }
}

/// The one Settings button: 22 pt tall, 6 pt corners, 6 pt either side of its words.
struct QuietButtonStyle: ButtonStyle {
  /// Primary: the accent colour with light words, for the one action a group is waiting on.
  var primary = false
  func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration, primary: primary) }
  private struct Face: View {
    let configuration: Configuration
    let primary: Bool
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorScheme) private var scheme
    @State private var hovered = false
    var body: some View {
      let ground =
        (scheme == .dark ? 0.12 : 0.07)
        + (isEnabled ? (configuration.isPressed ? 0.10 : (hovered ? 0.05 : 0)) : 0)
      configuration.label
        .font(.system(size: 13)).lineLimit(1).fixedSize()
        .foregroundStyle(
          primary ? SettingsPalette.onAccent : SettingsPalette.ink.opacity(isEnabled ? 1 : 0.4)
        )
        .padding(.horizontal, SettingsMetric.controlRadius).frame(height: SettingsMetric.control)
        .background(
          primary
            ? SettingsPalette.accent.opacity(configuration.isPressed ? 0.8 : (hovered ? 0.9 : 1))
            : SettingsPalette.ink.opacity(ground),
          in: RoundedRectangle(cornerRadius: SettingsMetric.controlRadius)
        )
        .contentShape(RoundedRectangle(cornerRadius: SettingsMetric.controlRadius))
        .onHover { hovered = $0 }
        .pointerStyle(isEnabled ? .link : .default)
        .modifier(FocusRing(radius: SettingsMetric.controlRadius))
    }
  }
}

/// The keyboard's place, drawn to the control's own corners in the accent colour.
struct FocusRing: ViewModifier {
  let radius: CGFloat
  @FocusState private var focused: Bool
  func body(content: Content) -> some View {
    content.focused($focused).focusEffectDisabled()
      .overlay(
        RoundedRectangle(cornerRadius: radius + 2).strokeBorder(SettingsPalette.accent, lineWidth: 2)
          .padding(-2).opacity(focused ? 1 : 0).allowsHitTesting(false))
  }
}

/// A quiet button whose keyboard shortcut is said in its hover help.
struct ShortcutButton: View {
  let title: String
  let key: KeyEquivalent
  var modifiers: EventModifiers = .command
  let help: String
  let action: () -> Void
  var body: some View {
    Button(title, action: action).buttonStyle(QuietButtonStyle())
      .keyboardShortcut(key, modifiers: modifiers)
      .help("\(help) (\(shortcutText(key, modifiers)))")
  }
}

func shortcutText(_ key: KeyEquivalent, _ modifiers: EventModifiers) -> String {
  var text = ""
  if modifiers.contains(.control) { text += "⌃" }
  if modifiers.contains(.option) { text += "⌥" }
  if modifiers.contains(.shift) { text += "⇧" }
  if modifiers.contains(.command) { text += "⌘" }
  return text + String(key.character).uppercased()
}

/// A key cap: a picture of the keys, in place of a sentence about them.
struct KeyCap: View {
  let keys: String
  @Environment(\.colorScheme) private var scheme
  var body: some View {
    Text(keys).font(.system(size: 11, weight: .medium)).foregroundStyle(SettingsPalette.ink)
      .padding(.horizontal, 5).frame(minWidth: 20, minHeight: 18)
      .background(SettingsPalette.paper, in: RoundedRectangle(cornerRadius: 4))
      .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(SettingsPalette.hairline(scheme)))
  }
}

/// A two-or-more-way choice drawn as one track; no segment is filled until one is chosen.
struct SegmentedChoice<Value: Hashable>: View {
  struct Option {
    let value: Value
    let title: String
    let key: KeyEquivalent
    let modifiers: EventModifiers
    let help: String
  }
  let options: [Option]
  let selection: Value?
  var segmentWidth: CGFloat? = nil
  var height: CGFloat = SettingsMetric.control
  let choose: (Value) -> Void
  @Environment(\.colorScheme) private var scheme
  var body: some View {
    HStack(spacing: 2) {
      ForEach(Array(options.enumerated()), id: \.offset) { _, option in
        Segment(
          option: option, chosen: option.value == selection, width: segmentWidth, height: height - 4
        ) { choose(option.value) }
      }
    }
    .padding(2)
    .background(
      SettingsPalette.ink.opacity(scheme == .dark ? 0.12 : 0.07),
      in: RoundedRectangle(cornerRadius: SettingsMetric.controlRadius + 2))
  }
  private struct Segment: View {
    let option: Option
    let chosen: Bool
    let width: CGFloat?
    let height: CGFloat
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme
    @State private var hovered = false
    var body: some View {
      Button(action: action) {
        Text(option.title).font(.system(size: 13, weight: .semibold)).hidden()
          .overlay(
            Text(option.title).font(.system(size: 13, weight: chosen ? .semibold : .regular))
              .foregroundStyle(chosen ? SettingsPalette.ink : SettingsPalette.muted).fixedSize()
          )
          .lineLimit(1).fixedSize()
          .padding(.horizontal, 10).frame(width: width, height: height)
          .background(
            chosen
              ? (scheme == .dark ? SettingsPalette.ink.opacity(0.2) : SettingsPalette.paper)
              : SettingsPalette.ink.opacity(hovered ? 0.06 : 0),
            in: RoundedRectangle(cornerRadius: SettingsMetric.controlRadius)
          )
          .shadow(color: .black.opacity(chosen ? (scheme == .dark ? 0.35 : 0.10) : 0), radius: 1, y: 0.5)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain).onHover { hovered = $0 }.pointerStyle(.link)
      .modifier(FocusRing(radius: SettingsMetric.controlRadius))
      .keyboardShortcut(option.key, modifiers: option.modifiers)
      .help("\(option.help) (\(shortcutText(option.key, option.modifiers)))")
      .accessibilityAddTraits(chosen ? .isSelected : [])
    }
  }
}
