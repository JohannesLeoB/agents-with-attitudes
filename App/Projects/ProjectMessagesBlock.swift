import AppKit
import Chrome
import Core
import Design
import Project
import Shell
import SwiftUI

struct ProjectMessagesBlock: View {
    @Environment(\.appearance) private var appearance
    let messages: ProjectMessagesState
    let project: Project
    let showsMail: Bool
    let showsDates: Bool
    let openMail: (ProjectMail) -> Void
    let connectMail: () -> Void
    let connectCalendar: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if showsMail {
                BlockHead(key: "projects.field.mail")
                mails
            }
            if showsDates {
                BlockHead(key: "projects.field.dates")
                dates
            }
        }
        .task(id: project.id) {
            if showsMail { await messages.loadMails(project) }
            if showsDates { await messages.loadEvents(project) }
        }
    }

    @ViewBuilder
    private var mails: some View {
        if !messages.hasMail {
            placeholder("projects.mail.notConnected.text", connect: connectMail)
        } else if ProjectMessagesState.terms(of: project).isEmpty {
            BlockNote(text: appearance.text("projects.mail.noTerms"))
        } else if let found = messages.mails[project.id] {
            if found.isEmpty { BlockNote(text: appearance.text("projects.mail.empty")) }
            ForEach(found) { mail in
                TreeLine(level: 0, glyph: .envelope, label: Text(verbatim: mail.subject),
                         meta: Text(verbatim: Format.join([mail.sender, ProjectText.day(mail.received, locale: appearance.locale)])),
                         action: { openMail(mail) }) { EmptyView() }
            }
        } else {
            ContentPlaceholder(loading: appearance.text("projects.mail.loading"))
        }
    }

    @ViewBuilder
    private var dates: some View {
        if !messages.hasCalendar {
            placeholder("projects.dates.notConnected.text", connect: connectCalendar)
        } else if messages.eventsFailed.contains(project.id) {
            Notice(kind: .failure, title: appearance.text("projects.dates.failed")) {
                TextButton(label: appearance.text("shell.action.retry"), kind: .neutral) { Task { await messages.loadEvents(project) } }
            }
        } else if ProjectMessagesState.terms(of: project).isEmpty {
            BlockNote(text: appearance.text("projects.mail.noTerms"))
        } else if let found = messages.events[project.id] {
            if found.isEmpty { BlockNote(text: appearance.text("projects.dates.empty")) }
            ForEach(found) { event in
                TreeLine(level: 0, glyph: .clock, label: Text(verbatim: event.title), meta: Text(verbatim: when(event)),
                         faint: event.url == nil, action: { if let url = event.url { NSWorkspace.shared.open(url) } }) { EmptyView() }
            }
        } else {
            ContentPlaceholder(loading: appearance.text("projects.dates.loading"))
        }
    }

    private func placeholder(_ key: String, connect: @escaping () -> Void) -> some View {
        ContentPlaceholder(kind: .permissionRequired, title: appearance.text("projects.tasks.notConnected"), text: appearance.text(key),
                           glyph: { Glyph(.plug) },
                           action: { TextButton(label: appearance.text("projects.tasks.connect"), kind: .accent, action: connect) })
    }

    private func when(_ event: ProjectEvent) -> String {
        guard let start = event.start else { return event.place ?? "" }
        let day = start.formatted(Date.FormatStyle(date: .abbreviated, time: event.allDay ? .omitted : .shortened, locale: appearance.locale))
        return Format.join([day, event.place ?? ""])
    }
}
