import Foundation
import Hub

public struct ProjectFormStore: Sendable {
    static let formKey = "projects.company.form"

    private let settings: any SettingPort
    public let preset: ProjectForm

    public init(settings: any SettingPort, preset: URL?) {
        self.settings = settings
        self.preset = preset.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(ProjectForm.self, from: $0) } ?? .empty
    }

    public func form() throws -> ProjectForm {
        try settings.value(Self.formKey, as: ProjectForm.self)?.filling(from: preset) ?? preset
    }

    public func save(_ form: ProjectForm) throws {
        try settings.store(form, forKey: Self.formKey)
    }

    public func reset() throws {
        try settings.remove(key: Self.formKey)
    }
}
