import AppKit
import SwiftData
import SwiftUI

struct ProjectView: View {
    @Bindable var project: Project
    let items: [Item]
    let allLines: [ProjectLine]
    let bom: [BomLine]

    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @State private var showAdd = false
    @State private var showAssembly = false
    @State private var confirmConsume = false
    @State private var confirmDelete = false

    private var availability: [LineAvailability] { ProjectEngine.availability(of: project, items: items, lines: allLines) }
    private var mine: [ProjectLine] { ProjectEngine.lines(of: project, in: allLines) }
    private var shortageCount: Int { availability.filter { $0.shortage > 0 }.count }
    private var hasNeed: Bool { mine.contains { $0.state == .need } }
    private var hasReserved: Bool { mine.contains { $0.state == .reserved } }
    private var hasConsumed: Bool { mine.contains { $0.state == .consumed } }

    var body: some View {
        VStack(spacing: 0) {
            LaneHeader(title: project.title, subtitle: subtitle) {
                Menu {
                    Button("Teil hinzufügen …") { showAdd = true }
                    Button("Baugruppe hinzufügen …") { showAssembly = true }
                    Divider()
                    Button("Liste kopieren") { copy() }
                    Button("Projekt löschen …", role: .destructive) { confirmDelete = true }
                } label: {
                    Image(systemName: "ellipsis").font(.system(size: 13)).foregroundStyle(Tok.C.ink2)
                        .frame(width: Tok.Space.step28, height: Tok.Space.step28)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
            }
            details
            if mine.isEmpty {
                VStack(spacing: Tok.Space.step8) {
                    Image(systemName: "hammer").font(.system(size: 24, weight: .light)).foregroundStyle(Tok.C.mark)
                    Text("Das Projekt hat noch keine Teile").font(.alfaBodyMedium).foregroundStyle(Tok.C.ink)
                    HStack(spacing: Tok.Space.step8) {
                        Button("Teil hinzufügen") { showAdd = true }.buttonStyle(.alfa(.secondary))
                        Button("Baugruppe hinzufügen") { showAssembly = true }.buttonStyle(.alfa(.secondary))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(mine) { line in row(line) }
                    }
                    .padding(.horizontal, Tok.Space.step8)
                }
                actions
            }
        }
        .itemDropTarget { positions in
            StashDropper(items: items, baskets: [], basketLines: [], projects: [project], projectLines: allLines, context: context, app: app)
                .drop(positions, on: .project(project.uid))
        }
        .onChange(of: project.name) { _, _ in context.saveLogged() }
        .onChange(of: project.number) { _, _ in context.saveLogged() }
        .onChange(of: project.note) { _, _ in context.saveLogged() }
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
        return "\(mine.count) Zeilen" + (shortageCount > 0 ? " · \(shortageCount) mit Mangel" : (open > 0 ? "" : " · verbraucht"))
    }

    private var details: some View {
        VStack(spacing: Tok.Space.step8) {
            HStack(spacing: Tok.Space.step8) {
                TextField("Projektname", text: $project.name).alfaField().help(project.name)
                TextField("Nummer", text: $project.number).alfaField().frame(width: 110).help(project.number)
            }
            HStack(spacing: Tok.Space.step8) {
                Picker("Status", selection: Binding(get: { project.status }, set: { project.status = $0; context.saveLogged() })) {
                    ForEach(ProjectStatus.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
        .padding(Tok.Space.step12)
    }

    private func row(_ line: ProjectLine) -> some View {
        let item = items.first { $0.position == line.position }
        let entry = availability.first { $0.position == line.position && $0.assemblyPosition == line.assemblyPosition && $0.state == line.state }
        let short = entry?.shortage ?? 0
        return HStack(spacing: Tok.Space.step8) {
            if let item { ItemThumbnail(item: item, size: 28) }
            VStack(alignment: .leading, spacing: 0) {
                Text("#\(line.position) \(item?.name ?? "(nicht vorhanden)")").font(.alfaBody).foregroundStyle(Tok.C.ink).lineLimit(1)
                    .help(item?.name ?? "")
                Text(detailText(line, item: item, short: short)).font(.alfaSmall).foregroundStyle(short > 0 ? Tok.C.signal : Tok.C.ink3).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if line.state == .consumed {
                Text(StashText.join([StashText.grouped(line.qty), item?.unit ?? ""], separator: " ")).font(.alfaBody).monospacedDigit()
                    .foregroundStyle(Tok.C.ink3).lineLimit(1).fixedSize()
            } else {
                QuantityStepper(value: Binding(get: { line.qty }, set: { line.qty = max(1, $0); context.saveLogged() }))
                AlfaIconButton(symbol: "minus.circle", help: "Aus dem Projekt nehmen", tint: Tok.C.signal) {
                    run("project.remove") { try ProjectEngine.removeLine(line, context: context); try context.save() }
                }
            }
        }
        .padding(.horizontal, Tok.Space.step8)
        .frame(minHeight: Tok.Space.step40)
        .contentShape(Rectangle())
        .rowBackground(selected: app.selectedPosition == line.position)
        .onTapGesture { app.select(line.position) }
        .accessibilityAddTraits(.isButton)
    }

    private func detailText(_ line: ProjectLine, item: Item?, short: Int) -> String {
        var parts = [line.state.title]
        if line.assemblyPosition != 0 { parts.append("Baugruppe #\(line.assemblyPosition)") }
        if short > 0 { parts.append("es fehlen \(StashText.grouped(short)) \(item?.unit ?? "")") }
        else if let item, line.state == .need { parts.append("frei \(ProjectEngine.free(item, in: allLines))") }
        return parts.joined(separator: " · ")
    }

    private var actions: some View {
        HStack(spacing: Tok.Space.step8) {
            if hasNeed {
                Button("Reservieren") { run("project.reserve") { try ProjectEngine.reserve(project, items: items, lines: allLines); try context.save() } }
                    .buttonStyle(.alfa(.secondary))
            }
            if hasReserved {
                Button("Freigeben") { ProjectEngine.release(project, lines: allLines); context.saveLogged() }.buttonStyle(.alfa(.quiet))
            }
            Spacer(minLength: 0)
            if hasConsumed {
                Button("Zurückbuchen") { run("project.revert") { try ProjectEngine.revert(project, items: items, lines: allLines, context: context) } }
                    .buttonStyle(.alfa(.secondary))
            }
            if hasNeed || hasReserved {
                Button("Verbrauchen …") { confirmConsume = true }.buttonStyle(.alfa(.primary)).disabled(shortageCount > 0)
            }
        }
        .padding(Tok.Space.step12)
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
    let project: Project
    let items: [Item]
    let allLines: [ProjectLine]
    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var selected: Int?
    @State private var qty = 1

    var body: some View {
        VStack(alignment: .leading, spacing: Tok.Space.step12) {
            Text("Teil für „\(project.name)“").font(.alfaTitle).foregroundStyle(Tok.C.ink)
            ItemPickList(items: items, excluded: [], selected: $selected)
            Stepper("Menge: \(qty)", value: $qty, in: 1...100_000).font(.alfaBody)
            HStack {
                Spacer()
                Button("Fertig") { dismiss() }.buttonStyle(.alfa(.quiet)).keyboardShortcut(.cancelAction)
                Button("Hinzufügen") {
                    guard let selected else { return }
                    app.trace("project.addpart")
                    do { try ProjectEngine.addItem(to: project, position: selected, qty: qty, lines: allLines, context: context); context.saveLogged() }
                    catch { app.fail(error) }
                }
                .buttonStyle(.alfa(.primary)).keyboardShortcut(.defaultAction).disabled(selected == nil)
            }
        }
        .padding(Tok.Space.step20)
        .frame(width: 460, height: 520)
    }
}

struct AddProjectAssemblySheet: View {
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
        VStack(alignment: .leading, spacing: Tok.Space.step12) {
            Text("Baugruppe für „\(project.name)“").font(.alfaTitle).foregroundStyle(Tok.C.ink)
            if assemblies.isEmpty {
                Text("Noch keine Baugruppe").font(.alfaBody).foregroundStyle(Tok.C.ink3)
                    .frame(maxWidth: .infinity, minHeight: 120, alignment: .center)
            } else {
                ItemPickList(items: assemblies, excluded: [], selected: $selected)
                Stepper("Anzahl: \(count)", value: $count, in: 1...10_000).font(.alfaBody)
            }
            HStack {
                Spacer()
                Button("Fertig") { dismiss() }.buttonStyle(.alfa(.quiet)).keyboardShortcut(.cancelAction)
                Button("Teile übernehmen") {
                    guard let selected, let parent = items.first(where: { $0.position == selected }) else { return }
                    app.trace("project.addassembly")
                    do { try ProjectEngine.addAssembly(to: project, parent: parent, count: count, bom: bom, items: items, lines: allLines, context: context); context.saveLogged() }
                    catch { app.fail(error) }
                }
                .buttonStyle(.alfa(.primary)).keyboardShortcut(.defaultAction).disabled(selected == nil)
            }
        }
        .padding(Tok.Space.step20)
        .frame(width: 460, height: 520)
    }
}
