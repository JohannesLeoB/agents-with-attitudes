import Assistant
import Chrome
import Core
import Design
import Foundation
import Hub
import Mail
import Project
import Shell
import Stash

extension AppSession {
    func findEverywhere(_ text: String) {
        desk.close()
        search.show(text)
    }

    func toggleSearch() {
        search.open ? search.dismiss() : findEverywhere("")
    }

    func quickFind(_ text: String) -> [FindHit] {
        let tokens = GlobalSearch.tokens(text)
        let texts = Appearance(dark: false, still: true)
        return foundAreas(tokens, texts) + foundProjects(tokens) + foundCustomers(tokens, texts) + foundContacts(tokens)
            + foundStash(text) + foundSettings(tokens, texts)
    }

    func dropped(_ data: Data) -> [Mention] {
        let decoder = JSONDecoder()
        if let payload = try? decoder.decode(ProjectDragPayload.self, from: data), payload.valid, let project = assembly.projects.project(payload.id) {
            return [Mention(kind: .project, key: project.number.isEmpty ? project.id : project.number, name: project.title, detail: project.number)]
        }
        guard let payload = try? decoder.decode(ItemDragPayload.self, from: data), payload.isValid, let shelf = DatasetShelf.active,
              let area = areas.shelves.first(where: { $0.value === shelf })?.key else { return [] }
        return payload.positions.compactMap { position in
            shelf.current.itemDetail(position: position).map { item in
                Mention(kind: .item, key: area + "/" + shelf.dataset.id + "/" + String(position), name: item.name,
                        detail: "#\(position) \u{00B7} " + shelf.dataset.name)
            }
        }
    }

    func mentionHits(_ text: String) async -> [Mention] {
        guard !text.isEmpty else { return [] }
        let quick = quickFind(text).compactMap(\.mention)
        let slow = await slowFind(text).compactMap(\.mention)
        return Mention.merged(quick, slow)
    }

    func slowFind(_ text: String) async -> [FindHit] {
        let texts = Appearance(dark: false, still: true)
        let mails = await inbox.find(text, limit: Tokens.Count.findPerKind).map { found in
            let sender = inbox.party(found.summary)
            let name = sender.name.isEmpty ? sender.address : sender.name
            return FindHit(id: "mail." + found.id, kind: .mail, face: .letters(Initials.from(name)), title: found.summary.subject, meta: ProjectText.date(found.summary.receivedAt, appearance: texts),
                           line: name, mention: Mention(kind: .mail, key: found.id, name: found.summary.subject, detail: name)) { [weak self] in
                guard let self else { return }
                self.desk.select("mail")
                Task { await self.inbox.show(found) }
            }
        }
        return mails + (await foundNotes(GlobalSearch.tokens(text), texts))
    }

    private var limit: Int { Tokens.Count.findPerKind }

    private func foundAreas(_ tokens: [String], _ texts: Appearance) -> [FindHit] {
        desk.directory.areas.filter { GlobalSearch.fits([$0.label(texts.string)], tokens) }.prefix(limit).map { entry in
            let label = entry.label(texts.string)
            let mark = areas.shelves[entry.id] == nil ? Initials.from(label) : areas.mark(entry.id)
            return FindHit(id: "area." + entry.id, kind: .area, face: .letters(mark), title: label, meta: "", line: "") { [weak self] in
                self?.desk.select(entry.id)
            }
        }
    }

    private func foundProjects(_ tokens: [String]) -> [FindHit] {
        let projects = assembly.projects
        return projects.projects.filter { GlobalSearch.fits([$0.id, $0.number, $0.customer, $0.title, $0.name, $0.code], tokens) }
            .prefix(limit).map { project in
                FindHit(id: "project." + project.id, kind: .project, face: .letters(Initials.from(project.title)), title: project.title,
                        meta: project.number, line: ProjectText.subject(project),
                        mention: Mention(kind: .project, key: project.number.isEmpty ? project.id : project.number, name: project.title,
                                         detail: project.number)) { [weak self] in
                    self?.desk.select("projects")
                    projects.select(project.id)
                }
            }
    }

    private func foundCustomers(_ tokens: [String], _ texts: Appearance) -> [FindHit] {
        let projects = assembly.projects
        var counts: [String: Int] = [:]
        var order: [String] = []
        for project in projects.projects where !project.customer.isEmpty {
            if counts[project.customer] == nil { order.append(project.customer) }
            counts[project.customer, default: 0] += 1
        }
        return order.filter { GlobalSearch.fits([$0], tokens) }.prefix(limit).map { customer in
            FindHit(id: "customer." + customer, kind: .customer, face: .glyph(.building), title: customer,
                    meta: texts.format("shell.find.projects", Format.number(counts[customer] ?? 0)), line: "",
                    mention: Mention(kind: .customer, key: customer, name: customer)) { [weak self] in
                self?.desk.select("projects")
                projects.query = customer
                projects.searching = true
                projects.facet = nil
                if projects.count(projects.category) == 0, let shown = ProjectCategory.allCases.first(where: { projects.count($0) > 0 }) {
                    projects.category = shown
                }
            }
        }
    }

    private func foundContacts(_ tokens: [String]) -> [FindHit] {
        let own = inbox.contacts.items.map { (id: Optional($0.id), name: $0.name, address: $0.address) }
        let known = Set(own.map { $0.address.lowercased() })
        let directory = inbox.directory.people.filter { !known.contains($0.address.lowercased()) }
            .map { (id: String?.none, name: $0.name, address: $0.address) }
        return (own + directory).filter { GlobalSearch.fits([$0.name, $0.address], tokens) }.prefix(limit).map { person in
            let shown = person.name.isEmpty ? person.address : person.name
            return FindHit(id: "contact." + (person.id ?? person.address.lowercased()), kind: .contact, face: .letters(Initials.from(shown)), title: shown,
                           meta: "", line: person.name.isEmpty ? "" : person.address,
                           mention: Mention(kind: .contact, key: person.address.lowercased(), name: shown, detail: person.address)) { [weak self] in
                guard let self else { return }
                if let id = person.id { self.inbox.contacts.editing = id }
                self.openSettingsCard(.section(.contacts))
            }
        }
    }

    private func foundStash(_ text: String) -> [FindHit] {
        var items: [FindHit] = []
        var media: [FindHit] = []
        for area in areas.ids {
            guard let shelf = areas.shelves[area] else { continue }
            items += shelf.findItems(text, limit: limit - items.count).map { stashHit($0, kind: .item, area: area, shelf: shelf) }
            media += shelf.findMedia(text, limit: limit - media.count).map { stashHit($0, kind: .media, area: area, shelf: shelf) }
        }
        return items + media
    }

    private func stashHit(_ found: StashFind, kind: FindKind, area: String, shelf: DatasetShelf) -> FindHit {
        let face: FindFace = found.file.map { .media($0) } ?? .glyph(.tag)
        return FindHit(id: kind.rawValue + "." + area + "/" + found.id, kind: kind, face: face, title: found.title, meta: found.meta,
                       line: found.line,
                       mention: Mention(kind: kind == .media ? .file : .item, key: area + "/" + found.id, name: found.title,
                                        detail: [found.meta, found.datasetName].filter { !$0.isEmpty }.joined(separator: " \u{00B7} "))) { [weak self] in
            self?.desk.select(area)
            shelf.show(found)
        }
    }

    private func foundSettings(_ tokens: [String], _ texts: Appearance) -> [FindHit] {
        let sections = SettingsSection.allCases.compactMap { section -> FindHit? in
            let title = texts.string(section.key)
            let detail = section.detailKey.map { texts.string($0) } ?? ""
            guard GlobalSearch.fits([title, detail], tokens) else { return nil }
            return FindHit(id: "setting." + section.rawValue, kind: .setting, face: .glyph(.system), title: title, meta: "", line: detail) { [weak self] in
                self?.openSettingsCard(.section(section))
            }
        }
        let services = assembly.catalog.entries.compactMap { info -> FindHit? in
            let title = texts.string(info.nameKey)
            let use = info.supplies.map { texts.string($0.key) }.joined(separator: ", ")
            guard GlobalSearch.fits([title, use], tokens) else { return nil }
            return FindHit(id: "service." + info.id, kind: .setting, face: .glyph(.plug), title: title, meta: "", line: use) { [weak self] in
                self?.openSettingsCard(.service(info.id))
            }
        }
        return Array((sections + services).prefix(limit))
    }

    private func foundNotes(_ tokens: [String], _ texts: Appearance) async -> [FindHit] {
        let notes = (try? await assembly.shelf.notes.all()) ?? []
        let projects = assembly.projects
        return notes.filter { GlobalSearch.fits([$0.body], tokens) }.prefix(limit).map { note in
            let lines = note.body.split(whereSeparator: \.isNewline).map(String.init)
            let project = note.projectID.flatMap { projects.project($0) }
            return FindHit(id: "note." + note.id, kind: .note, face: .glyph(.docText), title: lines.first ?? note.body,
                           meta: ProjectText.date(note.updatedAt, appearance: texts),
                           line: project?.title ?? lines.dropFirst().joined(separator: " "),
                           mention: Mention(kind: .note, key: note.id, name: lines.first ?? note.body, detail: project?.title ?? "")) { [weak self] in
                guard let self else { return }
                if let project {
                    self.desk.select("projects")
                    projects.select(project.id)
                } else if !self.desk.assistantOpen {
                    self.desk.toggleAssistant()
                }
            }
        }
    }
}
