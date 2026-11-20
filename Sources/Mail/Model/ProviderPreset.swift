import Foundation
import Hub

struct ProviderPreset: Identifiable, Equatable, Sendable {
    let id: String
    let title: PresetTitle
    let incoming: ServerTemplate
    let outgoing: ServerTemplate
}
