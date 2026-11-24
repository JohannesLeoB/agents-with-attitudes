import Chrome
import Core
import Project
import SwiftUI

@MainActor
enum ProjectText {
    /// The customer, else the folder name; empty when it would only repeat the title.
    static func subject(_ project: Project) -> String {
        let subject = !project.customer.isEmpty && project.customer != project.title ? project.customer : project.name
        let same = subject.trimmingCharacters(in: .whitespacesAndNewlines)
            .compare(project.title.trimmingCharacters(in: .whitespacesAndNewlines), options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        return same ? "" : subject
    }

    static func details(_ project: Project) -> String {
        Format.join([project.facts.phase, project.facts.kind])
    }

    static func label(_ project: Project, appearance: Appearance) -> String {
        project.lead ? appearance.string("projects.card.lead") : project.number
    }

    static func parent(_ project: Project) -> String {
        Format.join([project.title, project.number])
    }

    static func badge(_ project: Project, appearance: Appearance) -> String {
        let tag: String? = switch project.factsStatus {
        case .cloud: appearance.string("projects.card.cloud")
        case .unreadable: appearance.string("projects.card.unreadable")
        case .loaded: project.facts.favorite ? appearance.string("projects.card.favorite") : nil
        }
        return Format.join([label(project, appearance: appearance), tag ?? ""])
    }

    static func day(_ date: Date?, locale: Locale) -> String {
        guard let date else { return "" }
        return Format.day(date, locale: locale, time: Calendar.current.isDateInToday(date))
    }

    static func entry(_ project: Project, projects: ProjectsState, appearance: Appearance, current: Bool, close: (() -> Void)? = nil,
                      choose: @escaping () -> Void) -> OverviewEntry {
        let latest = projects.latest[project.id]
        let details = ProjectText.details(project)
        let preview = [details.isEmpty ? appearance.string("projects.card.noDetails") : details,
                       latest.map { appearance.format("projects.card.latest", $0.name) } ?? ""]
        return OverviewEntry(id: project.id, mark: .text(Initials.from(project.title)), headline: Text(verbatim: project.title),
                             meta: Text(verbatim: day(latest?.modified ?? project.modified, locale: appearance.locale)),
                             highlighted: project.facts.favorite, body: subject(project),
                             preview: preview.filter { !$0.isEmpty }.joined(separator: "\n"),
                             badge: Text(verbatim: badge(project, appearance: appearance)), current: current, close: close,
                             commands: ProjectActions.commands(project, projects: projects, appearance: appearance), choose: choose)
    }
}
