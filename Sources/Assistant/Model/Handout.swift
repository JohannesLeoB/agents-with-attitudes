import Foundation

public struct Handout: Codable, Sendable, Equatable {
    public let pack: String
    public let version: String
    public let vehicle: String?
    public let order: String
    public let target: String
    public let title: String
    public let text: String

    public init(pack: String, version: String, vehicle: String?, order: String, target: String, title: String, text: String) {
        self.pack = pack
        self.version = version
        self.vehicle = vehicle
        self.order = order
        self.target = target
        self.title = title
        self.text = text
    }
}

public enum HandoutOutcome: Sendable, Equatable {
    case ready(Handout, vehicles: [String])
    case noPack(installed: [String])
    case unknownPack(String, installed: [String])
    case unknownVehicle(String, vehicles: [String])
    case unrecorded(String)
}

public enum HandoutSave: Sendable, Equatable {
    case saved(String)
    case kept(String)
    case failed
}
