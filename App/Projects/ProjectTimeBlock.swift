import Chrome
import Core
import Design
import Project
import Shell
import SwiftUI

struct ProjectTimeBlock: View {
    @Environment(\.appearance) private var appearance
    let time: ProjectTimeState
    let project: Project
    let connect: () -> Void
    @State private var anchor = AnchorBox()
    @State private var serviceAnchor = AnchorBox()
    @State private var duration = ""
    @State private var note = ""

    var body: some View {
        let link = time.link(of: project)
        VStack(alignment: .leading, spacing: 0) {
            BlockHead(key: "projects.field.time")
            if !time.connected {
                ContentPlaceholder(kind: .permissionRequired, title: appearance.text("projects.time.notConnected"),
                                   text: appearance.text("projects.time.notConnected.text"), glyph: { Glyph(.plug) },
                                   action: { TextButton(label: appearance.text("projects.tasks.connect"), kind: .accent, action: connect) })
            } else if let link {
                FieldRow(label: Text(verbatim: link.name), sub: appearance.text("projects.time.project")) {
                    ChoiceButton(label: appearance.text("projects.time.change"), entries: { choiceEntries }, anchor: anchor)
                }
                total
                booking
            } else {
                ContentPlaceholder(kind: .empty, title: appearance.text("projects.time.none"), text: appearance.text("projects.time.none.text"),
                                   glyph: { Glyph(.clock) },
                                   action: { ChoiceButton(label: appearance.text("projects.time.choose"), entries: { choiceEntries }, anchor: anchor) })
            }
        }
        .task(id: link?.id) {
            if link == nil { await time.loadChoices() } else { await time.load(project) }
        }
    }

    @ViewBuilder
    private var total: some View {
        if time.failed.contains(project.id) {
            Notice(kind: .failure, title: appearance.text("projects.time.failed")) {
                TextButton(label: appearance.text("shell.action.retry"), kind: .neutral) { Task { await time.load(project) } }
            }
        } else {
            FieldRow(label: appearance.text("projects.field.time")) {
                if let seconds = time.seconds[project.id] {
                    ValueText(text: Text(verbatim: appearance.format("projects.time.hours", Self.hours(seconds))))
                } else {
                    ValueText(text: appearance.text("projects.time.loading"))
                }
            }
        }
    }

    @ViewBuilder
    private var booking: some View {
        FieldRow(label: appearance.text("projects.time.duration"), sub: appearance.text("projects.time.duration.sub")) {
            ValueField(text: $duration, labelKey: "projects.time.duration", prompt: appearance.text("projects.time.duration.prompt"),
                       onSubmit: book)
        }
        FieldRow(label: appearance.text("projects.time.service")) {
            ChoiceButton(label: serviceLabel, entries: { serviceEntries }, anchor: serviceAnchor)
        }
        FieldRow(label: appearance.text("projects.time.note")) {
            ValueField(text: $note, labelKey: "projects.time.note", onSubmit: book)
        }
        FieldRow(label: appearance.text("projects.time.billable")) {
            ToggleSwitch(isOn: Binding(get: { time.billable }, set: { time.billable = $0 }), labelKey: "projects.time.billable")
        }
        FieldRow(line: false) {
            TextButton(label: appearance.text("projects.time.book"), kind: .accent, disabled: !ready || time.booking.contains(project.id),
                       action: book)
        }
    }

    private var seconds: Int? { DurationText.seconds(duration) }

    private var ready: Bool { seconds != nil && time.service != nil }

    private var serviceLabel: Text {
        guard let id = time.service, let found = time.services?.first(where: { $0.id == id }) else {
            return appearance.text("projects.time.service.choose")
        }
        return Text(verbatim: found.name)
    }

    private func book() {
        guard let seconds, time.service != nil, !time.booking.contains(project.id) else { return }
        let text = note
        Task {
            if await time.book(seconds, text: text, in: project) {
                duration = ""
                note = ""
            }
        }
    }

    private var serviceEntries: [MenuEntry] {
        guard let services = time.services else {
            Task { await time.loadServices() }
            return [.head(id: "loading", label: appearance.text(time.servicesFailed ? "projects.time.servicesFailed" : "projects.time.loading"))]
        }
        return services.map { service in
            .row(MenuItem(id: service.id, label: Text(verbatim: service.name), checked: time.service == service.id) { time.service = service.id })
        }
    }

    private var choiceEntries: [MenuEntry] {
        guard let choices = time.choices else {
            Task { await time.loadChoices() }
            return [.head(id: "loading", label: appearance.text(time.choicesFailed ? "projects.time.choicesFailed" : "projects.time.loading"))]
        }
        return LinkChoiceMenu.entries(choices, checked: time.link(of: project)?.id) { choice in Task { await time.choose(choice, for: project) } }
    }

    static func hours(_ seconds: Int) -> String {
        Duration.seconds(seconds).formatted(.time(pattern: .hourMinute))
    }
}
