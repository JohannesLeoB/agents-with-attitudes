import Project

enum ProjectSource {
    case tasks
    case time
    case mail
    case calendar
}

@MainActor
struct ProjectLinks {
    let tasks: ProjectTasksState
    let time: ProjectTimeState
    let messages: ProjectMessagesState
    let connect: (ProjectSource) -> Void
    let openMail: (ProjectMail) -> Void
}

extension AppSession {
    func connectProject(_ service: ProjectSource) {
        switch service {
        case .tasks: openSettingsCard(.service("clickup"))
        case .time: openSettingsCard(.service("clockodo"))
        case .mail: openMailCard(of: nil)
        case .calendar: openSettingsCard(.service("google"))
        }
    }

    func openProjectMail(_ mail: ProjectMail) {
        guard let found = assembly.projectInbox.message(mail.id) else { return }
        desk.select("mail")
        Task { await inbox.show(found) }
    }
}
