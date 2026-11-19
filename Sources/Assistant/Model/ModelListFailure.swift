import Foundation
import Hub
import Observation

public struct ModelListFailure: StatusErrorPort, Equatable {
    public let status: Int
    public let reason: String?
}
