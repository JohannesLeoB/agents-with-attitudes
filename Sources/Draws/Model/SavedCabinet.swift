import Foundation

public struct SavedCabinet: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var token: String
    public var fits: [Compartment]
    public var override: CabinetOverride
    public var mount: CabinetMount

    public init(id: String = UUID().uuidString, name: String, token: String, fits: [Compartment], override: CabinetOverride, mount: CabinetMount) {
        self.id = id
        self.name = name
        self.token = token
        self.fits = fits
        self.override = override
        self.mount = mount
    }
}

public struct OwnLibrary: Codable, Equatable, Sendable {
    public var cabinets: [SavedCabinet] = []
    public var materials: [MaterialOption] = []

    public init(cabinets: [SavedCabinet] = [], materials: [MaterialOption] = []) {
        self.cabinets = cabinets
        self.materials = materials
    }
}
