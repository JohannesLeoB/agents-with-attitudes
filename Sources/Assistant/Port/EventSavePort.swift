import Foundation

public protocol EventSavePort: Sendable {
    func save(_ event: AppointmentDraft) async throws -> URL?
}
