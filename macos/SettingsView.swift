import AppKit
import SwiftUI

struct SettingsView: View {
  static let size = CGSize(width: 650, height: 600)
  @ObservedObject var model: SettingsModel
  /// The height of the window's title bar, which the header row fills, and where its close button ends.
  var barHeight: CGFloat = 52
  var barLeading: CGFloat = SettingsMetric.separate
  let dismiss: () -> Void
  @State private var filter = ""
  @State private var selectedTab =
    ProcessInfo.processInfo.environment["UNIMAGIC_CAPTURE_SETTINGS_CATEGORIES"] == "1"
    ? "categories" : "general"
  @FocusState private var searching: Bool
  @Environment(\.colorScheme) private var scheme

  var body: some View {
    VStack(spacing: 0) {
      header.frame(height: barHeight)
      Group {
        if selectedTab == "categories" { categories } else { general }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
      .padding(.horizontal, SettingsMetric.separate).padding(.top, SettingsMetric.attached)
      footer
    }
    .frame(width: Self.size.width, height: Self.size.height)
    .background(SettingsPalette.paper)
    .background(keys)
    .ignoresSafeArea()
    .onAppear { if selectedTab == "categories" { searching = true } }
  }

  // MARK: Header: the app at the left, the tabs in the middle, Publish alone in the corner.
  private var header: some View {
    ZStack {
      SegmentedChoice(
        options: [
          .init(
            value: "categories", title: "Categories", key: "1", modifiers: .command,
            help: "Choose which categories the picker shows"),
          .init(
            value: "general", title: "General", key: "2", modifiers: .command,
            help: "Updates, iPhone signing and shortcuts"),
        ], selection: selectedTab, segmentWidth: 104, height: 28
      ) {
        selectedTab = $0
        if $0 == "categories" { DispatchQueue.main.async { searching = true } }
      }
      HStack(spacing: 6) {
        Image(nsImage: NSApp.applicationIconImage).resizable().interpolation(.high)
          .frame(width: 24, height: 24).clipShape(RoundedRectangle(cornerRadius: 5.5, style: .continuous))
          .overlay(
            RoundedRectangle(cornerRadius: 5.5, style: .continuous).strokeBorder(SettingsPalette.hairline(scheme))
          )
          .accessibilityHidden(true)
        Text("UniMagic").font(.system(size: 13, weight: .semibold)).foregroundStyle(SettingsPalette.ink)
        Text("Settings").font(.system(size: 13)).foregroundStyle(SettingsPalette.muted)
        Spacer()
        PublishCorner(release: model.release)
      }
      .padding(.leading, barLeading).padding(.trailing, SettingsMetric.separate)
    }
  }

  // MARK: Categories
  private var shown: [Category] {
    model.categories.filter { filter.isEmpty || $0.title.localizedCaseInsensitiveContains(filter) }
  }
  private var categories: some View {
    VStack(spacing: 0) {
      HStack(spacing: SettingsMetric.related) {
        Image(systemName: "magnifyingglass").font(.system(size: 12)).foregroundStyle(SettingsPalette.muted)
        TextField("Find a category", text: $filter).textFieldStyle(.plain).font(.system(size: 13))
          .foregroundStyle(SettingsPalette.ink).tint(SettingsPalette.accent).focused($searching)
          .help("Find a category (⌘F)")
        Text("\(model.categories.filter(\.enabled).count) of \(model.categories.count) on")
          .font(.system(size: 11).monospacedDigit()).foregroundStyle(SettingsPalette.muted)
          .opacity(model.categories.isEmpty ? 0 : 1)
      }
      .padding(.horizontal, SettingsMetric.inset).frame(height: 36)
      SettingsHairline()
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 0) {
          ForEach(shown) { category in
            Toggle(
              isOn: Binding(get: { category.enabled }, set: { _ in model.toggle(category) })
            ) { Text(category.title) }.toggleStyle(CategoryRowStyle())
          }
        }.padding(.vertical, SettingsMetric.attached)
      }
      .overlay {
        if shown.isEmpty && !model.categories.isEmpty {
          Text("No category has that name").font(.system(size: 13)).foregroundStyle(SettingsPalette.muted)
        }
      }
    }
    .background(SettingsPalette.group(scheme), in: RoundedRectangle(cornerRadius: SettingsMetric.groupRadius))
    .clipShape(RoundedRectangle(cornerRadius: SettingsMetric.groupRadius))
  }
  private func shortcut(_ keys: String, _ name: String) -> some View {
    HStack(spacing: 6) {
      KeyCap(keys: keys)
      Text(name).font(.system(size: 13)).foregroundStyle(SettingsPalette.ink)
    }.accessibilityElement(children: .combine)
  }

  // MARK: General
  private var general: some View {
    // No scroll view here: one under a full-height window reaches up behind the header and takes its clicks.
    VStack(alignment: .leading, spacing: SettingsMetric.separate) {
      ReleaseSettingsView(release: model.release)
      PhoneSigningSettingsView(service: model.phoneSigning)
      SettingsGroup(title: "Shortcuts") {
        SettingsRow {
          shortcut("⌃⌘Space", "Open picker")
          Spacer(minLength: SettingsMetric.related)
          shortcut("↩", "Insert glyph")
          Spacer(minLength: SettingsMetric.related)
          shortcut("⌘K", "Glyph actions").help("Copying, details and skin tones")
        }
        SettingsHairline()
        LoginItemRow(item: model.loginItem)
      }
    }
  }

  // MARK: Footer
  private var footer: some View {
    HStack(alignment: .firstTextBaseline, spacing: SettingsMetric.related) {
      if model.message.isEmpty {
        Label("~/Library/Application Support/UniMagic/Library", systemImage: "folder")
          .labelStyle(.titleAndIcon).textSelection(.enabled).help("Mac library")
          .accessibilityLabel("Mac library: ~/Library/Application Support/UniMagic/Library")
      } else {
        Text(model.message).foregroundStyle(SettingsPalette.alert).lineLimit(2).help(model.message)
      }
      Spacer()
      Text(version).font(.system(size: 11, design: .monospaced))
    }
    .font(.system(size: 11)).foregroundStyle(SettingsPalette.muted)
    .padding(.horizontal, SettingsMetric.separate + SettingsMetric.inset)
    .frame(height: 40)
  }

  // MARK: Keys that belong to the window: Esc and ⌘W close it, ⌘F finds a category.
  private var keys: some View {
    ZStack {
      Button("Close") { if searching && !filter.isEmpty { filter = "" } else { dismiss() } }
        .keyboardShortcut(.cancelAction)
      Button("Close window") { dismiss() }.keyboardShortcut("w", modifiers: .command)
      Button("Find a category") {
        selectedTab = "categories"
        DispatchQueue.main.async { searching = true }
      }.keyboardShortcut("f", modifiers: .command)
    }.opacity(0).focusable(false).allowsHitTesting(false).accessibilityHidden(true)
  }

  private var version: String {
    let info = Bundle.main.infoDictionary ?? [:]
    return
      "v\(info["CFBundleShortVersionString"] as? String ?? "?") (\(info["CFBundleVersion"] as? String ?? "?"))"
  }
}

/// One category: a check box, the category's name, and the whole row to click.
struct CategoryRowStyle: ToggleStyle {
  func makeBody(configuration: Configuration) -> some View { Row(configuration: configuration) }
  private struct Row: View {
    let configuration: Configuration
    @Environment(\.colorScheme) private var scheme
    @State private var hovered = false
    var body: some View {
      Button {
        configuration.isOn.toggle()
      } label: {
        HStack(spacing: SettingsMetric.related) {
          ZStack {
            RoundedRectangle(cornerRadius: 4)
              .fill(configuration.isOn ? SettingsPalette.accent : Color.clear)
            RoundedRectangle(cornerRadius: 4)
              .strokeBorder(SettingsPalette.ink.opacity(configuration.isOn ? 0 : 0.35), lineWidth: 1)
            Image(systemName: "checkmark").font(.system(size: 9, weight: .bold))
              .foregroundStyle(SettingsPalette.onAccent).opacity(configuration.isOn ? 1 : 0)
          }.frame(width: 14, height: 14)
          configuration.label.font(.system(size: 13))
            .foregroundStyle(configuration.isOn ? SettingsPalette.ink : SettingsPalette.muted)
          Spacer(minLength: 0)
        }
        .padding(.horizontal, SettingsMetric.related).frame(height: 26)
        .background(
          SettingsPalette.ink.opacity(hovered ? (scheme == .dark ? 0.08 : 0.05) : 0),
          in: RoundedRectangle(cornerRadius: SettingsMetric.controlRadius)
        )
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain).onHover { hovered = $0 }.pointerStyle(.link)
      .modifier(FocusRing(radius: SettingsMetric.controlRadius - 2))
      .padding(.horizontal, SettingsMetric.attached)
      .accessibilityAddTraits(configuration.isOn ? .isSelected : [])
      .accessibilityValue(configuration.isOn ? "on" : "off")
    }
  }
}
