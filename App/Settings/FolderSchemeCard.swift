import AppKit
import Chrome
import Design
import Hub
import Project
import Shell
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
                        .designText(\.inkSecondary, size: Tokens.TextSize.small)
                } action: {
                    preview.toggle()
                }
                .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
                .padding(.vertical, CGFloat(Tokens.Spacing.step8))
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if preview, !paths.isEmpty {
                Text(verbatim: paths.joined(separator: "\n"))
                    .font(.face(Tokens.TextSize.small))
                    .monospaced()
                    .foregroundStyle(appearance.color(\.inkSecondary))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
                    .padding(.bottom, CGFloat(Tokens.Spacing.step8))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    static func count(_ paths: Int, appearance: Appearance) -> String {
        appearance.format(paths == 1 ? "projects.folder.preview.one" : "projects.folder.preview.other", String(paths))
    }

    static func adopt(folders: FolderConnectorState, state: SettingsState) {
        guard let url = pickFolder(from: folders.root) else { return }
        Task { report(await folders.adopt(url), state: state) }
    }

    static func clear(folders: FolderConnectorState, state: SettingsState) {
        let before = folders.scheme
        guard folders.clear() else { return report(false, state: state) }
        state.notify("projects.folder.cleared", undo: {
            folders.scheme = before
            report(folders.save(), state: state)
        })
    }

    static func pickFolder(from start: URL? = nil) -> URL? {
        let panel = NSOpenPanel()
        panel.appearance = ForeignContent.panel
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.directoryURL = start
        guard panel.runModal() == .OK else { return nil }
        return panel.url
    }

    private func save() {
        done(folders.save())
    }

    private func done(_ saved: Bool) {
        Self.report(saved, state: state)
    }

    static func report(_ saved: Bool, state: SettingsState) {
        if !saved { state.notify(SettingsKeys.failedUnknown, failed: true) }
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
                BlockNotice(kind: .warning, title: Text(verbatim: FolderRolesCard.dangling(dangling.count, appearance: appearance)))
            }
            ForEach(ProjectRole.allCases) { role in
                roleRow(role, dangling: dangling.contains(role), paths: paths, last: role == ProjectRole.allCases.last)
            }
        }
    }

    static func dangling(_ count: Int, appearance: Appearance) -> String {
        appearance.format(count == 1 ? "projects.folder.dangling.one" : "projects.folder.dangling.other", String(count))
    }

    private func roleRow(_ role: ProjectRole, dangling: Bool, paths: [String], last: Bool) -> some View {
        let current = folders.path(for: role)
        let check = appearance.text(SettingsKeys.menuCheck)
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
                [.row(MenuItem(id: "none", label: appearance.text("projects.role.none"), check: current == nil ? check : nil) {
                    done(folders.assign(role, to: nil))
                })]
                    + paths.map { path in
                        .row(MenuItem(id: path, label: Text(verbatim: path), check: current == path ? check : nil) {
                            done(folders.assign(role, to: path))
                        })
                    }
            }
        }
    }

    private func done(_ saved: Bool) {
        FolderSchemeCard.report(saved, state: state)
    }
}

struct ProjectRootValue: View {
    @Environment(\.appearance) private var appearance
    let folders: FolderConnectorState

    var body: some View {
        if let root = folders.root {
            SettingsValue(text: Text(verbatim: root.lastPathComponent), tone: \.inkSecondary)
        } else {
            SettingsValue(text: appearance.text(folders.unreachable ? "projects.folder.state.unreachable" : SettingsKeys.valueEmpty),
                          tone: folders.unreachable ? \.signal : \.inkTertiary)
        }
    }
}

struct SchemeFolderEditor: View {
    @Environment(\.appearance) private var appearance
    let folders: FolderConnectorState
    let line: SchemeLine
    let done: (Bool) -> Void
    @State private var name = ""
    @State private var hovering = false
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            Color.clear.frame(width: CGFloat(Tokens.Size.indentStep * Double(min(line.level, Tokens.Count.treeIndentMax))), height: 0)
            Glyph(.folder, size: Tokens.Spacing.step16)
                .foregroundStyle(appearance.color(\.inkSecondary))
            TextField(text: $name) { appearance.text("projects.folder.name") }
                .textFieldStyle(.plain)
                .focused($focused)
                .font(.face(Tokens.TextSize.body))
                .foregroundStyle(appearance.color(\.ink))
                .autocorrectionDisabled()
                .onSubmit { commit() }
                .onChange(of: focused) { _, now in if !now { commit() } }
        }
        .overlay(alignment: .trailing) {
            if hovering || focused {
                HStack(spacing: CGFloat(Tokens.Spacing.step4)) {
                    small("projects.folder.child", .plus) { done(folders.add(under: line.folder.id, name: appearance.string("projects.folder.newName"))) }
                    small("projects.folder.outdent", .reply) { done(folders.outdent(line.folder.id)) }
                    small("projects.folder.indent", .forward) { done(folders.indent(line.folder.id)) }
                    small("projects.folder.remove", .trash) { done(folders.remove(line.folder.id)) }
                }
                .padding(.leading, CGFloat(Tokens.Spacing.step8))
                .background(appearance.color(\.lane))
            }
        }
        .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
        .frame(height: CGFloat(Tokens.Spacing.step28))
        .onHover { hovering = $0 }
        .onAppear { name = line.folder.name }
        .onChange(of: line.folder.name) { _, now in name = now }
    }

    private func small(_ key: String, _ glyph: Icon, action: @escaping () -> Void) -> some View {
        SymbolButton(help: appearance.string(key), glyph: glyph, side: Tokens.Spacing.step24, ringed: false, hover: .fill, action: action)
    }

    private func commit() {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: CharacterSet(charactersIn: FolderSchemeEngine.separator)).joined(separator: " ")
        guard !clean.isEmpty else {
            name = line.folder.name
            return
        }
        if clean != line.folder.name { done(folders.rename(line.folder.id, to: clean)) }
    }
}
