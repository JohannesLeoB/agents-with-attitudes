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

    private var electricsSection: some View {
        SectionCard(title: "Elektrik der Baugruppe", symbol: "bolt") {
            ForEach(AssemblyElectricsEngine.text(AssemblyElectricsEngine.summary(lines: lines, items: allItems)), id: \.0) { row in
                InfoRow(label: row.0, value: row.1)
            }
        }
    }

    private var bomSection: some View {
        let buildable = AssemblyEngine.buildable(lines: lines, items: allItems)
        return SectionCard(title: "Stückliste", symbol: "list.bullet.rectangle") {
            if lines.isEmpty {
                Text("Keine Stückliste")
                    .font(.face(Tokens.TextSize.body)).foregroundStyle(appearance.color(\.inkTertiary))
            }
            ForEach(lines) { line in
                let child = find(line.childPosition)
                HStack(spacing: Tokens.Spacing.step8) {
                    Button { app.select(line.childPosition) } label: {
                        Text("#\(line.childPosition) \(child?.name ?? "(nicht vorhanden)")").font(.face(Tokens.TextSize.body)).lineLimit(1)
                    }
                    .buttonStyle(.link)
                    Spacer(minLength: 4)
                    if let child {
                        Text("hat \(child.quantity)").font(.face(Tokens.TextSize.small)).foregroundStyle(child.quantity >= line.qty ? appearance.color(\.inkTertiary) : appearance.color(\.signal))
                    }
                    Stepper("\(line.qty)×", value: Binding(get: { line.qty }, set: { line.qty = max(1, $0); context.saveLogged() }), in: 1...10_000)
                        .font(.face(Tokens.TextSize.small)).fixedSize()
                    SymbolButton(help: appearance.string("stash.part.remove"), glyph: .minus, tone: \.signal) {
                        context.delete(line)
                        context.saveLogged()
                    }
                }
            }
            TextButton(label: Text(verbatim: "Teil hinzufügen"), kind: .neutral) { showAddLine = true }
            if !lines.isEmpty {
                Divider()
                HStack(spacing: Tokens.Spacing.step8) {
                    Text("Baubar: \(buildable)").font(.face(Tokens.TextSize.body, weight: Tokens.Weight.medium)).foregroundStyle(appearance.color(\.ink))
                    Spacer(minLength: 0)
                    Stepper("\(buildCount)×", value: $buildCount, in: 1...10_000).font(.face(Tokens.TextSize.small)).fixedSize()
                    TextButton(label: Text(verbatim: "Fertigen"), kind: .accent) { fabricate() }
                        .disabled(buildable < buildCount || item.status.blocksStock)
                }
            }
        }
        .sheet(isPresented: $showAddLine) {
            AddBomLineSheet(parent: item, items: allItems, existing: Set(lines.map(\.childPosition)))
        }
    }

    private func fabricate() {
        do {
            try AssemblyEngine.fabricate(parent: item, count: buildCount, lines: lines, items: allItems, context: context)
            app.notify("\(buildCount)× gefertigt. Bestand \(item.quantity)")
        } catch { app.fail(error, title: "Fertigen nicht möglich") }
    }

    private var usedInSection: some View {
        SectionCard(title: "Verwendet in", symbol: "square.stack.3d.up") {
            ForEach(usedIn) { line in
                HStack {
                    Button { app.select(line.parentPosition) } label: {
                        Text("#\(line.parentPosition) \(find(line.parentPosition)?.name ?? "(nicht vorhanden)")")
                            .font(.face(Tokens.TextSize.body)).lineLimit(1)
                    }
                    .buttonStyle(.link)
                    Spacer(minLength: 0)
                    Text("\(line.qty)× je Baugruppe").font(.face(Tokens.TextSize.small)).foregroundStyle(appearance.color(\.inkTertiary))
                }
            }
        }
    }

    private struct Entry: Identifiable {
        let relation: Relation
        let label: String
        let symbol: String
        let other: Item?
        let otherPosition: Int
        var id: PersistentIdentifier { relation.persistentModelID }
    }

    private var entries: [Entry] {
        var result: [Entry] = []
        for relation in relations {
            if relation.positionA == item.position {
                result.append(Entry(relation: relation, label: relation.kind.label.capitalizedFirst, symbol: relation.kind.symbol,
                                    other: find(relation.positionB), otherPosition: relation.positionB))
            } else if relation.positionB == item.position {
                result.append(Entry(relation: relation, label: relation.kind.reverseLabel.capitalizedFirst, symbol: relation.kind.symbol,
                                    other: find(relation.positionA), otherPosition: relation.positionA))
            }
        }
        return result.sorted { $0.label == $1.label ? $0.otherPosition < $1.otherPosition : $0.label < $1.label }
    }

    private var relationsSection: some View {
        SectionCard(title: "Beziehungen", symbol: "point.3.connected.trianglepath.dotted") {
            if entries.isEmpty { Text("Keine Beziehungen.").font(.face(Tokens.TextSize.body)).foregroundStyle(appearance.color(\.inkTertiary)) }
            ForEach(entries) { entry in
                HStack(spacing: Tokens.Spacing.step8) {
                    Image(systemName: entry.symbol).font(.system(size: 11)).foregroundStyle(appearance.color(\.inkTertiary)).frame(width: Tokens.Spacing.step16)
                    Text(entry.label).font(.face(Tokens.TextSize.small)).foregroundStyle(appearance.color(\.inkTertiary)).frame(width: 110, alignment: .leading)
                    if let other = entry.other {
                        Button { app.select(other.position) } label: {
                            Text("#\(other.position) \(other.name)").font(.face(Tokens.TextSize.body)).lineLimit(1)
                        }
                        .buttonStyle(.link)
                    } else {
                        Text("#\(entry.otherPosition) (nicht vorhanden)").font(.face(Tokens.TextSize.body)).foregroundStyle(appearance.color(\.inkTertiary))
                    }
                    Spacer(minLength: 0)
                    SymbolButton(help: appearance.string("stash.relation.remove"), glyph: .minus, tone: \.signal) {
                        context.delete(entry.relation)
                        context.saveLogged()
                    }
                }
            }
            TextButton(label: Text(verbatim: "Beziehung hinzufügen"), kind: .neutral) { showAddRelation = true }
        }
        .sheet(isPresented: $showAddRelation) {
            AddRelationSheet(item: item, allItems: allItems)
        }
    }
}
