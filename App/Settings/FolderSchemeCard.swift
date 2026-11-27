import AppKit
import Chrome
import Core
import Design
import Hub
import Project
import Shell
import Stash
import SwiftUI

struct FolderSchemeCard: View {
    @Environment(\.appearance) private var appearance
    let folders: FolderConnectorState
    let state: SettingsState
    @State private var preview = false

    var body: some View {
        @Bindable var folders = folders
        let paths = folders.paths
        VStack(spacing: 0) {
            if folders.unreadable {
                Notice(kind: .failure, title: appearance.text(SettingsState.unreadableKey))
            }
            BlockNote(text: appearance.text("projects.folder.scheme.note"))
            FieldRow(label: appearance.text("projects.folder.pattern"), sub: appearance.text("projects.folder.pattern.sub")) {
                ValueField(text: $folders.scheme.rootPattern, labelKey: "projects.folder.pattern",
                           prompt: appearance.text("projects.folder.pattern.prompt"), fit: .middle, onEnd: save)
            }
            FieldRow(label: appearance.text("projects.folder.facts"), sub: appearance.text("projects.folder.facts.sub")) {
                ValueField(text: $folders.scheme.factsFile, labelKey: "projects.folder.facts", prompt: Text(verbatim: FolderScheme.factsFileDefault),
                           fit: .middle, onEnd: save)
            }
            FieldRow(label: appearance.text("projects.folder.leads"), sub: appearance.text("projects.folder.leads.sub"), line: false) {
                ValueField(text: $folders.scheme.leadFolder, labelKey: "projects.folder.leads", prompt: Text(verbatim: FolderScheme.leadFolderDefault),
                           fit: .middle, onEnd: save)
            }
            BlockHead(key: "projects.folder.tree")
            if folders.lines.isEmpty {
                BlockNote(text: appearance.text("projects.folder.tree.empty"))
            }
            ForEach(folders.lines) { line in
                SchemeFolderEditor(folders: folders, line: line, done: done)
            }
            if !paths.isEmpty {
                Disclosure(open: preview, help: appearance.string(preview ? "settings.scheme.preview.hide" : "settings.scheme.preview.show")) {
                    Text(verbatim: appearance.format("settings.scheme.preview", FolderSchemeCard.count(paths.count, appearance: appearance)))
                        .designText(\.inkSecondary, Tokens.TextStyle.caption)
                } action: {
                    preview.toggle()
                }
                .padding(.horizontal, Raster.markEdge)
                .padding(.vertical, Raster.contentTop)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if preview, !paths.isEmpty {
                ListingBlock(lines: paths)
            }
        }
    }

    static func count(_ paths: Int, appearance: Appearance) -> String {
        appearance.count("projects.folder.preview", paths)
    }

    static func adopt(folders: FolderConnectorState, state: SettingsState, appearance: Appearance) {
        guard let url = pickFolder(from: folders.root) else { return }
        let before = folders.scheme
        Task {
            do {
                try await folders.adopt(url)
            } catch let failure as SchemeAdoptFailure {
                Log.failure("SchemeNotAdopted", detail: failure.detail)
                return state.notify(failure.key, name: url.lastPathComponent, failed: true)
            } catch {
                Log.failure("SchemeNotAdopted", detail: String(describing: error))
                return state.notify("projects.folder.adoptFailed", name: url.lastPathComponent, failed: true)
            }
            state.notify("projects.folder.adopted", name: url.lastPathComponent, undo: {
                run(state: state, appearance: appearance) { try folders.restore(before) }
            })
        }
    }

    static func clear(folders: FolderConnectorState, state: SettingsState, appearance: Appearance) {
        let before = folders.scheme
        do { try folders.clear() } catch { return fail(error, state: state, appearance: appearance) }
        state.notify("projects.folder.cleared", undo: {
            run(state: state, appearance: appearance) { try folders.restore(before) }
        })
    }

    static func pickFolder(from start: URL? = nil) -> URL? {
        FilePick.folder(from: start)
    }

    private func save() {
        Self.run(state: state, appearance: appearance) { try folders.save() }
    }

    private func done(_ work: () throws -> Void) {
        Self.run(state: state, appearance: appearance, work)
    }

    static func run(state: SettingsState, appearance: Appearance, _ work: () throws -> Void) {
        do { try work() } catch { fail(error, state: state, appearance: appearance) }
    }

    static func fail(_ error: any Error, state: SettingsState, appearance: Appearance) {
        state.fail(appearance.say(Phrase(error)))
    }

    static func report(_ saved: Bool, state: SettingsState) {
        if !saved { state.failed() }
    }
}

struct FolderRolesCard: View {
    @Environment(\.appearance) private var appearance
    let folders: FolderConnectorState
    let state: SettingsState

    var body: some View {
        let dangling = folders.dangling
        let paths = folders.paths
        VStack(spacing: 0) {
            BlockNote(text: appearance.text("projects.folder.roles.note"))
            if !dangling.isEmpty {
                Notice(kind: .warning, title: Text(verbatim: FolderRolesCard.dangling(dangling.count, appearance: appearance)))
            }
            ForEach(ProjectRole.allCases) { role in
                roleRow(role, dangling: dangling.contains(role), paths: paths, last: role == ProjectRole.allCases.last)
            }
        }
    }

    static func dangling(_ count: Int, appearance: Appearance) -> String {
        appearance.count("projects.folder.dangling", count)
    }

    private func roleRow(_ role: ProjectRole, dangling: Bool, paths: [String], last: Bool) -> some View {
        let current = folders.path(for: role)
        let label: Text = switch current {
        case .some(let path) where dangling: Text(verbatim: appearance.format("projects.folder.role.missing", path))
        case .some(let path): Text(verbatim: path)
        case .none: appearance.text("projects.role.none")
        }
        return FieldRow(label: appearance.text(role.key), line: !last) {
            if dangling {
                Glyph(.alert).foregroundStyle(appearance.color(\.signal))
            }
            ChoiceButton(label: label, truncation: .middle) {
                [.row(MenuItem(id: "none", label: appearance.text("projects.role.none"), checked: current == nil) {
                    done { try folders.assign(role, to: nil) }
                })]
                    + paths.map { path in
                        .row(MenuItem(id: path, label: Text(verbatim: path), checked: current == path) {
                            done { try folders.assign(role, to: path) }
                        })
                    }
            }
        }
    }

    private func done(_ work: () throws -> Void) {
        FolderSchemeCard.run(state: state, appearance: appearance, work)
    }
}

struct ProjectRootValue: View {
    @Environment(\.appearance) private var appearance
    let folders: FolderConnectorState

    var body: some View {
        if let root = folders.root {
            ValueText(text: Text(verbatim: root.lastPathComponent), tone: \.inkSecondary)
        } else {
            ValueText(text: appearance.text(folders.unreachable ? "projects.folder.state.unreachable" : SettingsKeys.valueEmpty),
                          tone: folders.unreachable ? \.signal : \.inkTertiary)
        }
    }
}

struct SchemeFolderEditor: View {
    @Environment(\.appearance) private var appearance
    let folders: FolderConnectorState
    let line: SchemeLine
    let done: (() throws -> Void) -> Void
    @State private var name = ""
    @FocusState private var focused: Bool

    var body: some View {
        TreeField(level: line.level, glyph: .folder, keepsTrailing: focused) {
            EntryField(text: $name, prompt: nil, labelKey: "projects.folder.name", focus: $focused, equals: true) { commit() }
                .onChange(of: focused) { _, now in if !now { commit() } }
        } trailing: {
            small("projects.folder.child", .plus) { done { try folders.add(under: line.folder.id, name: appearance.string("projects.folder.newName")) } }
            small("projects.folder.outdent", .reply) { done { try folders.outdent(line.folder.id) } }
            small("projects.folder.indent", .forward) { done { try folders.indent(line.folder.id) } }
            small("shell.action.remove", .trash) { done { try folders.remove(line.folder.id) } }
        }
        .padding(.horizontal, Raster.listInset)
        .onAppear { name = line.folder.name }
        .onChange(of: line.folder.name) { _, now in name = now }
    }

    private func small(_ key: String, _ glyph: Icon, action: @escaping () -> Void) -> some View {
        RowAction(help: appearance.string(key), glyph: glyph, action: action)
    }

    private func commit() {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: CharacterSet(charactersIn: FolderSchemeEngine.separator)).joined(separator: " ")
        guard !clean.isEmpty else {
            name = line.folder.name
            return
        }
        if clean != line.folder.name { done { try folders.rename(line.folder.id, to: clean) } }
    }
}
