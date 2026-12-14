import AppKit
import SwiftUI

/// The maintainer's Publish button, as ClipEdge draws it: bright pink when a release is on offer,
/// quiet grey otherwise, filling left to right while a release is prepared or published.
final class PublishNSButton: NSButton {
  static let shortcut = "⇧⌘P"
  static let spokenShortcut = "Shift-Command-P"
  static let labelFont = NSFont.systemFont(ofSize: 13, weight: .medium)
  static let height: CGFloat = 22
  static let sidePadding: CGFloat = 6
  static let radius: CGFloat = 6

  var onPress: (() -> Void)?
  private(set) var name = ""
  private(set) var isBright = false
  private(set) var progress: Double?
  private var isHovered = false
  private var announcedPercent: Int?

  init() {
    super.init(frame: .zero)
    title = ""
    isBordered = false
    setButtonType(.momentaryChange)
    keyEquivalent = "p"
    keyEquivalentModifierMask = [.command, .shift]
    target = self
    action = #selector(pressed)
    isHidden = true
    isEnabled = false
  }
  required init?(coder: NSCoder) { fatalError("Use init()") }

  /// The title without the shortcut the release kit appends: the shortcut is a tip, never painted.
  static func name(of title: String) -> String {
    title.hasSuffix(" " + shortcut) ? String(title.dropLast(shortcut.count + 1)) : title
  }
  static func width(of name: String) -> CGFloat {
    ceil((name as NSString).size(withAttributes: [.font: labelFont]).width) + 2 * sidePadding
  }
  /// The widest the button ever gets, so the corner can reserve it and nothing moves when the title changes.
  static let widestWidth: CGFloat = {
    let difference = PublishDifference(
      latestVersion: "0", detail: "", nextVersion: PublishDifference.longestVersion)
    let candidate = PublishCandidate(
      id: "", version: "0", fingerprint: "", archiveSHA256: "", changes: "", previousVersion: "")
    let shown: [PublishState] = [
      .checking, .unknown(""), .rebuildRequired(""), .rebuildable(""), .rebuilding, .different(difference),
      .preparing(difference), .ready(candidate, difference), .reviewing(candidate, difference),
      .publishing(candidate, difference), .verifying(candidate, difference), .failed("", difference),
      .publishFailed("", candidate, difference),
    ]
    return shown.map { width(of: name(of: $0.presentation.title)) }.max() ?? 0
  }()

  func apply(_ presentation: PublishPresentation) {
    let shown = Self.name(of: presentation.title)
    if shown != name {
      name = shown
      invalidateIntrinsicContentSize()
    }
    let help = presentation.help.isEmpty ? Self.shortcut : presentation.help + " (\(Self.shortcut))"
    toolTip = help
    setAccessibilityLabel(shown)
    setAccessibilityHelp(presentation.help + " " + Self.spokenShortcut)
    setAccessibilityValue(presentation.percent.map { "\($0) percent" })
    if presentation.percent != announcedPercent {
      announcedPercent = presentation.percent
      if presentation.percent != nil { NSAccessibility.post(element: self, notification: .valueChanged) }
    }
    isEnabled = presentation.isVisible && presentation.isEnabled
    isHidden = !presentation.isVisible
    isBright = presentation.emphasis == .bright
    progress = presentation.percent == nil ? nil : min(max(presentation.progress ?? 0, 0), 1)
    needsDisplay = true
  }

  override var intrinsicContentSize: NSSize { NSSize(width: Self.width(of: name), height: Self.height) }
  override var isFlipped: Bool { true }

  override func draw(_ dirtyRect: NSRect) {
    let shape = NSBezierPath(roundedRect: bounds, xRadius: Self.radius, yRadius: Self.radius)
    let pressed = isHighlighted && isEnabled, hovered = isHovered && isEnabled
    var ink = NSColor.white
    if isBright {
      let red: CGFloat = pressed ? 0.70 : (hovered ? 0.94 : 0.84)
      func pink(_ alpha: CGFloat) -> NSColor { NSColor(srgbRed: red, green: 0.05, blue: 0.40, alpha: alpha) }
      if let progress {
        pink(0.55).setFill()
        shape.fill()
        NSGraphicsContext.saveGraphicsState()
        shape.addClip()
        pink(1).setFill()
        NSRect(x: 0, y: 0, width: bounds.width * progress, height: bounds.height).fill(using: .sourceOver)
        NSGraphicsContext.restoreGraphicsState()
      } else {
        pink(isEnabled ? 1 : 0.55).setFill()
        shape.fill()
      }
    } else {
      let dark = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
      let ground = (dark ? 0.12 : 0.07) + (pressed ? 0.10 : (hovered ? 0.05 : 0))
      SettingsPalette.inkColor.withAlphaComponent(ground).setFill()
      shape.fill()
      ink = SettingsPalette.inkColor.withAlphaComponent(isEnabled ? 1 : 0.55)
    }
    let attributes: [NSAttributedString.Key: Any] = [.font: Self.labelFont, .foregroundColor: ink]
    let size = (name as NSString).size(withAttributes: attributes)
    (name as NSString).draw(
      at: NSPoint(x: round((bounds.width - size.width) / 2), y: round((bounds.height - size.height) / 2)),
      withAttributes: attributes)
  }

  override var focusRingMaskBounds: NSRect { bounds }
  override func drawFocusRingMask() {
    NSBezierPath(roundedRect: bounds, xRadius: Self.radius, yRadius: Self.radius).fill()
  }
  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    trackingAreas.forEach(removeTrackingArea)
    addTrackingArea(
      NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeInActiveApp], owner: self))
  }
  override func mouseEntered(with event: NSEvent) {
    isHovered = true
    needsDisplay = true
  }
  override func mouseExited(with event: NSEvent) {
    isHovered = false
    needsDisplay = true
  }
  override func resetCursorRects() {
    if isEnabled { addCursorRect(bounds, cursor: .pointingHand) }
  }
  @objc private func pressed() { onPress?() }
}

struct PublishButton: NSViewRepresentable {
  let presentation: PublishPresentation
  let action: () -> Void
  func makeNSView(context: Context) -> PublishNSButton { PublishNSButton() }
  func updateNSView(_ button: PublishNSButton, context: Context) {
    button.onPress = action
    button.apply(presentation)
    button.window?.invalidateCursorRects(for: button)
  }
  func sizeThatFits(_ proposal: ProposedViewSize, nsView: PublishNSButton, context: Context) -> CGSize? {
    nsView.intrinsicContentSize
  }
}

/// The window's top-right corner: Publish alone, in a slot as wide as its widest title.
struct PublishCorner: View {
  @ObservedObject var release: ReleaseSettings
  var body: some View {
    PublishButton(presentation: release.publishPresentation) {
      release.publisher.performAction(presenting: NSApp.keyWindow)
    }
    .frame(width: PublishNSButton.widestWidth, height: PublishNSButton.height, alignment: .trailing)
  }
}
