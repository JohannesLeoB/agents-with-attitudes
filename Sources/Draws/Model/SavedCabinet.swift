import Foundation

/// A cabinet the user set up in the configurator and kept under a name; placing it brings back every setting.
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

/// What the user added to Draws: own cabinets and own materials, kept in the app's store.
public struct OwnLibrary: Codable, Equatable, Sendable {
    public var cabinets: [SavedCabinet] = []
    public var materials: [MaterialOption] = []

    public init(cabinets: [SavedCabinet] = [], materials: [MaterialOption] = []) {
        self.cabinets = cabinets
        self.materials = materials
    }
}
