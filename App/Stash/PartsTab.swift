import Chrome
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

    @Environment(AppState.self) private var app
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
        SectionHead(text: appearance.text(key))
            .padding(.horizontal, Raster.listInset)
    }

    private func link(_ position: Int, _ name: String?) -> some View {
        Button { app.select(position) } label: {
            Text(verbatim: "#" + String(position) + " " + (name ?? appearance.string("stash.part.missing")))
                .font(.face(Tokens.TextSize.body))
                .lineLimit(1)
        }
        .buttonStyle(.link)
    }

    @ViewBuilder
    private var electricsSection: some View {
        head("stash.part.electrics")
        ForEach(AssemblyElectricsEngine.text(AssemblyElectricsEngine.summary(lines: lines, items: allItems)), id: \.0) { row in
            FieldRow(label: Text(verbatim: row.0)) {
                Text(verbatim: row.1).designText(\.inkSecondary, size: Tokens.TextSize.body).textSelection(.enabled)
            }
        }
    }

    @ViewBuilder
    private var bomSection: some View {
        let buildable = AssemblyEngine.buildable(lines: lines, items: allItems)
        head("stash.part.bom")
        VStack(alignment: .leading, spacing: Raster.listInset) {
            if lines.isEmpty {
                Text(verbatim: appearance.string("stash.part.bom.empty")).designText(\.inkTertiary, size: Tokens.TextSize.body)
            }
            ForEach(lines) { line in
                let child = find(line.childPosition)
                HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                    link(line.childPosition, child?.name)
                    Spacer(minLength: CGFloat(Tokens.Spacing.step4))
                    if let child {
                        Text(verbatim: appearance.format("stash.part.has", String(child.quantity)))
                            .designText(child.quantity >= line.qty ? \.inkTertiary : \.signal, size: Tokens.TextSize.small)
                    }
                    Stepper(appearance.format("stash.part.times", String(line.qty)),
                            value: Binding(get: { line.qty }, set: { line.qty = max(1, $0); context.saveLogged() }), in: StockSteps.lineRange)
                        .font(.face(Tokens.TextSize.small)).fixedSize()
                    SymbolButton(help: appearance.string("stash.part.remove"), glyph: .minus, tone: \.signal) {
                        context.delete(line)
                        context.saveLogged()
                    }
                }
            }
            TextButton(label: appearance.text("stash.part.add"), kind: .neutral) { showAddLine = true }
            if !lines.isEmpty {
                Hairline()
                HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                    Text(verbatim: appearance.format("stash.part.buildable", String(buildable)))
                        .designText(\.ink, size: Tokens.TextSize.body, weight: .medium)
                    Spacer(minLength: 0)
                    Stepper(appearance.format("stash.part.times", String(buildCount)), value: $buildCount, in: StockSteps.lineRange)
                        .font(.face(Tokens.TextSize.small)).fixedSize()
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
            app.notify(appearance.format("stash.part.built", String(buildCount), String(item.quantity)))
        } catch { app.fail(error, title: appearance.string("stash.part.buildFailed")) }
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
                        .designText(\.inkTertiary, size: Tokens.TextSize.small)
                }
            }
        }
        .padding(.horizontal, Raster.markEdge)
    }

    private var entries: [RelationEntry] {
        var result: [RelationEntry] = []
        for relation in relations {
            if relation.positionA == item.position {
                result.append(RelationEntry(relation: relation, label: relation.kind.label.capitalizedFirst, symbol: relation.kind.symbol,
                                            other: find(relation.positionB), otherPosition: relation.positionB))
            } else if relation.positionB == item.position {
                result.append(RelationEntry(relation: relation, label: relation.kind.reverseLabel.capitalizedFirst, symbol: relation.kind.symbol,
                                            other: find(relation.positionA), otherPosition: relation.positionA))
            }
        }
        return result.sorted { $0.label == $1.label ? $0.otherPosition < $1.otherPosition : $0.label < $1.label }
    }

    @ViewBuilder
    private var relationsSection: some View {
        head("stash.part.relations")
        VStack(alignment: .leading, spacing: Raster.listInset) {
            if entries.isEmpty {
                Text(verbatim: appearance.string("stash.part.relations.empty")).designText(\.inkTertiary, size: Tokens.TextSize.body)
            }
            ForEach(entries) { entry in
                HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                    Glyph(path: StashGlyph.path(entry.symbol) ?? Icon.link.path, size: SheetValues.smallIcon, stroke: SheetValues.smallIconStroke)
                        .foregroundStyle(appearance.color(\.inkTertiary))
                    Text(verbatim: entry.label)
                        .designText(\.inkTertiary, size: Tokens.TextSize.small)
                        .frame(width: CGFloat(Tokens.Size.fieldLabelMinWidth), alignment: .leading)
                    link(entry.otherPosition, entry.other?.name)
                    Spacer(minLength: 0)
                    SymbolButton(help: appearance.string("stash.relation.remove"), glyph: .minus, tone: \.signal) {
                        context.delete(entry.relation)
                        context.saveLogged()
                    }
                }
            }
            TextButton(label: appearance.text("stash.relation.add"), kind: .neutral) { showAddRelation = true }
        }
        .padding(.horizontal, Raster.markEdge)
        .sheet(isPresented: $showAddRelation) {
            AddRelationSheet(item: item, allItems: allItems)
        }
    }
}
