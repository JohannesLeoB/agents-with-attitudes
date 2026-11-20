import AppKit
import Chrome
import Design
import Shell
import Stash
import SwiftUI
import UniformTypeIdentifiers

struct ItemEditorView: View {
    @Environment(\.appearance) private var appearance
    @Bindable var item: Item
    var groups: [String] = []

    @Environment(StashState.self) private var app

    private static let conditions = ["neu", "gebraucht", "defekt", "unbekannt"]
    private static let confidences = ["hoch", "mittel", "niedrig"]
    private static let units = ["Stk", "Satz", "Pack", "m"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                section("stash.editor.general")
                FieldRow(label: appearance.text("stash.editor.position")) {
                    Text(verbatim: "#\(item.position)").designText(\.inkSecondary, size: Tokens.TextSize.body)
                }
                text("stash.editor.name", $item.name)
                text("stash.editor.container", $item.container)
                FieldRow(label: appearance.text("stash.editor.category")) {
                    ValueField(text: $item.mainCategory, labelKey: "stash.editor.category", prompt: appearance.text("stash.editor.categoryPrompt"))
                    let choices = app.datasetID == Dataset.first.id ? MainCategory.allCases.map(\.rawValue) : groups
                    if !choices.isEmpty {
                        ChoiceButton(label: appearance.text("stash.editor.pick")) { entries(choices) { item.mainCategory = $0 } }
                    }
                }
                text("stash.editor.subcategory", $item.subcategory)
                choice("stash.editor.condition", item.condition, Self.conditions, prefix: "stash.condition.") { item.condition = $0 }
                choice("stash.editor.confidence", item.confidence, Self.confidences, prefix: "stash.confidence.") { item.confidence = $0 }

                section("stash.editor.stock")
                FieldRow(label: appearance.text("stash.field.quantity")) {
                    Text(verbatim: item.quantityText).designText(\.inkSecondary, size: Tokens.TextSize.body)
                }
                FieldRow(label: appearance.text("stash.editor.minimum")) {
                    QuantityStepper(value: $item.minQuantity, range: StockSteps.range)
                }
                choice("stash.editor.unit", item.unit, Self.units, prefix: nil) { item.unit = $0 }
                FieldRow(label: appearance.text("stash.editor.counted")) {
                    ToggleSwitch(isOn: Binding(get: { item.isQuantityConfirmed }, set: { item.setQuantityConfirmed($0) }), labelKey: "stash.editor.counted")
                }
                text("stash.editor.countedNote", $item.quantityConfirmed, prompt: "stash.editor.countedPrompt")

                section("stash.fact.group.electrical")
                number("stash.fact.voltage", "V", $item.voltageV)
                number("stash.fact.current", "A", $item.currentA)
                text("stash.fact.parameters", $item.electricalParameters)

                section("stash.fact.group.measures")
                text("stash.fact.shape", $item.dimensionsNote)
                number("stash.editor.width", "mm", $item.widthMM)
                number("stash.editor.height", "mm", $item.heightMM)
                number("stash.editor.depth", "mm", $item.depthMM)
                number("stash.editor.length", "mm", $item.lengthMM)
                number("stash.fact.pitch", "mm", $item.pitchMM)

                section("stash.fact.group.identity")
                text("stash.fact.maker", $item.manufacturer)
                text("stash.fact.model", $item.modelType)
                text("stash.fact.makerNumber", $item.manufacturerNumber)
                text("stash.fact.barcode", $item.ean)
                text("stash.fact.group.tags", Binding(get: { item.tags }, set: { item.tags = $0.lowercased() }), prompt: "stash.editor.tagsPrompt")

                section("stash.media.links")
                text("stash.media.link.product", $item.productLink)
                text("stash.media.link.datasheet", $item.datasheetLink)
                text("stash.media.link.reorder", $item.referenceLink)

                section("stash.media.pictures")
                FieldRow(label: Text(verbatim: item.imageFile.isEmpty ? appearance.string("stash.editor.noPicture") : item.imageFile), labelFit: .middle) {
                    PictureMark(image: item.picture(app.images), path: item.glyph, side: Tokens.Size.pictureRow)
                    TextButton(label: appearance.text("stash.media.chooseMain"), kind: .neutral) { chooseImage() }
                    TextButton(label: appearance.text("stash.media.removePicture"), kind: .quiet) { item.imageFile = "" }
                        .disabled(item.imageFile.isEmpty)
                }
                text("stash.fact.photoSource", $item.photoSource)
            }
            .padding(.bottom, Raster.contentTop)
        }
    }

    private func section(_ key: String) -> some View {
        SectionHead(text: appearance.text(key)).padding(.horizontal, Raster.listInset)
    }

    private func text(_ key: String, _ value: Binding<String>, prompt: String? = nil) -> some View {
        FieldRow(label: appearance.text(key)) {
            ValueField(text: value, labelKey: key, prompt: prompt.map(appearance.text))
        }
    }

    private func number(_ key: String, _ unit: String, _ value: Binding<Double?>) -> some View {
        FieldRow(label: appearance.text(key)) {
            OptionalNumberField(labelKey: key, unit: unit, value: value)
        }
    }

    private func label(_ value: String, prefix: String?) -> String {
        guard let prefix, Self.conditions.contains(value) || Self.confidences.contains(value) else { return value }
        return appearance.string(prefix + value)
    }

    private func choice(_ key: String, _ current: String, _ base: [String], prefix: String?, pick: @escaping (String) -> Void) -> some View {
        let options = base.contains(current) || current.isEmpty ? base : base + [current]
        return FieldRow(label: appearance.text(key)) {
            ChoiceButton(label: Text(verbatim: current.isEmpty ? "\u{2013}" : label(current, prefix: prefix))) {
                options.map { option in
                    .row(MenuItem(id: key + "." + option, label: Text(verbatim: label(option, prefix: prefix)),
                                  check: option == current ? appearance.text("lane.check") : nil) { pick(option) })
                }
            }
        }
    }

    private func entries(_ names: [String], pick: @escaping (String) -> Void) -> [MenuEntry] {
        names.map { name in
            .row(MenuItem(id: "group." + name, label: Text(verbatim: name),
                          check: name == item.mainCategory ? appearance.text("lane.check") : nil) { pick(name) })
        }
    }

    private func chooseImage() {
        let panel = NSOpenPanel()
        panel.title = appearance.string("stash.media.pick")
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        ItemPicture.choose(url, for: item, images: app.images)
    }
}
