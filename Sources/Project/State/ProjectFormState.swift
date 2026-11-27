import Foundation
import Observation

@MainActor
@Observable
public final class ProjectFormState {
    public private(set) var form: ProjectForm
    public private(set) var failed = false
    public private(set) var unreadable = false
    @ObservationIgnored private let store: ProjectFormStore

    public init(store: ProjectFormStore) {
        self.store = store
        do { form = try store.form() } catch {
            form = store.preset
            unreadable = true
        }
    }

    public var custom: Bool { form != store.preset }

    public func turn(_ start: ProjectStart, on: Bool) {
        change { form in
            form.starts = ProjectStart.allCases.filter { $0 == start ? on : form.starts.contains($0) }
        }
    }

    public func require(_ id: String, on: Bool) {
        change { form in
            form.complete.removeAll { $0 == id }
            if on { form.complete.append(id) }
        }
    }

    public func add(phase: String) {
        let name = Self.clean(phase)
        guard !name.isEmpty, !form.phases.contains(name) else { return }
        change { $0.phases.append(name) }
    }

    public func remove(phase: String) {
        change { $0.phases.removeAll { $0 == phase } }
    }

    public func add(kind: String) {
        let name = Self.clean(kind)
        guard !name.isEmpty, !form.kinds.contains(name) else { return }
        change { $0.kinds.append(name) }
    }

    public func remove(kind: String) {
        change { $0.kinds.removeAll { $0 == kind } }
    }

    public func turn(field: String, in section: String, on: Bool) {
        change { form in
            guard let s = form.sections.firstIndex(where: { $0.id == section }),
                  let f = form.sections[s].fields.firstIndex(where: { $0.id == field }) else { return }
            form.sections[s].fields[f].on = on
        }
    }

    public func add(field name: String, to section: String) {
        let clean = Self.clean(name)
        guard !clean.isEmpty else { return }
        change { form in
            guard let s = form.sections.firstIndex(where: { $0.id == section }) else { return }
            form.sections[s].fields.append(ProjectFormField(id: UUID().uuidString, name: clean))
        }
    }

    public func remove(field: String, in section: String) {
        change { form in
            guard let s = form.sections.firstIndex(where: { $0.id == section }) else { return }
            form.sections[s].fields.removeAll { $0.id == field && $0.name != nil }
        }
    }

    public func reset() {
        failed = (try? store.reset()) == nil
        guard !failed else { return }
        unreadable = false
        form = store.preset
    }

    private func change(_ edit: (inout ProjectForm) -> Void) {
        guard !unreadable else { return }
        var next = form
        edit(&next)
        guard next != form else { return }
        failed = (try? store.save(next)) == nil
        if !failed { form = next }
    }

    static func clean(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
