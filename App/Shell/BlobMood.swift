import Chrome
import CoreGraphics

enum BlobMood: Equatable {
    case rest
    case sleep
    case awake
    case listening
    case working
    case answering
    case filing
    case done
    case failed
    case notice

    var orb: OrbMood {
        switch self {
        case .rest, .working, .notice: .open
        case .sleep: .sleep
        case .awake, .listening: .curious
        case .answering: .listen
        case .filing, .done: .joy
        case .failed: .low
        }
    }

    var orbLook: CGSize {
        switch self {
        case .working: SheetValues.orbLookWork
        case .filing: SheetValues.orbLookFiles
        case .notice: SheetValues.orbLookNotice
        default: .zero
        }
    }

    var busy: Bool { self == .working }

    var eyes: EyeMood {
        switch self {
        case .rest, .sleep: .shut
        case .awake, .working, .filing, .notice: .open
        case .listening, .answering: .wide
        case .done: .joy
        case .failed: .low
        }
    }
}

enum EyeMood: Equatable {
    case open
    case shut
    case wide
    case joy
    case low
}
