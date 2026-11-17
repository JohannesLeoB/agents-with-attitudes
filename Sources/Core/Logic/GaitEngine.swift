import Foundation

public enum GaitEngine {
    public static func gait(for preset: GaitPreset) -> Gait {
        switch preset {
        case .playful: .playful
        case .sober: .sober
        }
    }

    public static func preset(of gait: Gait) -> GaitPreset? {
        GaitPreset.allCases.first { self.gait(for: $0) == gait }
    }
}
