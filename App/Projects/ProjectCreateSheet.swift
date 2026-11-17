import Chrome
import Design
import Project
import SwiftUI

struct ProjectCreateSheet: View {
    @Environment(\.appearance) private var appearance
    let projects: ProjectsState
    let close: () -> Void
    @State private var customer = ""
    @State private var code = ""
    @State private var working = false

    private var draft: ProjectDraft {
        ProjectDraft(customer: customer.trimmingCharacters(in: .whitespacesAndNewlines),
                     code: code.trimmingCharacters(in: .whitespacesAndNewlines),
                     year: Calendar.current.component(.year, from: Date()))
    }

    var body: some View {
        let proposal = projects.proposal(draft)
        VStack(alignment: .leading, spacing: 0) {
            appearance.text("projects.new")
                .typeStyle(Tokens.TextStyle.title)
                .foregroundStyle(appearance.color(\.ink))
                .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
                .padding(.bottom, CGFloat(Tokens.Spacing.step12))
            SettingsRow(label: appearance.text("projects.new.customer")) {
                ValueField(text: $customer, labelKey: "projects.new.customer", prompt: appearance.text("projects.new.customer.prompt"))
            }
            SettingsRow(label: appearance.text("projects.new.code")) {
                ValueField(text: $code, labelKey: "projects.new.code", prompt: appearance.text("projects.new.code.prompt"))
            }
            switch proposal {
            case .success(let next):
                SettingsRow(label: appearance.text("projects.new.number")) {
                    SettingsValue(text: Text(verbatim: next.id))
                }
                SettingsRow(label: appearance.text("projects.new.name"), line: false) {
                    SettingsValue(text: Text(verbatim: next.name))
                }
                BlockNote(text: appearance.text("projects.new.note"))
            case .failure(let failure):
                BlockNotice(kind: .warning, title: appearance.text(failure.key))
            }
            if let failure = projects.failure {
                BlockNotice(kind: .failure, title: appearance.text(failure.key))
            }
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                Spacer(minLength: 0)
                TextButton(label: appearance.text("text.common.cancel"), kind: .plain) { close() }
                TextButton(label: appearance.text("projects.new.create"), kind: .accent,
                           disabled: working || draft.customer.isEmpty || (try? proposal.get()) == nil) { create() }
            }
            .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
            .padding(.top, CGFloat(Tokens.Spacing.step12))
        }
        .padding(.vertical, CGFloat(Tokens.Spacing.step20))
        .frame(minWidth: CGFloat(Tokens.Size.laneRestWidth) * 2, alignment: .topLeading)
        .background(appearance.color(\.lane))
    }

    private func create() {
        working = true
        projects.dismissFailure()
        Task {
            let made = await projects.create(draft)
            working = false
            if made != nil { close() }
        }
    }
}
