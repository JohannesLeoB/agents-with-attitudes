import Shell
import Core
import Chrome
import Design
import AppKit
import SwiftData
import SwiftUI

struct ProjectView: View {
    @Bindable var project: Project
    let items: [Item]
    let allLines: [ProjectLine]
    let bom: [BomLine]

    private enum Field {
        case name
        case number
    }

    @Environment(\.appearance) private var appearance
    @Environment(\.desk) private var desk
    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @State private var showAdd = false
    @State private var showAssembly = false
    @State private var confirmConsume = false
    @State private var confirmDelete = false
    @State private var editing: Field?
    @State private var scrolled = false
    @FocusState private var fieldFocus: Bool

    private var availability: [LineAvailability] { ProjectEngine.availability(of: project, items: items, lines: allLines) }
    private var mine: [ProjectLine] { ProjectEngine.lines(of: project, in: allLines) }
    private var shortageCount: Int { availability.filter { $0.shortage > 0 }.count }
    private var hasNeed: Bool { mine.contains { $0.state == .need } }
    private var hasReserved: Bool { mine.contains { $0.state == .reserved } }
    private var hasConsumed: Bool { mine.contains { $0.state == .consumed } }

    var body: some View {
        let shown = mine
        VStack(spacing: 0) {
            LaneHead(scrolled: scrolled, lane: .center, fold: StashFold.lane(desk, .center, project.title)) {
                if let editing {
                    InputField(text: editing == .name ? $project.name : $project.number,
                               placeholder: appearance.text(editing == .name ? "stash.project.name" : "stash.project.numberLabel"),
                               labelKey: editing == .name ? "stash.project.name" : "stash.project.numberLabel", focus: $fieldFocus)
                        .onSubmit { self.editing = nil }
                        .onKeyPress(.escape) {
                            self.editing = nil
                            return .handled
                        }
                        .onAppear { fieldFocus = true }
                } else {
                    HeaderTitle(text: Text(verbatim: project.title), count: Format.number(shown.count),
                                help: Text(verbatim: StashText.join([project.title, project.status.title, subtitle])),
                                menuTitle: appearance.text("stash.project.menu"), menu: { menu })
                }
            } actions: {
                SymbolButton(help: appearance.string("stash.project.addPart"), glyph: .plus) { showAdd = true }
                if hasNeed || hasReserved {
                    TextButton(label: appearance.text("stash.project.consume"), kind: .accent, size: .compact, disabled: shortageCount > 0) {
                        confirmConsume = true
                    }
                }
            }
            if shown.isEmpty {
                ContentPlaceholder(kind: .empty, text: appearance.text("stash.project.empty"),
                                   glyph: { Glyph(path: StashGlyph.path("hammer") ?? Icon.board.path) }, action: {
                    TextButton(label: appearance.text("stash.project.addAssembly"), kind: .neutral, size: .compact) { showAssembly = true }
                })
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(shown) { line in row(line) }
                    }
                    .padding(.horizontal, Raster.listInset)
                    .padding(.vertical, Raster.contentTop)
                }
                .scrollEdge($scrolled)
            }
        }
        .itemDropTarget { positions in
            StashDropper(items: items, baskets: [], basketLines: [], projects: [project], projectLines: allLines, context: context, app: app)
                .drop(positions, on: .project(project.uid))
        }
        .onChange(of: project.name) { _, _ in context.saveLogged() }
        .onChange(of: project.number) { _, _ in context.saveLogged() }
        .onChange(of: project.note) { _, _ in context.saveLogged() }
        .onChange(of: fieldFocus) { _, now in if !now { editing = nil } }
        .sheet(isPresented: $showAdd) { AddProjectPartSheet(project: project, items: items, allLines: allLines) }
        .sheet(isPresented: $showAssembly) { AddProjectAssemblySheet(project: project, items: items, allLines: allLines, bom: bom) }
        .confirmationDialog("Projekt verbrauchen?", isPresented: $confirmConsume) {
            Button("Verbrauchen") { run("project.consume") { try ProjectEngine.consume(project, items: items, lines: allLines, context: context) } }
        } message: {
            Text("Alle Teile des Projekts werden vom Bestand abgebucht. Das lässt sich über „Zurückbuchen“ umkehren.")
        }
        .confirmationDialog("Projekt löschen?", isPresented: $confirmDelete) {
            Button("Löschen", role: .destructive) { delete() }
        } message: {
            Text(hasConsumed ? "Das Projekt hat verbrauchte Teile. Buche sie zuerst zurück." : "Das Projekt und seine Zeilen werden entfernt. Der Bestand ändert sich nicht.")
        }
    }

    private var subtitle: String {
        let open = availability.filter { $0.state != .consumed }.count
        return shortageCount > 0 ? "\(shortageCount) mit Mangel" : (open > 0 ? "" : "verbraucht")
    }

    private var menu: [MenuEntry] {
        var entries: [MenuEntry] = [
            .row(MenuItem(id: "project.addPart", label: appearance.text("stash.project.addPart")) { showAdd = true }),
            .row(MenuItem(id: "project.addAssembly", label: appearance.text("stash.project.addAssembly")) { showAssembly = true }),
            .separator(id: "project.stock"),
        ]
        if hasNeed {
            entries.append(.row(MenuItem(id: "project.reserve", label: appearance.text("stash.project.reserve")) {
                run("project.reserve") { try ProjectEngine.reserve(project, items: items, lines: allLines); try context.save() }
            }))
        }
        if hasReserved {
            entries.append(.row(MenuItem(id: "project.release", label: appearance.text("stash.project.release")) {
                ProjectEngine.release(project, lines: allLines)
                context.saveLogged()
            }))
        }
        if hasConsumed {
            entries.append(.row(MenuItem(id: "project.revert", label: appearance.text("stash.project.revert")) {
                run("project.revert") { try ProjectEngine.revert(project, items: items, lines: allLines, context: context) }
            }))
        }
        entries.append(.head(id: "project.status", label: appearance.text("stash.project.status")))
        entries += ProjectStatus.allCases.map { status in
            .row(MenuItem(id: "project.status." + status.rawValue, label: Text(verbatim: status.title),
                          check: project.status == status ? appearance.text("stash.menu.check") : nil) {
                project.status = status
                context.saveLogged()
            })
        }
        entries += [
            .separator(id: "project.edit"),
            .row(MenuItem(id: "project.rename", label: appearance.text("stash.project.rename")) { editing = .name }),
            .row(MenuItem(id: "project.number", label: appearance.text("stash.project.number")) { editing = .number }),
            .row(MenuItem(id: "project.copy", label: appearance.text("stash.project.copy")) { copy() }),
            .row(MenuItem(id: "project.delete", label: appearance.text("stash.project.delete"), danger: true) { confirmDelete = true }),
        ]
        return entries
    }

    private func row(_ line: ProjectLine) -> some View {
        let item = items.first { $0.position == line.position }
        let entry = availability.first { $0.position == line.position && $0.assemblyPosition == line.assemblyPosition && $0.state == line.state }
        let short = entry?.shortage ?? 0
        let selected = app.selectedPosition == line.position
        return LaneRow(path: StashGlyph.path(MainCategory.symbol(for: item?.mainCategory ?? "")),
                       label: Text(verbatim: "#\(line.position) \(item?.name ?? "")"), selected: selected,
                       count: line.state == .consumed ? StashText.join([StashText.grouped(line.qty), item?.unit ?? ""], separator: " ")
                           : short > 0 ? "\u{2212}" + StashText.grouped(short) : nil,
                       countTone: selected ? \.onInverseSecondary : short > 0 ? \.signal : \.inkTertiary,
                       action: { app.select(line.position) }) {
            if line.state != .consumed {
                QuantityStepper(value: Binding(get: { line.qty }, set: { line.qty = max(1, $0); context.saveLogged() }))
                SymbolButton(help: appearance.string("stash.project.remove"), glyph: .minus, side: Tokens.Size.chipHeight, tone: \.signal) {
                    run("project.remove") { try ProjectEngine.removeLine(line, context: context); try context.save() }
                }
            }
        }
        .help(Text(verbatim: detailText(line, item: item, short: short)))
    }

    private func detailText(_ line: ProjectLine, item: Item?, short: Int) -> String {
        var parts = [line.state.title]
        if line.assemblyPosition != 0 { parts.append("Baugruppe #\(line.assemblyPosition)") }
        if short > 0 { parts.append("es fehlen \(StashText.grouped(short)) \(item?.unit ?? "")") }
        else if let item, line.state == .need { parts.append("frei \(ProjectEngine.free(item, in: allLines))") }
        return parts.joined(separator: " · ")
    }

    private func run(_ id: String, _ block: () throws -> Void) {
        app.trace(id)
        do { try block() } catch { app.fail(error, title: "Das hat nicht geklappt") }
    }

    private func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(ProjectEngine.fileContent(project, items: items, lines: allLines), forType: .string)
        app.notify("Projektliste kopiert")
    }

    private func delete() {
        guard !hasConsumed else {
            app.fail(StashError.blocked("Das Projekt hat verbrauchte Teile. Buche sie zuerst zurück."), title: "Löschen nicht möglich")
            return
        }
        app.trace("project.delete")
        for line in mine { context.delete(line) }
        context.delete(project)
        context.saveLogged()
        app.workspace = .items(.all)
    }
}

struct AddProjectPartSheet: View {
    @Environment(\.appearance) private var appearance
    let project: Project
    let items: [Item]
    let allLines: [ProjectLine]
    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var selected: Int?
    @State private var qty = 1

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.step12) {
            Text("Teil für „\(project.name)“").font(.face(Tokens.TextSize.title, weight: Tokens.Weight.medium)).foregroundStyle(appearance.color(\.ink))
            ItemPickList(items: items, excluded: [], selected: $selected)
            Stepper("Menge: \(qty)", value: $qty, in: 1...100_000).font(.face(Tokens.TextSize.body))
            HStack {
                Spacer()
                TextButton(label: Text(verbatim: "Fertig"), kind: .quiet) { dismiss() }.keyboardShortcut(.cancelAction)
                TextButton(label: Text(verbatim: "Hinzufügen"), kind: .accent) {
                    guard let selected else { return }
                    app.trace("project.addpart")
                    do { try ProjectEngine.addItem(to: project, position: selected, qty: qty, lines: allLines, context: context); context.saveLogged() }
                    catch { app.fail(error) }
                }
                .keyboardShortcut(.defaultAction).disabled(selected == nil)
            }
        }
        .padding(Tokens.Spacing.step20)
        .frame(width: 460, height: 520)
    }
}

struct AddProjectAssemblySheet: View {
    @Environment(\.appearance) private var appearance
    let project: Project
    let items: [Item]
    let allLines: [ProjectLine]
    let bom: [BomLine]
    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var selected: Int?
    @State private var count = 1

    private var assemblies: [Item] {
        let parents = Set(bom.map(\.parentPosition))
        return items.filter { parents.contains($0.position) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.step12) {
            Text("Baugruppe für „\(project.name)“").font(.face(Tokens.TextSize.title, weight: Tokens.Weight.medium)).foregroundStyle(appearance.color(\.ink))
            if assemblies.isEmpty {
                Text("Noch keine Baugruppe").font(.face(Tokens.TextSize.body)).foregroundStyle(appearance.color(\.inkTertiary))
                    .frame(maxWidth: .infinity, minHeight: 120, alignment: .center)
            } else {
                ItemPickList(items: assemblies, excluded: [], selected: $selected)
                Stepper("Anzahl: \(count)", value: $count, in: 1...10_000).font(.face(Tokens.TextSize.body))
            }
            HStack {
                Spacer()
                TextButton(label: Text(verbatim: "Fertig"), kind: .quiet) { dismiss() }.keyboardShortcut(.cancelAction)
                TextButton(label: Text(verbatim: "Teile übernehmen"), kind: .accent) {
                    guard let selected, let parent = items.first(where: { $0.position == selected }) else { return }
                    app.trace("project.addassembly")
                    do { try ProjectEngine.addAssembly(to: project, parent: parent, count: count, bom: bom, items: items, lines: allLines, context: context); context.saveLogged() }
                    catch { app.fail(error) }
                }
                .keyboardShortcut(.defaultAction).disabled(selected == nil)
            }
        }
        .padding(Tokens.Spacing.step20)
        .frame(width: 460, height: 520)
    }
}
