import SwiftUI
import UniformTypeIdentifiers

private struct CollectionGlyphDrag: Codable, Transferable {
    let collectionID: String
    let glyphID: String
    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: UTType(exportedAs: "com.clozach.unimagic.collection-glyph", conformingTo: .data))
    }
}

struct CollectionMemberEditor: View {
    @ObservedObject var model: PickerModel
    let collectionID: String
    @State private var adding = false
    @State private var dropTarget: String?
    @Environment(\.dismiss) private var dismiss
    private var collection: GlyphCollection? { model.storedCollections.first { $0.id == collectionID } }

    var body: some View {
        NavigationStack {
            Group {
                if let collection, !collection.glyphs.isEmpty {
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 49), spacing: 4)], spacing: 4) {
                            ForEach(collection.glyphs) { item in editTile(item) }
                        }.padding(.horizontal, 8).padding(.vertical, 6)
                    }.accessibilityIdentifier("collection-glyph-grid")
                } else { Color.clear }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(Color.earthPaper).navigationTitle(collection?.name ?? "Edit glyphs")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if model.canUndoCollectionEdit {
                        Button { model.undoCollectionEdit() } label: { Image(systemName: "arrow.uturn.backward") }
                            .accessibilityLabel("Undo collection edit")
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button { adding = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel("Add glyphs").accessibilityIdentifier("collection-add-glyphs")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("collection-edit-done")
                }
            }
        }
        .tint(Color.earthAccent)
        .onChange(of: collection == nil) { _, removed in if removed { dismiss() } }
        .sheet(isPresented: $adding) {
            NavigationStack {
                CollectionGlyphChooser(model: model, initialQuery: "", members: collection?.glyphs ?? []) { glyph in
                    if model.appendGlyph(glyph, to: collectionID) { adding = false }
                }.navigationTitle("Add glyphs").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { adding = false } } }
            }
        }
    }

    private func face(_ item: CollectionGlyph) -> some View {
        let label = GlyphDisplay.label(symbol: item.symbol)
        return Text(label)
            .font(label.hasPrefix("U+") ? .caption : Font(GlyphDisplay.font(for: item.symbol, size: 29)))
            .lineLimit(1).minimumScaleFactor(0.2)
            .frame(maxWidth: .infinity, minHeight: 49)
            .contentShape(Rectangle())
    }

    private func editTile(_ item: CollectionGlyph) -> some View {
        GeometryReader { geometry in
            face(item).background(Color.earthPaperRaised, in: RoundedRectangle(cornerRadius: 8))
                .overlay(alignment: .topTrailing) {
                    Button { model.removeGlyph(item.id, from: collectionID) } label: {
                        Image(systemName: "minus.circle.fill").symbolRenderingMode(.palette)
                            .foregroundStyle(.white, Color.red).padding(4).contentShape(Rectangle())
                    }.accessibilityLabel("Remove " + item.name).accessibilityIdentifier("collection-remove-" + item.id)
                }
                .overlay { if dropTarget == item.id { RoundedRectangle(cornerRadius: 8).stroke(Color.earthAccent, lineWidth: 2).allowsHitTesting(false) } }
                .draggable(CollectionGlyphDrag(collectionID: collectionID, glyphID: item.id))
                .dropDestination(for: CollectionGlyphDrag.self) { items, point in
                    guard let drag = items.first, drag.collectionID == collectionID else { return false }
                    if drag.glyphID != item.id {
                        let before = point.x < geometry.size.width / 2 ? item.id : nextID(after: item.id)
                        model.moveGlyph(drag.glyphID, in: collectionID, before: before)
                    }
                    return true
                } isTargeted: { inside in
                    if inside { dropTarget = item.id } else if dropTarget == item.id { dropTarget = nil }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(item.name).accessibilityIdentifier("collection-edit-glyph-" + item.id)
                .accessibilityAction(named: "Move earlier") {
                    guard let collection, let index = collection.glyphs.firstIndex(where: { $0.id == item.id }), index > 0 else { return }
                    model.moveGlyph(item.id, in: collectionID, before: collection.glyphs[index - 1].id)
                }
                .accessibilityAction(named: "Move later") {
                    guard let next = nextID(after: item.id) else { return }
                    model.moveGlyph(item.id, in: collectionID, before: nextID(after: next))
                }
        }.frame(height: 49)
    }

    private func nextID(after id: String) -> String? {
        guard let collection, let index = collection.glyphs.firstIndex(where: { $0.id == id }), index + 1 < collection.glyphs.count else { return nil }
        return collection.glyphs[index + 1].id
    }
}
