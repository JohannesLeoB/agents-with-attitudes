import Chrome
import Design
import Stash
import SwiftUI

public struct SyncSheet: View {
    @Environment(\.appearance) private var appearance
    let shelf: DatasetShelf
    let id: String
    let close: () -> Void
    @State private var keepLocal: Set<FieldKey> = []
    @State private var archiveGone = false
    @State private var revive = true
    @State private var unfolded: Set<String> = []

    public init(shelf: DatasetShelf, id: String, close: @escaping () -> Void) {
        self.shelf = shelf
        self.id = id
        self.close = close
    }

    private var link: DatasetLink? { shelf.link(of: id) }

    private var status: SyncStatus? { shelf.status[id] }

    private var plan: SyncPlan? { shelf.plan(of: id) }

    private var sourceName: String { link?.kindTitle ?? appearance.string("stash.syncSheet.source") }

    public var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.step16) {
            head
            content
            Spacer(minLength: 0)
            footer
        }
        .font(.face(Tokens.TextSize.body))
        .foregroundStyle(appearance.color(\.ink))
        .padding(Tokens.Spacing.step20)
        .frame(minWidth: CGFloat(Tokens.Size.sheetWideWidth), minHeight: CGFloat(Tokens.Size.sheetWideHeight))
        .onAppear { start() }
        .onDisappear { shelf.dismiss(id) }
    }

    private var head: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.step4) {
            Text(appearance.format("stash.syncSheet.title", link?.tableName.isEmpty == false ? link?.tableName ?? "" : sourceName))
                .font(.face(Tokens.TextSize.title, weight: Tokens.Weight.medium))
            Text(StashText.join([link?.title ?? "", appearance.string("stash.syncSheet.lead")]))
                .foregroundStyle(appearance.color(\.inkTertiary))
        }
    }

    @ViewBuilder
    private var content: some View {
        if let status, status.isPulling {
            HStack(spacing: Tokens.Spacing.step12) {
                ProgressView().controlSize(.small)
                Text(status.hint(appearance) ?? "").foregroundStyle(appearance.color(\.inkSecondary))
            }
        } else if let plan, !plan.isEmpty {
            ScrollView { sections(plan) }
        } else if let hint = status?.hint(appearance) {
            Text(hint).foregroundStyle(appearance.color(\.inkSecondary))
        } else {
            appearance.text("stash.syncSheet.current").foregroundStyle(appearance.color(\.inkSecondary))
        }
    }

    private func sections(_ plan: SyncPlan) -> some View {
        let plain = plan.changes.filter { !$0.conflict }
        let conflicts = plan.conflicts
        return VStack(alignment: .leading, spacing: Tokens.Spacing.step16) {
            if !plan.added.isEmpty {
                block("added", count: plan.added.count) {
                    ForEach(plan.added) { row in line(row.title, detail: row.key) }
                }
            }
            if !plain.isEmpty {
                block("changed", count: Set(plain.map(\.position)).count) {
                    ForEach(plain) { change in
                        line(position(change.position, change.name),
                             detail: appearance.format("stash.syncSheet.change", change.column, shown(change.local), shown(change.incoming)))
                    }
                }
            }
            if !conflicts.isEmpty {
                block("conflicts", count: conflicts.count, folds: false) {
                    ForEach(conflicts) { change in
                        HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.step12) {
                            line(position(change.position, change.name),
                                 detail: appearance.format("stash.syncSheet.conflict", change.column, shown(change.local), sourceName, shown(change.incoming)))
                            Toggle(isOn: kept(change.id)) { appearance.text("stash.syncSheet.keepLocal") }.toggleStyle(.checkbox).fixedSize()
                        }
                    }
                }
            }
            if !plan.gone.isEmpty {
                block("gone", count: plan.gone.count) {
                    Toggle(isOn: $archiveGone) { appearance.text("stash.syncSheet.archive") }.toggleStyle(.checkbox)
                } rows: {
                    ForEach(plan.gone) { row in line(position(row.position, row.name), detail: row.key) }
                }
            }
            if !plan.back.isEmpty {
                block("back", count: plan.back.count) {
                    Toggle(isOn: $revive) { appearance.text("stash.syncSheet.revive") }.toggleStyle(.checkbox)
                } rows: {
                    ForEach(plan.back) { row in line(position(row.position, row.name), detail: row.key) }
                }
            }
            if !plan.renamed.isEmpty || !plan.newColumns.isEmpty || !plan.missingColumns.isEmpty {
                block("columns", count: plan.renamed.count + plan.newColumns.count + plan.missingColumns.count) {
                    ForEach(plan.renamed) { rename in
                        line(appearance.format("stash.syncSheet.rename", rename.from, rename.to), detail: appearance.string("stash.syncSheet.renamed"))
                    }
                    ForEach(plan.newColumns, id: \.self) { name in line(name, detail: appearance.string("stash.syncSheet.newColumn")) }
                    ForEach(plan.missingColumns, id: \.self) { name in line(name, detail: appearance.string("stash.syncSheet.missingColumn")) }
                }
            }
            if !plan.unloaded.isEmpty {
                block("unloaded", count: plan.unloaded.count) {
                    ForEach(plan.unloaded, id: \.self) { name in
                        line(name, detail: appearance.string("stash.syncSheet.unloadedLine"))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func block<Content: View>(_ id: String, count: Int, folds: Bool = true, @ViewBuilder content: () -> Content) -> some View {
        block(id, count: count, folds: folds, choices: { EmptyView() }, rows: content)
    }

    private func block<Choices: View, Rows: View>(_ id: String, count: Int, folds: Bool = true, @ViewBuilder choices: () -> Choices,
                                                  @ViewBuilder rows: () -> Rows) -> some View {
        let open = !folds || unfolded.contains(id)
        let label = Text(verbatim: "\(title(id)) \u{00B7} \(StashText.grouped(count))")
            .font(.face(Tokens.TextSize.small, weight: Tokens.Weight.medium)).foregroundStyle(appearance.color(\.inkTertiary))
        return VStack(alignment: .leading, spacing: Tokens.Spacing.step8) {
            if folds {
                Disclosure(open: open, help: appearance.string(open ? "stash.syncSheet.fold" : "stash.syncSheet.unfold")) { label } action: {
                    if unfolded.contains(id) { unfolded.remove(id) } else { unfolded.insert(id) }
                }
            } else {
                label
            }
            choices()
            if open { VStack(alignment: .leading, spacing: Tokens.Spacing.step4) { rows() } }
        }
    }

    private func title(_ id: String) -> String {
        switch id {
        case "gone", "back": appearance.format("stash.syncSheet." + id, sourceName)
        default: appearance.string("stash.syncSheet." + id)
        }
    }

    private func position(_ number: Int, _ name: String) -> String {
        appearance.format("stash.syncSheet.position", String(number), name)
    }

    private func line(_ title: String, detail: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.step12) {
            Text(title).lineLimit(1).frame(minWidth: CGFloat(Tokens.Size.columnWide), alignment: .leading)
            Text(detail).foregroundStyle(appearance.color(\.inkTertiary)).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func shown(_ value: String) -> String {
        value.isEmpty ? appearance.string("stash.syncSheet.empty") : appearance.format("stash.syncSheet.quoted", value)
    }

    private func kept(_ key: FieldKey) -> Binding<Bool> {
        Binding(get: { keepLocal.contains(key) }, set: { on in
            if on { keepLocal.insert(key) } else { keepLocal.remove(key) }
        })
    }

    private var footer: some View {
        HStack(spacing: Tokens.Spacing.step12) {
            if let failure {
                Text(failure).foregroundStyle(appearance.color(\.signal)).lineLimit(2)
            } else {
                Text(standText).foregroundStyle(appearance.color(\.inkTertiary)).lineLimit(1)
            }
            Spacer()
            if shelf.canUndo(id) {
                Button { shelf.undo(id) } label: { appearance.text("stash.syncSheet.undo") }
            }
            Button { Task { await shelf.pull(id) } } label: { appearance.text("stash.syncSheet.again") }
            Button { close() } label: { appearance.text("text.common.cancel") }
                .keyboardShortcut(.cancelAction)
            Button {
                if shelf.apply(id, choices: SyncChoices(keepLocal: keepLocal, archiveGone: archiveGone, revive: revive)) { close() }
            } label: {
                appearance.text("stash.syncSheet.apply")
            }
            .keyboardShortcut(.defaultAction)
            .disabled(plan?.isEmpty ?? true)
        }
    }

    private var failure: String? {
        guard case .failed = status, let plan, !plan.isEmpty else { return nil }
        return status?.hint(appearance)
    }

    private var standText: String {
        if let plan {
            return appearance.format("stash.syncSheet.stand", sourceName, SyncStatus.clock(plan.fetched), StashText.grouped(plan.rows))
        }
        let checkpoint = shelf.checkpoint(of: id)
        guard let last = checkpoint.lastPull else { return "" }
        return appearance.format("stash.syncSheet.stand", sourceName, SyncStatus.clock(last), StashText.grouped(checkpoint.rows))
    }

    private func start() {
        if plan == nil { Task { await shelf.pull(id) } } else { shelf.recheck(id) }
    }
}
