import AppKit
import Chrome
import Core
import Design
import Shell
import Stash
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
    @Environment(StashState.self) private var app
    @Environment(\.modelContext) private var context
    @State private var showAdd = false
    @State private var showAssembly = false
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

    private var references: [ProjectReference] { app.shelf?.projectReferences() ?? [] }

    var body: some View {
        let shown = mine
        let title = project.title(references, unnamed: appearance.string("stash.unnamed"))
        VStack(spacing: 0) {
            LaneHead(scrolled: scrolled, fold: desk.map { LaneFold(desk: $0, lane: .center, name: title) }) {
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
                    HeaderTitle(text: Text(verbatim: title), count: Format.number(shown.count),
                                help: Text(verbatim: Format.join([title, appearance.string(project.status.key), subtitle])),
                                menuTitle: appearance.text("stash.project.menu"), menu: { menu })
                }
            } actions: {
                if confirmDelete {
                    ConfirmPill(question: hasConsumed ? "stash.project.consumedFirst" : "stash.project.deleteQuestion", yes: "stash.project.deleteAction",
                                appearance: appearance, startsAsking: true, onYes: {
                                    confirmDelete = false
                                    delete()
                                }, onNo: { confirmDelete = false }) {
                        Glyph(.trash)
                    }
                }
                SymbolButton(help: appearance.string("stash.project.addPart"), glyph: .plus) { showAdd = true }
                if hasNeed || hasReserved {
                    ConfirmPill(label: appearance.text("stash.project.consumeAction"), question: appearance.text("stash.project.consumeQuestion"),
                                yes: appearance.text("stash.project.consumeAction"),
                                holdHint: Text(verbatim: appearance.format("common.holdTo", appearance.string("stash.project.consumeAction"))),
                                showsProgress: false, onYes: {
                                    run("project.consume") { try ProjectEngine.consume(project, items: items, lines: allLines, context: context) }
                                }) { EmptyView() }
                        .disabled(shortageCount > 0)
                }
            }
            if shown.isEmpty {
                ContentPlaceholder(kind: .empty, text: appearance.text("stash.project.empty"),
                                   glyph: { Glyph(.hammer) }, action: {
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
            ItemDropAction(items: items, baskets: [], basketLines: [], projects: [project], projectLines: allLines, context: context, app: app)
                .drop(positions, on: .project(project.uid))
        }
        .onChange(of: project.name) { _, _ in context.saveLogged() }
        .onChange(of: project.number) { _, _ in context.saveLogged() }
        .onChange(of: project.note) { _, _ in context.saveLogged() }
        .onChange(of: fieldFocus) { _, now in if !now { editing = nil } }
        .sheet(isPresented: $showAdd) { AddProjectPartSheet(project: project, items: items, allLines: allLines) }
        .sheet(isPresented: $showAssembly) { AddProjectAssemblySheet(project: project, items: items, allLines: allLines, bom: bom) }
    }

    private var subtitle: String {
        let open = availability.filter { $0.state != .consumed }.count
        return shortageCount > 0 ? appearance.format("stash.project.short", Format.number(shortageCount))
            : open > 0 ? "" : appearance.string(LineState.consumed.key)
    }

    private var menu: [MenuEntry] {
        var entries: [MenuEntry] = [
            .row(MenuItem(id: "project.addPart", label: appearance.text("stash.project.addPart")) { showAdd = true }),
            .row(MenuItem(id: "project.addAssembly", label: appearance.text("stash.project.addAssembly")) { showAssembly = true }),
            .separator(id: "project.stock"),
        ]
        if hasNeed {
            entries.append(.row(MenuItem(id: "project.reserve", label: appearance.text("stash.project.reserve")) {
                run("project.reserve") { try context.change { try ProjectEngine.reserve(project, items: items, lines: allLines) } }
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
            .row(MenuItem(id: "project.status." + status.rawValue, label: Text(verbatim: appearance.string(status.key)),
                          checked: project.status == status) {
                project.status = status
                context.saveLogged()
            })
        }
        let references = self.references
        if !references.isEmpty || !project.reference.isEmpty {
            entries.append(.head(id: "project.reference", label: appearance.text("stash.project.reference")))
            entries += references.map { reference in
                .row(MenuItem(id: "project.reference." + reference.id, label: Text(verbatim: reference.label),
                              checked: project.reference == reference.id) { refer(to: reference.id) })
            }
            if !project.reference.isEmpty {
                entries.append(.row(MenuItem(id: "project.reference.none", label: appearance.text("stash.project.referenceNone")) { refer(to: "") }))
            }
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
        return LaneRow(path: MainCategory.icon(for: item?.mainCategory ?? "").path,
                       label: Text(verbatim: appearance.item(line.position, item?.name ?? "")), selected: selected,
                       count: line.state == .consumed ? Format.join([Format.number(line.qty), item?.unit ?? ""], separator: " ")
                           : short > 0 ? "\u{2212}" + Format.number(short) : nil,
                       attention: short > 0,
                       action: { app.select(line.position) }) {
            if line.state != .consumed {
                CountStepper(value: Binding(get: { line.qty }, set: { line.qty = $0; context.saveLogged() }), in: StockSteps.lineRange, label: appearance.text("stash.field.quantity"))
                RowActions {
                    RowAction(help: appearance.string("stash.project.remove"), glyph: .minus) {
                        run("project.remove") { try ProjectEngine.removeLine(line, context: context); try context.save() }
                    }
                }
            }
        }
        .help(Text(verbatim: detailText(line, item: item, short: short)))
    }

    private func detailText(_ line: ProjectLine, item: Item?, short: Int) -> String {
        var parts = [appearance.string(line.state.key)]
        if line.assemblyPosition != 0 { parts.append(appearance.format("stash.project.lineAssembly", String(line.assemblyPosition))) }
        if short > 0 {
            parts.append(appearance.format("stash.project.lineShort", Format.join([Format.number(short), item?.unit ?? ""], separator: " ")))
        } else if let item, line.state == .need {
            parts.append(appearance.format("stash.project.lineFree", Format.number(ProjectEngine.free(item, in: allLines))))
        }
        return Format.join(parts)
    }

    private func refer(to id: String) {
        app.trace("project.reference")
        project.reference = id
        context.saveLogged()
    }

    private func run(_ id: String, _ block: () throws -> Void) {
        app.trace(id)
        do { try block() } catch { app.fail(error) }
    }

    private func copy() {
        NSPasteboard.general.clearContents()
        let file = ProjectEngine.fileContent(project, items: items, lines: allLines) { appearance.string($0.key) }
        NSPasteboard.general.setString(file, forType: .string)
        app.notify(Phrase("stash.project.copied"))
    }

    private func delete() {
        guard !hasConsumed else {
            app.fail(StashError("stash.project.consumedFirst"), title: Phrase("stash.project.deleteRefused"))
            return
        }
        app.trace("project.delete")
        for line in mine { context.delete(line) }
        context.delete(project)
        context.saveLogged()
        app.workspace = .items(.all)
    }
}
