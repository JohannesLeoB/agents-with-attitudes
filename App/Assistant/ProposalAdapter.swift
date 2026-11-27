import AppKit
import Assistant
import Foundation
import Hub
import Mail
import Project

@MainActor
final class ProposalAdapter: ProposalPort {
    let projects: ProjectsState
    let inbox: InboxState
    let attachments: ChatUploadStore
    let files: EarthFileStore
    let folders: any ProjectFolderPort
    let text: any TextPort
    let time: @MainActor () -> (any TimeBookingPort)?
    let offers: @MainActor () -> (any OfferDraftPort)?
    let targets: ProposalTargets

    init(projects: ProjectsState, inbox: InboxState, attachments: ChatUploadStore, files: EarthFileStore, folders: any ProjectFolderPort,
         text: any TextPort,
         time: @escaping @MainActor () -> (any TimeBookingPort)?, offers: @escaping @MainActor () -> (any OfferDraftPort)?,
         targets: ProposalTargets) {
        self.projects = projects
        self.inbox = inbox
        self.attachments = attachments
        self.files = files
        self.folders = folders
        self.text = text
        self.time = time
        self.offers = offers
        self.targets = targets
    }

    func perform(_ proposal: Proposal) async -> ProposalOutcome {
        switch proposal.action {
        case .projectChange(let change): await apply(change)
        case .cartItem(let item): await cart(item)
        case .timeEntry(let entry): await book(entry)
        case .offerDraft(let draft): await offer(draft)
        case .mailDraft(let draft): await mail(draft)
        case .formFill(let fill): await form(fill)
        case .shippingLabel: .failed(say("assistant.proposal.selfService"))
        case .contact(let contact): await save(contact)
        case .event(let event): await save(event)
        case .taskChange(let draft): await change(draft)
        }
    }

    private func say(_ key: String, _ arguments: String...) -> String {
        text.text(key, arguments)
    }

    private func written(_ ok: Bool, _ done: String) -> ProposalOutcome {
        if ok { return .done(done) }
        let failure = projects.failure ?? .unwritable
        projects.dismissFailure()
        return .failed(say(failure.key))
    }

    private func apply(_ change: ProjectChange) async -> ProposalOutcome {
        let ok = await projects.change(change.project) { facts in
            if let phase = change.phase { facts.phase = phase }
            for (key, value) in change.fields { facts.fields[key] = value.isEmpty ? nil : value }
            if let note = change.note { facts.note = note }
        }
        return written(ok, say("assistant.proposal.projectChanged", change.projectName))
    }

    private func cart(_ item: CartPlacement) async -> ProposalOutcome {
        let ok = await projects.change(item.project) { facts in
            if let index = facts.cart.firstIndex(where: { $0.place == item.place && $0.position == item.position }) {
                facts.cart[index].quantity += item.quantity
            } else {
                facts.cart.append(CartItem(place: item.place, position: item.position, quantity: item.quantity))
            }
        }
        return written(ok, say("assistant.proposal.carted", item.projectName))
    }

    private func connectorName(_ provider: String) -> String {
        text.text(ConnectorCatalogStore.standard.info(forProvider: provider)?.nameKey ?? provider, [])
    }

    private func save(_ contact: ContactDraft) async -> ProposalOutcome {
        guard let port = targets.contacts() else { return .failed(say(ToolResult.notConnectedKey, connectorName("google"))) }
        do {
            try await port.save(contact)
            return .done(say("assistant.proposal.contactSaved", contact.displayName))
        } catch PortFailure.notConnected {
            return .failed(say(ToolResult.notConnectedKey, connectorName("google")))
        } catch {
            return .failed(PortFailure.detail(of: error))
        }
    }

    private func save(_ event: AppointmentDraft) async -> ProposalOutcome {
        guard let port = targets.events() else { return .failed(say(ToolResult.notConnectedKey, connectorName("google"))) }
        do {
            let link = try await port.save(event)
            if let link { NSWorkspace.shared.open(link) }
            return .done(say("assistant.proposal.eventSaved", event.title))
        } catch PortFailure.notConnected {
            return .failed(say(ToolResult.notConnectedKey, connectorName("google")))
        } catch {
            return .failed(PortFailure.detail(of: error))
        }
    }

    private func change(_ draft: ClickUpChangeDraft) async -> ProposalOutcome {
        guard let port = targets.tasks() else { return .failed(say(ToolResult.notConnectedKey, connectorName("clickup"))) }
        do {
            try await port.apply(draft)
            return .done(say("assistant.proposal.taskChanged", draft.taskName))
        } catch PortFailure.notConnected {
            return .failed(say(ToolResult.notConnectedKey, connectorName("clickup")))
        } catch {
            return .failed(PortFailure.detail(of: error))
        }
    }

    private func book(_ entry: TimeEntryDraft) async -> ProposalOutcome {
        guard let port = time() else { return .failed(say(ToolResult.notConnectedKey, connectorName("clockodo"))) }
        do {
            return .done(say("assistant.proposal.booked", try await port.book(entry)))
        } catch PortFailure.notConnected {
            return .failed(say(ToolResult.notConnectedKey, connectorName("clockodo")))
        } catch {
            return .failed(PortFailure.detail(of: error))
        }
    }

    private func offer(_ draft: OfferDraft) async -> ProposalOutcome {
        guard let port = offers() else { return .failed(say(ToolResult.notConnectedKey, connectorName("sevdesk"))) }
        do {
            return .done(try await port.save(draft))
        } catch PortFailure.notConnected {
            return .failed(say(ToolResult.notConnectedKey, connectorName("sevdesk")))
        } catch {
            return .failed(PortFailure.detail(of: error))
        }
    }

    private func mail(_ draft: MailDraft) async -> ProposalOutcome {
        let stored = Draft(to: draft.to, subject: draft.subject, body: draft.body)
        guard let mailbox = await inbox.storeDraft(stored) else { return .failed(say("assistant.proposal.mailUnsaved")) }
        return .done(say("assistant.proposal.mailSaved", mailbox))
    }

    private func form(_ fill: FormFill) async -> ProposalOutcome {
        guard let data = attachments.data(for: fill.file) else { return .failed(say("assistant.proposal.formGone")) }
        if let project = fill.project, let role = fill.role {
            do {
                return .done(say("assistant.proposal.formSaved", try await folders.place(data, named: fill.file.fileName, role: role, project: project)))
            } catch {
                return .failed(PortFailure.detail(of: error))
            }
        }
        guard let path = fill.earthPath else { return .failed(say("assistant.proposal.formGone")) }
        do {
            _ = try files.write(path, data: data)
            return .done(say("assistant.proposal.formSaved", path))
        } catch {
            return .failed(text.text(EarthFileText.key(error), EarthFileText.arguments(error)))
        }
    }
}

@MainActor
struct ProposalTargets {
    let contacts: @MainActor () -> (any ContactSavePort)?
    let events: @MainActor () -> (any EventSavePort)?
    let tasks: @MainActor () -> (any TaskChangePort)?
}
