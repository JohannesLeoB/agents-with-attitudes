import Design
import Foundation
import Hub

extension InboxState {
    func setPeople(_ id: UUID, _ field: RecipientField, _ people: [Participant]) {
        let text = RecipientEngine.format(people)
        edit(id) { draft in
            switch field {
            case .to: draft.to = text
            case .cc: draft.cc = text
            case .bcc: draft.bcc = text
            }
        }
    }

    public func addRecipient(_ id: UUID, _ field: RecipientField, entry: String) {
        guard let card = draft(id) else { return }
        let parts = PersonName.display(entry)
        let address = parts.address.isEmpty ? entry.trimmingCharacters(in: .whitespacesAndNewlines) : parts.address
        guard !address.isEmpty else { return }
        var people = card.people(field)
        guard !people.contains(where: { $0.address.lowercased() == address.lowercased() }) else { return }
        people.append(Participant(id: people.count, name: parts.name, address: address))
        setPeople(id, field, people)
    }

    public func typedRecipient(_ id: UUID, _ field: RecipientField) -> String {
        typedRecipients[Self.typedKey(id, field)] ?? ""
    }

    public func setTypedRecipient(_ id: UUID, _ field: RecipientField, _ text: String) {
        typedRecipients[Self.typedKey(id, field)] = text.isEmpty ? nil : text
    }

    /// Turns typed addresses of every field into recipients, as leaving the field does; sending calls it first.
    public func takeTypedRecipients(_ id: UUID) {
        for field in RecipientField.allCases {
            let value = typedRecipient(id, field).trimmingCharacters(in: .whitespacesAndNewlines)
            guard value.contains("@") else { continue }
            addRecipient(id, field, entry: value)
            setTypedRecipient(id, field, "")
        }
    }

    private static func typedKey(_ id: UUID, _ field: RecipientField) -> String {
        id.uuidString + "|" + field.rawValue
    }

    public func removeRecipient(_ id: UUID, _ field: RecipientField, at index: Int) {
        guard let card = draft(id) else { return }
        var people = card.people(field)
        guard people.indices.contains(index) else { return }
        people.remove(at: index)
        setPeople(id, field, people)
    }

    public func removeLastRecipient(_ id: UUID, _ field: RecipientField) {
        guard let card = draft(id) else { return }
        removeRecipient(id, field, at: card.people(field).count - 1)
    }

    public func suggestions(_ id: UUID, _ field: RecipientField, query: String) -> [Suggestion] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !needle.isEmpty, let card = draft(id) else { return [] }
        let have = Set(card.people(field).map { $0.address.lowercased() })
        return Array(pool(own: accountAddress(card.connector))
            .filter { !have.contains($0.address.lowercased()) && ($0.name + " " + $0.address).lowercased().contains(needle) }
            .prefix(Tokens.Count.suggestionsWhileTyping))
    }

    public func setFrom(_ id: UUID, connector: Connector.ID, sender: Participant? = nil) async {
        guard draft(id) != nil, accounts.contains(where: { $0.id == connector }) else { return }
        let chosen = sender ?? mailbox.sender(connector)
        await settle(id)
        guard let card = draft(id) else { return }
        if card.connector == connector {
            edit(id) { $0.from = chosen }
            return
        }
        switch card.state {
        case .sending, .sent, .queuedInOutbox: return
        default: break
        }
        await exclusive(id) { await self.rehome(id, to: connector, sender: chosen) }
        guard draft(id)?.connector == connector else { return }
        await moveToStack(.draft(id), of: connector)
    }

    private func rehome(_ id: UUID, to connector: Connector.ID, sender chosen: Participant) async {
        guard let card = draft(id) else { return }
        if let remoteID = card.remoteID {
            do {
                try await outboxPort.deleteDraft(card.connector, draftID: remoteID)
            } catch {
                sendAfterSave.remove(id)
                if let now = drafts.firstIndex(where: { $0.id == id }) { drafts[now].saveFailure = Self.hint(error) }
                return
            }
            if let mirrorID = card.mirrorID { goneDrafts[card.connector, default: []].insert(mirrorID) }
            refreshAfterDraftChange(card.connector)
        }
        guard let now = drafts.firstIndex(where: { $0.id == id }) else { return }
        drafts[now].connector = connector
        drafts[now].remoteID = nil
        drafts[now].mirrorID = nil
        drafts[now].saveFailure = nil
        drafts[now].state = .edited
        drafts[now].draft.from = chosen
        drafts[now].draft.resign(to: signatures(connector))
        if drafts[now].draft.receiptTo != nil { drafts[now].draft.receiptTo = chosen.address }
        keepLocal(id)
        scheduleAutosave(id)
    }

    private func moveToStack(_ ref: CardRef, of connector: Connector.ID) async {
        let wasShown = stack.contains(ref)
        detach(ref)
        unpark(ref)
        guard connector != selectedConnector else {
            attach(ref)
            return
        }
        parked[connector, default: ParkedMailbox()].stack.append(ref)
        parked[connector]?.front = ref
        guard wasShown, swapAccount(connector) else { return }
        await loadSelection()
    }

    public var senderChoices: [SenderChoice] {
        accounts.filter { $0.state.isConnected }.flatMap { connector in
            mailbox.knownSenders(connector.id).map { SenderChoice(connector: connector.id, sender: $0) }
        }
    }

    public func refreshSenders() async {
        for connector in accounts where connector.state.isConnected { _ = await mailbox.senders(connector.id) }
    }

    public var senderSuggestions: [Suggestion] {
        Array(pool(own: selectedAccount?.account.lowercased() ?? "").filter { $0.tag == .sender }
            .prefix(Tokens.Count.suggestionsListed))
    }

    func pool(own: String) -> [Suggestion] {
        var seen = Set(contacts.items.map { $0.address.lowercased() })
        var result = contacts.items.filter { !$0.address.isEmpty }
            .map { Suggestion(name: $0.name, address: $0.address, tag: .contact) }
        func add(name: String, address: String, tag: SuggestionTag) {
            let key = address.lowercased()
            guard !key.isEmpty, key != own, seen.insert(key).inserted else { return }
            result.append(Suggestion(name: name, address: address, tag: tag))
        }
        for person in directory.people { add(name: person.name, address: person.address, tag: .contact) }
        guard directory.isOn(ContactSource.mail.id) else { return result }
        func addRaw(_ raw: String) {
            let parts = PersonName.display(raw)
            add(name: parts.name, address: parts.address.isEmpty ? raw : parts.address, tag: .sender)
        }
        for item in summaries + cards.map(\.summary) {
            addRaw(item.fromRaw)
            for entry in AddressListParser.split(item.toRaw) + AddressListParser.split(item.ccRaw) { addRaw(entry) }
        }
        return result
    }

    public func contact(_ address: String) -> Contact? {
        contacts.contact(address)
    }

    func saveContact(from messageID: String) -> ToastKind? {
        guard let summary = summary(messageID) else { return nil }
        let party = Self.sender(summary)
        guard !party.address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return contacts.save(name: party.name, address: party.address)
    }

    public func saveContact(_ suggestion: Suggestion) -> ToastKind {
        contacts.save(name: suggestion.name.isEmpty ? suggestion.address : suggestion.name, address: suggestion.address)
    }
}
