import AppKit
import Chrome
import Design
import Hub
import Project
import Shell
import SwiftUI

struct FolderConnectorCard: View {
    @Environment(\.appearance) private var appearance
    let folders: FolderConnectorState
    let state: SettingsState

    var body: some View {
        @Bindable var folders = folders
        let dangling = folders.dangling
        VStack(spacing: 0) {
            CardHero(title: appearance.string("settings.section.projectFolder"), sub: appearance.text("projects.folder.use"),
                     mark: String(appearance.string("settings.section.projectFolder").prefix(1)))
                .padding(CGFloat(Tokens.Spacing.step16))
            SettingsRow(label: appearance.text("settings.row.state")) {
                ConnectionStatus(state: status, label: appearance.text(statusKey))
            }
            SettingsRow(label: appearance.text("projects.folder.root"), sub: folders.root.map { Text(verbatim: $0.path) }) {
                ProjectRootValue(folders: folders)
                TextButton(label: appearance.text("projects.folder.choose"), kind: .neutral) { chooseRoot() }
                if folders.root != nil {
                    TextButton(label: appearance.text("projects.folder.forget"), kind: .plain) { folders.forget() }
                }
            }
            BlockHead(key: "projects.folder.scheme")
            BlockNote(text: appearance.text("projects.folder.scheme.note"))
            SettingsRow(label: appearance.text("projects.folder.pattern"), sub: appearance.text("projects.folder.pattern.sub")) {
                ValueField(text: $folders.scheme.rootPattern, labelKey: "projects.folder.pattern",
                           prompt: appearance.text("projects.folder.pattern.prompt"), onEnd: save)
            }
            SettingsRow(label: appearance.text("projects.folder.facts"), sub: appearance.text("projects.folder.facts.sub")) {
                ValueField(text: $folders.scheme.factsFile, labelKey: "projects.folder.facts", prompt: Text(verbatim: FolderScheme.factsFileDefault),
                           onEnd: save)
            }
            SettingsRow(label: appearance.text("projects.folder.leads"), sub: appearance.text("projects.folder.leads.sub")) {
                ValueField(text: $folders.scheme.leadFolder, labelKey: "projects.folder.leads", prompt: Text(verbatim: FolderScheme.leadFolderDefault),
                           onEnd: save)
            }
            BlockHead(key: "projects.folder.tree")
            if folders.lines.isEmpty {
                BlockNote(text: appearance.text("projects.folder.tree.empty"))
            }
            ForEach(folders.lines) { line in
                SchemeFolderEditor(folders: folders, line: line, done: done)
            }
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                TextButton(label: appearance.text("projects.folder.add"), kind: .neutral, size: .compact) {
                    done(folders.add(under: nil, name: appearance.string("projects.folder.newName")))
                }
                TextButton(label: appearance.text("projects.folder.adopt"), kind: .plain, size: .compact) { adopt() }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
            .padding(.vertical, CGFloat(Tokens.Spacing.step8))
            BlockHead(key: "projects.folder.preview")
            let paths = folders.paths
            BlockNote(text: Text(verbatim: appearance.format(
                paths.count == 1 ? "projects.folder.preview.one" : "projects.folder.preview.other", String(paths.count))))
            if !paths.isEmpty {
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
            BlockHead(key: "projects.folder.roles")
            BlockNote(text: appearance.text("projects.folder.roles.note"))
            if !dangling.isEmpty {
                BlockNotice(kind: .warning, title: Text(verbatim: appearance.format(
                    dangling.count == 1 ? "projects.folder.dangling.one" : "projects.folder.dangling.other", String(dangling.count))))
            }
            ForEach(ProjectRole.allCases) { role in
                roleRow(role, dangling: dangling.contains(role), paths: paths)
            }
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                Spacer(minLength: 0)
                ConfirmPill(
                    label: appearance.text("projects.folder.reset"),
                    question: appearance.text("projects.folder.reset.question"),
                    yes: appearance.text("projects.folder.reset"),
                    no: appearance.text("confirm.no"),
                    holdHint: appearance.text("projects.folder.reset.hold"),
                    showsProgress: false,
                    onYes: { done(folders.reset()) }
                )
            }
            .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
            .padding(.vertical, CGFloat(Tokens.Spacing.step12))
        }
    }

    private var status: ConnectionState {
        if folders.unreachable { return .failed }
        return folders.connected ? .connected : .notConnected
    }

    private var statusKey: String {
        if folders.unreachable { return "projects.folder.state.unreachable" }
        return folders.connected ? "projects.folder.state.connected" : "projects.folder.state.none"
    }

    private func roleRow(_ role: ProjectRole, dangling: Bool, paths: [String]) -> some View {
        let current = folders.path(for: role)
        let check = appearance.text(SettingsKeys.menuCheck)
        let label: Text = switch current {
        case .some(let path) where dangling: Text(verbatim: appearance.format("projects.folder.role.missing", path))
        case .some(let path): Text(verbatim: path)
        case .none: appearance.text("projects.role.none")
        }
        return SettingsRow(label: appearance.text(role.key)) {
            if dangling {
                Glyph(.alert).foregroundStyle(appearance.color(\.signal))
            }
            ChoiceButton(label: label) {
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

    private func chooseRoot() {
        guard let url = pickFolder() else { return }
        if folders.choose(url) {
            state.notify("projects.folder.chosen", name: url.lastPathComponent)
        } else {
            state.notify(SettingsKeys.failedUnknown, failed: true)
        }
    }

    private func adopt() {
        guard let url = pickFolder(from: folders.root) else { return }
        Task { done(await folders.adopt(url)) }
    }

    private func pickFolder(from start: URL? = nil) -> URL? {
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
        if !saved { state.notify(SettingsKeys.failedUnknown, failed: true) }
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
            Color.clear.frame(width: CGFloat(Tokens.Size.treeIndent * Double(line.level)), height: 0)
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
            HStack(spacing: CGFloat(Tokens.Spacing.step4)) {
                small("projects.folder.child", .plus) { done(folders.add(under: line.folder.id, name: appearance.string("projects.folder.newName"))) }
                small("projects.folder.outdent", .reply) { done(folders.outdent(line.folder.id)) }
                small("projects.folder.indent", .forward) { done(folders.indent(line.folder.id)) }
                small("projects.folder.remove", .trash) { done(folders.remove(line.folder.id)) }
            }
            .opacity(hovering || focused ? 1 : 0)
            .allowsHitTesting(hovering || focused)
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
