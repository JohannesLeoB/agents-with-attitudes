import SwiftUI

public struct SyncSheet: View {
    let shelf: StashShelf
    let id: String
    let close: () -> Void
    @State private var keepLocal: Set<FieldKey> = []
    @State private var archiveGone = false
    @State private var revive = true

    private let limit = 300

    public init(shelf: StashShelf, id: String, close: @escaping () -> Void) {
        self.shelf = shelf
        self.id = id
        self.close = close
    }

    private var link: DatasetLink? { shelf.link(of: id) }

    private var status: SyncStatus? { shelf.status[id] }

    private var plan: SyncPlan? { shelf.plan(of: id) }

    private var sourceName: String { link?.kindTitle ?? "Quelle" }

    public var body: some View {
        VStack(alignment: .leading, spacing: Tok.Space.step16) {
            head
            content
            Spacer(minLength: 0)
            footer
        }
        .font(.alfaBody)
        .foregroundStyle(Tok.C.ink)
        .padding(Tok.Space.step20)
        .frame(minWidth: 720, minHeight: 560)
        .onAppear { start() }
        .onDisappear { shelf.dismiss(id) }
    }

    private var head: some View {
        VStack(alignment: .leading, spacing: Tok.Space.step4) {
            Text("Abgleich mit \(link?.tableName.isEmpty == false ? link?.tableName ?? "" : sourceName)")
                .font(.alfa(18, weight: Tok.Weight.medium))
            Text(StashText.join([link?.title ?? "", "Die Quelle führt, nichts wird zurückgeschrieben."]))
                .foregroundStyle(Tok.C.ink3)
        }
    }

    @ViewBuilder
    private var content: some View {
        if let status, status.isPulling {
            HStack(spacing: Tok.Space.step12) {
                ProgressView().controlSize(.small)
                Text(status.hint ?? "").foregroundStyle(Tok.C.ink2)
            }
        } else if let plan, !plan.isEmpty {
            ScrollView { sections(plan) }
        } else if let hint = status?.hint {
            Text(hint).foregroundStyle(Tok.C.ink2)
        } else {
            Text("Alles auf Stand. Die Quelle bringt nichts Neues.").foregroundStyle(Tok.C.ink2)
        }
    }

    private func sections(_ plan: SyncPlan) -> some View {
        let plain = plan.changes.filter { !$0.conflict }
        let conflicts = plan.conflicts
        return VStack(alignment: .leading, spacing: Tok.Space.step16) {
            if !plan.added.isEmpty {
                block("Neu", count: plan.added.count) {
                    ForEach(plan.added.prefix(limit)) { row in line(row.title, detail: row.key) }
                    more(plan.added.count)
                }
            }
            if !plain.isEmpty {
                block("Geändert", count: Set(plain.map(\.position)).count) {
                    ForEach(plain.prefix(limit)) { change in
                        line("Pos \(change.position) \(change.name)", detail: "\(change.column): \(shown(change.local)) \u{2192} \(shown(change.incoming))")
                    }
                    more(plain.count)
                }
            }
            if !conflicts.isEmpty {
                block("Lokal geändert \u{2013} Quelle überschreibt", count: conflicts.count) {
                    ForEach(conflicts.prefix(limit)) { change in
                        HStack(alignment: .firstTextBaseline, spacing: Tok.Space.step12) {
                            line("Pos \(change.position) \(change.name)",
                                 detail: "\(change.column): lokal \(shown(change.local)) \u{00B7} \(sourceName) \(shown(change.incoming))")
                            Toggle("lokal behalten", isOn: kept(change.id)).toggleStyle(.checkbox).fixedSize()
                        }
                    }
                    more(conflicts.count)
                }
            }
            if !plan.gone.isEmpty {
                block("In \(sourceName) entfernt", count: plan.gone.count) {
                    Toggle("archivieren", isOn: $archiveGone).toggleStyle(.checkbox)
                    ForEach(plan.gone.prefix(limit)) { row in line("Pos \(row.position) \(row.name)", detail: row.key) }
                    more(plan.gone.count)
                }
            }
            if !plan.back.isEmpty {
                block("Wieder in \(sourceName)", count: plan.back.count) {
                    Toggle("wieder aktivieren", isOn: $revive).toggleStyle(.checkbox)
                    ForEach(plan.back.prefix(limit)) { row in line("Pos \(row.position) \(row.name)", detail: row.key) }
                    more(plan.back.count)
                }
            }
            if !plan.renamed.isEmpty || !plan.newColumns.isEmpty || !plan.missingColumns.isEmpty {
                block("Spalten", count: plan.renamed.count + plan.newColumns.count + plan.missingColumns.count) {
                    ForEach(plan.renamed) { rename in line("\(rename.from) \u{2192} \(rename.to)", detail: "umbenannt, Zuordnung folgt") }
                    ForEach(plan.newColumns, id: \.self) { name in line(name, detail: "neu, noch nicht zugeordnet") }
                    ForEach(plan.missingColumns, id: \.self) { name in line(name, detail: "fehlt in der Quelle") }
                }
            }
            if !plan.unloaded.isEmpty {
                block("Anhänge nicht geladen", count: plan.unloaded.count) {
                    ForEach(plan.unloaded.prefix(limit), id: \.self) { name in
                        line(name, detail: "ließ sich nicht laden, die Zeile wird trotzdem übernommen")
                    }
                    more(plan.unloaded.count)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func block<Content: View>(_ title: String, count: Int, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Tok.Space.step8) {
            Text("\(title) \u{00B7} \(StashText.grouped(count))").font(.alfaSmallMedium).foregroundStyle(Tok.C.ink3)
            VStack(alignment: .leading, spacing: Tok.Space.step4) { content() }
        }
    }

    private func line(_ title: String, detail: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Tok.Space.step12) {
            Text(title).lineLimit(1).frame(minWidth: 180, alignment: .leading)
            Text(detail).foregroundStyle(Tok.C.ink3).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private func more(_ count: Int) -> some View {
        if count > limit { Text("\u{2026} und \(StashText.grouped(count - limit)) weitere").foregroundStyle(Tok.C.ink3) }
    }

    private func shown(_ value: String) -> String { value.isEmpty ? "leer" : "\u{201E}\(value)\u{201C}" }

    private func kept(_ key: FieldKey) -> Binding<Bool> {
        Binding(get: { keepLocal.contains(key) }, set: { on in
            if on { keepLocal.insert(key) } else { keepLocal.remove(key) }
        })
    }

    private var footer: some View {
        HStack(spacing: Tok.Space.step12) {
            Text(standText).foregroundStyle(Tok.C.ink3).lineLimit(1)
            Spacer()
            if shelf.canUndo(id) {
                Button("Letzten Abgleich rückgängig") { shelf.undo(id) }
                    .disabled(status?.isPulling ?? false)
            }
            Button("Neu abgleichen") { Task { await shelf.pull(id) } }
                .disabled(status?.isPulling ?? false)
            Button("Abbrechen") { close() }
                .keyboardShortcut(.cancelAction)
            Button("Übernehmen") {
                if shelf.apply(id, choices: SyncChoices(keepLocal: keepLocal, archiveGone: archiveGone, revive: revive)) { close() }
            }
            .keyboardShortcut(.defaultAction)
            .disabled((plan?.isEmpty ?? true) || (status?.isPulling ?? false))
        }
    }

    private var standText: String {
        if let plan {
            return "Stand \(sourceName) \(SyncStatus.clock(plan.fetched)) \u{00B7} \(StashText.grouped(plan.rows)) Zeilen"
        }
        let stand = shelf.stand(of: id)
        guard let last = stand.lastPull else { return "" }
        return "Stand \(sourceName) \(SyncStatus.clock(last)) \u{00B7} \(StashText.grouped(stand.rows)) Zeilen"
    }

    private func start() {
        guard plan == nil else {
            shelf.recheck(id)
            return
        }
        switch status {
        case .none, .idle: Task { await shelf.pull(id) }
        default: break
        }
    }
}
