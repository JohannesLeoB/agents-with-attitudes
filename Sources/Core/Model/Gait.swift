import Foundation

public enum GaitTempo: String, Codable, CaseIterable, Sendable {
    case calm, natural, brisk
}

public enum GaitMotion: String, Codable, CaseIterable, Sendable {
    case full, brief, off
}

public enum GaitPreset: String, CaseIterable, Sendable {
    case playful, sober
}

public struct Gait: Codable, Equatable, Sendable {
    public var tempo: GaitTempo
    public var motion: GaitMotion
    public var drag: Bool
    public var autoLane: Bool
    public var doubleClickStep: Bool
    public var blobShake: Bool
    public var gallery: Bool
    public var suggestions: Bool

    public init(tempo: GaitTempo, motion: GaitMotion, drag: Bool, autoLane: Bool, doubleClickStep: Bool, blobShake: Bool,
                gallery: Bool, suggestions: Bool) {
        self.tempo = tempo
        self.motion = motion
        self.drag = drag
        self.autoLane = autoLane
        self.doubleClickStep = doubleClickStep
        self.blobShake = blobShake
        self.gallery = gallery
        self.suggestions = suggestions
    }

    public static let playful = Gait(tempo: .natural, motion: .full, drag: true, autoLane: true, doubleClickStep: true,
                                     blobShake: true, gallery: true, suggestions: true)

    public static let sober = Gait(tempo: .brisk, motion: .brief, drag: true, autoLane: false, doubleClickStep: false,
                                   blobShake: false, gallery: false, suggestions: true)

    enum CodingKeys: String, CodingKey {
        case tempo, motion, drag, autoLane, doubleClickStep, blobShake, gallery, suggestions
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let base = Gait.playful
        tempo = (try? fields.decodeIfPresent(GaitTempo.self, forKey: .tempo)) ?? base.tempo
        motion = (try? fields.decodeIfPresent(GaitMotion.self, forKey: .motion)) ?? base.motion
        drag = (try? fields.decodeIfPresent(Bool.self, forKey: .drag)) ?? base.drag
        autoLane = (try? fields.decodeIfPresent(Bool.self, forKey: .autoLane)) ?? base.autoLane
        doubleClickStep = (try? fields.decodeIfPresent(Bool.self, forKey: .doubleClickStep)) ?? base.doubleClickStep
        blobShake = (try? fields.decodeIfPresent(Bool.self, forKey: .blobShake)) ?? base.blobShake
        gallery = (try? fields.decodeIfPresent(Bool.self, forKey: .gallery)) ?? base.gallery
        suggestions = (try? fields.decodeIfPresent(Bool.self, forKey: .suggestions)) ?? base.suggestions
    }
}
