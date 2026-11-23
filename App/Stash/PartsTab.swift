import Chrome
import Core
import Design
import Shell
import Stash
import SwiftData
import SwiftUI

struct PartsTab: View {
    @Environment(\.appearance) private var appearance
    @Bindable var item: Item
    let allItems: [Item]
    let relations: [Relation]

    @Query private var lines: [BomLine]
    @Query private var usedIn: [BomLine]

    @Environment(StashState.self) private var app
    @Environment(\.modelContext) private var context
    @State private var showAddLine = false
    @State private var showAddRelation = false
    @State private var buildCount = 1

    init(item: Item, allItems: [Item], relations: [Relation]) {
        self.item = item
        self.allItems = allItems
        self.relations = relations
        let position = item.position
        _lines = Query(filter: #Predicate<BomLine> { $0.parentPosition == position }, sort: [SortDescriptor(\.childPosition)])
        _usedIn = Query(filter: #Predicate<BomLine> { $0.childPosition == position }, sort: [SortDescriptor(\.parentPosition)])
    }

    private func find(_ position: Int) -> Item? { allItems.first { $0.position == position } }

    var body: some View {
        bomSection
        if !lines.isEmpty { electricsSection }
        if !usedIn.isEmpty { usedInSection }
        relationsSection
    }

    private func head(_ key: String) -> some View {
        BlockHead(text: appearance.text(key))
    }

    private func link(_ position: Int, _ name: String?) -> some View {
        LinkLine(number: position, title: name ?? appearance.string("stash.part.missing"), action: { app.select(position) })
    }

    @ViewBuilder
    private var electricsSection: some View {
        head("stash.part.electrics")
        let rows = AssemblyElectricsEngine.lines(AssemblyElectricsEngine.summary(lines: lines, items: allItems))
        ForEach(rows.indices, id: \.self) { index in
            FieldLineRow(line: FieldLine(id: rows[index].label.key, label: Text(verbatim: appearance.say(rows[index].label)),
                                         value: appearance.say(rows[index].value)))
        }
    }

    @ViewBuilder
    private var bomSection: some View {
        let buildable = AssemblyEngine.buildable(lines: lines, items: allItems)
        head("stash.part.bom")
        if lines.isEmpty {
            BlockNote(text: appearance.text("stash.part.bom.empty"))
        }
        VStack(alignment: .leading, spacing: 0) {
            ForEach(lines) { line in
                let child = find(line.childPosition)
                LaneRow(path: MainCategory.icon(for: child?.mainCategory ?? "").path,
                        label: Text(verbatim: appearance.item(line.childPosition, child?.name ?? appearance.string("stash.part.missing"))),
                        selected: app.selectedPosition == line.childPosition,
                        count: child.map { Format.number($0.quantity) },
                        attention: (child?.quantity ?? 0) < line.qty,
                        action: { app.select(line.childPosition) }) {
                    CountStepper(value: Binding(get: { line.qty }, set: { line.qty = $0; context.saveLogged() }), in: StockSteps.lineRange,
                                 label: appearance.text("stash.field.quantity"))
                    RowActions {
                        RowAction(help: appearance.string("stash.part.remove"), glyph: .minus) {
                            context.delete(line)
                            context.saveLogged()
                        }
                    }
                }
            }
        }
        .padding(.horizontal, Raster.listInset)
        VStack(alignment: .leading, spacing: Raster.listInset) {
            TextButton(label: appearance.text("stash.part.add"), kind: .neutral) { showAddLine = true }
            if !lines.isEmpty {
                Hairline()
                HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                    Text(verbatim: appearance.format("stash.part.buildable", String(buildable)))
                        .designText(\.ink, Tokens.TextStyle.bodyEmphasis)
                    Spacer(minLength: 0)
                    CountStepper(value: $buildCount, in: StockSteps.lineRange, label: appearance.text("stash.field.count"))
                    TextButton(label: appearance.text("stash.part.build"), kind: .accent) { fabricate() }
                        .disabled(buildable < buildCount || item.status.blocksStock)
                }
            }
        }
        .padding(.horizontal, Raster.markEdge)
        .sheet(isPresented: $showAddLine) {
            AddBomLineSheet(parent: item, items: allItems, existing: Set(lines.map(\.childPosition)))
        }
    }

    private func fabricate() {
        do {
            try AssemblyEngine.fabricate(parent: item, count: buildCount, lines: lines, items: allItems, context: context)
            app.notify(Phrase("stash.part.built", String(buildCount), String(item.quantity)))
        } catch { app.fail(error, title: Phrase("stash.part.buildFailed")) }
    }

    @ViewBuilder
    private var usedInSection: some View {
        head("stash.part.usedIn")
        VStack(alignment: .leading, spacing: Raster.listInset) {
            ForEach(usedIn) { line in
                HStack {
                    link(line.parentPosition, find(line.parentPosition)?.name)
                    Spacer(minLength: 0)
                    Text(verbatim: appearance.format("stash.part.perAssembly", String(line.qty)))
                        .designText(\.inkTertiary, Tokens.TextStyle.caption)
                }
            }
        }
        .padding(.horizontal, Raster.markEdge)
    }

    private var entries: [RelationEntry] {
        var result: [RelationEntry] = []
        for relation in relations {
            if relation.positionA == item.position {
                result.append(RelationEntry(relation: relation, label: appearance.string(relation.kind.key), icon: relation.kind.icon,
                                            other: find(relation.positionB), otherPosition: relation.positionB))
            } else if relation.positionB == item.position {
                result.append(RelationEntry(relation: relation, label: appearance.string(relation.kind.reverseKey), icon: relation.kind.icon,
                                            other: find(relation.positionA), otherPosition: relation.positionA))
            }
        }
        return result.sorted { $0.label == $1.label ? $0.otherPosition < $1.otherPosition : $0.label < $1.label }
    }

    @ViewBuilder
    private var relationsSection: some View {
        head("stash.part.relations")
        if entries.isEmpty {
            BlockNote(text: appearance.text("stash.part.relations.empty"))
        }
        VStack(alignment: .leading, spacing: 0) {
            ForEach(entries) { entry in
                LaneRow(path: entry.icon.path,
                        label: Text(verbatim: appearance.item(entry.otherPosition, entry.other?.name ?? appearance.string("stash.part.missing"))),
                        selected: app.selectedPosition == entry.otherPosition, count: entry.label,
                        action: { app.select(entry.otherPosition) }) {
                    RowActions {
                        RowAction(help: appearance.string("stash.relation.remove"), glyph: .minus) {
                            context.delete(entry.relation)
                            context.saveLogged()
                        }
                    }
                }
            }
        }
        .padding(.horizontal, Raster.listInset)
        VStack(alignment: .leading, spacing: Raster.listInset) {
            TextButton(label: appearance.text("stash.relation.add"), kind: .neutral) { showAddRelation = true }
        }
        .padding(.horizontal, Raster.markEdge)
        .sheet(isPresented: $showAddRelation) {
            AddRelationSheet(item: item, allItems: allItems)
        }
    }
}
