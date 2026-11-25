import Foundation

/// How the fronts are made, as the pack names it; it scales the variable cost per cabinet.
struct FrontExecution: Hashable, Sendable {
    let id: String
    let label: String
    let multiplier: Double
    let thin: Bool
    let solidDrawers: Bool

    init(_ front: EstimatePack.Front) {
        id = front.id
        label = front.label
        multiplier = front.multiplier
        thin = front.thin
        solidDrawers = front.solidDrawers
    }

    init(id: String, label: String = "", multiplier: Double = 1, thin: Bool = false, solidDrawers: Bool = false) {
        self.id = id
        self.label = label
        self.multiplier = multiplier
        self.thin = thin
        self.solidDrawers = solidDrawers
    }

    static func == (lhs: FrontExecution, rhs: FrontExecution) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }

    /// The pack's front with this id.
    static func named(_ id: String, in pack: EstimatePack) -> FrontExecution? {
        pack.fronts.first { $0.id == id.lowercased() }.map(FrontExecution.init)
    }

    /// The first front whose words the materials contain, else the pack's fallback front.
    static func infer(from materials: Set<String>, in pack: EstimatePack) -> FrontExecution {
        let lowered = materials.map { $0.lowercased() }
        let hit = pack.fronts.first { front in front.signals.contains { signal in lowered.contains { $0.contains(signal) } } }
        return (hit ?? pack.fronts.first { $0.signals.isEmpty }).map(FrontExecution.init) ?? FrontExecution(id: "")
    }
}
