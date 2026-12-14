import SwiftUI

struct GlyphPicker: View {
    @ObservedObject var model: PickerModel
    let host: PickerHost
    let destination: (String) -> Void
    let onBrowse: () -> Void
    let showsKeyboardCategories: Bool
    let searchToken: Int
    @State private var tuning = false
    @State private var headerFilter = ""
    private enum AddRequest: Identifiable {
        case chooseDestination, named(String)
        var id: String { switch self { case .chooseDestination: "add"; case .named(let name): "name:" + name } }
        var name: String? { if case .named(let name) = self { return name }; return nil }
    }
    private struct EditingMembers: Identifiable { let id: String }
    @State private var editingMembers: EditingMembers?
    @State private var adding: AddRequest?
    @AppStorage("collection-browse-recent-lines") private var recents = 0
    @AppStorage("collection-browse-frequency-lines") private var frequency = 0
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    init(model: PickerModel, host: PickerHost, showsKeyboardCategories: Bool = true, searchToken: Int = 0, onBrowse: @escaping () -> Void = {}, destination: @escaping (String) -> Void) {
        self.model = model; self.host = host; self.destination = destination; self.onBrowse = onBrowse
        self.showsKeyboardCategories = showsKeyboardCategories; self.searchToken = searchToken
    }
    init(model: PickerModel, keyboard: Bool, showsKeyboardCategories: Bool = true, onBrowse: @escaping () -> Void = {}, destination: @escaping (String) -> Void) {
        self.init(model: model, host: keyboard ? .keyboard : .standaloneApp, showsKeyboardCategories: showsKeyboardCategories, onBrowse: onBrowse, destination: destination)
    }
    var body: some View {
        Group {
            if host == .agentAlerts {
                appLayout(HistoryLineLimits())
                    .background(CategorySwipe { model.cycleCategory(forward: $0); onBrowse() })
                    .sheet(isPresented: $model.settings) { CategorySettingsView(model: model) }
                    .sheet(isPresented: $model.help) { PickerHelp(host: host) }
            } else {
                GeometryReader { geometry in
                    let limits = HistoryLineLimits(recents: recents, frequency: frequency)
                    let controls = HistoryLineTuners(recents: $recents, frequency: $frequency, model: model,
                                                     columns: max(1, Int((geometry.size.width - 16) / 56)), keyboard: host.inserts)
                    if host.inserts {
                        if showsKeyboardCategories {
                            VStack(spacing: 0) {
                                if tuning { controls }
                                IndexedGlyphBrowser(model: model, host: host, destination: destination, limits: limits)
                                HStack(spacing: 0) {
                                    CategoryStrip(model: model, onSelection: onBrowse)
                                    Button { tuning.toggle() } label: { Image(systemName: "dial.medium").frame(width: 44, height: 44) }
                                        .accessibilityLabel("History line tuners").accessibilityIdentifier("history-line-tuners")
                                }
                            }
                        } else { KeyboardGlyphGrid(model: model, host: host, destination: destination) }
                    } else {
                        appLayout(limits, showTuners: tuning ? controls : nil, toggleTuners: { tuning.toggle() })
                    }
                }
            }
        }
        .sheet(item: $model.detailSelection) { item in GlyphDetails(model: model, item: item, host: host, destination: destination).id(item.id) }
        .sheet(item: $editingMembers) { CollectionMemberEditor(model: model, collectionID: $0.id) }
        .sheet(item: $adding) { request in
            AddToCollection(model: model, proposedName: request.name) { id in
                guard model.enabledCategories.contains(where: { $0.id == id }) else { return }
                model.settings = false
                model.selectCategory(id: id)
            }
        }
    }
    private func appLayout(_ limits: HistoryLineLimits, showTuners: HistoryLineTuners? = nil, toggleTuners: (() -> Void)? = nil) -> some View {
        let compact = verticalSizeClass == .compact
        let layout = compact ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(ZStackLayout(alignment: .bottom))
        let isApp = host == .standaloneApp
        let tools = MagicTools(model: model, wordmark: !compact, toggleTuners: toggleTuners,
                               toggleHeaders: isApp ? { model.settings.toggle() } : nil,
                               addToCollection: isApp ? { adding = .chooseDestination } : nil, legacyHelp: host == .agentAlerts)
        let managing = isApp && model.settings
        let words = (managing ? headerFilter : model.query).trimmingCharacters(in: .whitespacesAndNewlines)
        return VStack(spacing: 0) {
            if !compact { tools.padding(.horizontal, 12) }
            if let showTuners { showTuners }
            UnimagicSearchBar(model: model, searchToken: searchToken, filter: managing ? $headerFilter : nil).id(searchToken)
            if isApp && !words.isEmpty {
                Button { adding = .named(words) } label: {
                    Label("Create “" + words + "” collection", systemImage: "rectangle.stack.badge.plus")
                        .font(.subheadline.weight(.semibold)).padding(.horizontal, 14)
                        .frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)
                }.buttonStyle(.plain).foregroundStyle(Color.earthAccent).accessibilityIdentifier("create-search-collection")
            }
            TesseraStrip()
            layout {
                if compact { tools.padding(.horizontal, 12).frame(width: 180) }
                ZStack {
                    IndexedGlyphBrowser(model: model, host: host, destination: destination, limits: limits)
                        .opacity(managing ? 0 : 1).allowsHitTesting(!managing).accessibilityHidden(managing)
                    if managing {
                        CategoryHeaderManager(model: model, filter: headerFilter, editMembers: { editingMembers = EditingMembers(id: $0) }) { category in
                            NotificationCenter.default.post(name: .pickerFocusEnded, object: model)
                            model.settings = false
                            model.revealSearchCollection(category)
                        }
                        .safeAreaInset(edge: .bottom) {
                            VStack(spacing: 0) {
                                selectionBoxesSetting
                                managementFooter
                            }
                        }
                    }
                }
                if !isApp || !model.settings { MagicStage(model: model, compact: compact).frame(width: compact ? 180 : nil) }
            }
        }
        .onChange(of: model.settings) { _, active in if active { headerFilter = model.query } }
        .toolbar(.hidden, for: .navigationBar)
    }

    private var selectionBoxesSetting: some View {
        let value = Binding(get: { model.showsSelectionBoxes }, set: model.setShowSelectionBoxes)
        return HStack(spacing: 0) {
            Button { value.wrappedValue.toggle() } label: {
                Text("Selection boxes")
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Toggle("Selection boxes", isOn: value).labelsHidden().fixedSize()
        }
        .padding(.horizontal, 16)
        .accessibilityRepresentation { Toggle("Selection boxes", isOn: value) }
        .disabled(!model.canEditCategoryVisibility)
        .accessibilityIdentifier("show-selection-boxes")
    }

    private var managementFooter: some View {
        HStack {
            AppVersionCorner().fixedSize()
            Spacer()
            if model.canUndoCollectionEdit {
                Button { model.undoCollectionEdit() } label: { Label("Undo collection edit", systemImage: "arrow.uturn.backward") }
                    .buttonStyle(.bordered).padding(.horizontal)
            }
        }
    }
}

extension Notification.Name { static let pickerFocusEnded = Self("UniMagic.pickerFocusEnded") }
