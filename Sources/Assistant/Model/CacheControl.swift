import Estimate
import Foundation
import Hub

struct CacheControl: Encodable, Equatable, Sendable {
    let type = "ephemeral"

    init() {}
}
