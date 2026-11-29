public enum Tokens {
    public enum Size {
        public static let _1 = 1.0
        public static let _1p3 = 1.3
        public static let _1p5 = 1.5
        public static let _2 = 2.0
        public static let _4 = 4.0
        public static let _8 = 8.0
        public static let _12 = 12.0
        public static let _14 = 14.0
        public static let _16 = 16.0
        public static let _18 = 18.0
        public static let _20 = 20.0
        public static let _24 = 24.0
        public static let _26 = 26.0
        public static let _28 = 28.0
        public static let _32 = 32.0
        public static let _36 = 36.0
        public static let _40 = 40.0
        public static let _44 = 44.0
        public static let _48 = 48.0
        public static let _56 = 56.0
        public static let _64 = 64.0
        public static let _70 = 70.0
        public static let _80 = 80.0
        public static let _96 = 96.0
        public static let _112 = 112.0
        public static let _120 = 120.0
        public static let _168 = 168.0
        public static let _200 = 200.0
        public static let _228 = 228.0
        public static let _248 = 248.0
        public static let _280 = 280.0
        public static let _320 = 320.0
        public static let _600 = 600.0
    }
    public enum Radius {
        public static let _2 = 2.0
        public static let _4 = 4.0
        public static let _8 = 8.0
        public static let _14 = 14.0
        public static let _16 = 16.0
        public static let _20 = 20.0
        public static let _22 = 22.0
    }
    public enum Duration {
        public static let hover = 0.16
        public static let short = 0.15
        public static let toggle = 0.2
        public static let expand = 0.24
        public static let blobBlinkInterval = 3.0
        public static let toast = 1.8
        public static let toastUndo = 4.0
    }
    public enum Easing {
        public static let bloom = CubicBezier(x1: 0.3, y1: 1.42, x2: 0.4, y2: 1.0)
        public static let ease = CubicBezier(x1: 0.25, y1: 0.1, x2: 0.25, y2: 1.0)
    }
    public enum TextSize {
        public static let small = 11.5
        public static let body = 13.0
        public static let title = 18.0
        public static let blobFace = 9.0
        public static let display = 34.0
        public static let compact = 12.0
    }
    public enum Weight {
        public static let light = 300
        public static let regular = 400
        public static let medium = 500
        public static let semibold = 600
        public static let bold = 700
    }
    public enum LineHeight {
        public static let small = 16.0
        public static let body = 1.35
        public static let title = 1.25
        public static let mailBody = 1.6
        public static let counter = 1.0
        public static let control = 18.0
        public static let heading = 24.0
    }
    public enum Family {
        public static let text = ["Geist", "SF Pro Text", "system-ui"]
        public static let code = ["SF Mono", "ui-monospace", "monospace"]
    }
    public enum Count {
        public static let overviewLinesSmall = 3
        public static let overviewLinesMedium = 4
        public static let overviewLinesLarge = 8
        public static let suggestionsWhileTyping = 5
        public static let suggestionsListed = 8
        public static let attachmentsNarrow = 2
        public static let attachmentsWide = 3
        public static let stackHeads = 3
        public static let deckScrollAfter = 5
        public static let menuStaggerMax = 14
        public static let findPerKind = 6
        public static let namedInline = 2
        public static let blobShakes = 3
        public static let feedbackExcerpt = 160
        public static let acceptanceShades = 6
        public static let acceptanceLevels = 16
        public static let sliderFineLimit = 200
        public static let sliderCoarseStep = 5
        public static let sliderScaleStep = 10
        public static let sliderScaleMinimum = 20
        public static let overviewStaggerCap = 8
        public static let overviewTitleLines = 2
        public static let valueLines = 2
        public static let statLabelLines = 2
        public static let previewLines = 2
        public static let listWindow = 60
        public static let listWindowStep = 120
        public static let orbDots = 3
        public static let blobReleaseSamples = 6
        public static let boardStackDepth = 3
        public static let overlayScaleDigits = 3
    }
    public enum Opacity {
        public static let _35 = 0.35
        public static let _40 = 0.4
        public static let _72 = 0.72
    }
    public enum Confirm {
        public static let eraseEdge = 0.2
        public static let eraseBlur = 0.6
        public static let shakeFrom = 0.7
        public static let shakeAmplitude = 1.5
        public static let shakeFrequency = 160.0
    }
    public enum Motion {
    }
    public enum Layer {
        public static let lane = 1
        public static let handle = 2
        public static let syncButton = 3
        public static let toast = 4
        public static let blob = 6
        public static let inLaneOverview = 2
        public static let glassSheet = 35
        public static let lockScreen = 40
        public static let drag = 8
    }
    public enum Tracking {
        public static let control = 0.01
        public static let mark = 0.06
        public static let title = -0.02
    }
    public enum Scale {
        public static let pressTile = 0.98
        public static let pressButton = 0.96
        public static let pressRow = 0.99
        public static let overviewHot = 1.012
        public static let overviewOther = 0.988
        public static let dragLift = 1.02
        public static let drawingMin = 0.02
        public static let drawingMax = 8.0
        public static let drawingButton = 1.25
        public static let overlayRender = 3.0
        public static let dragOverTarget = 0.42
        public static let dropTarget = 1.02
        public static let bloomFrom = 0.72
        public static let swallow = 0.985
        public static let blobBreath = 1.015
        public static let blobEyeShut = 0.15
        public static let blobEyeLow = 0.55
        public static let blobEyeListen = 1.15
        public static let grab = 1.06
        public static let settle = 1.12
        public static let sliderKnobLifted = 1.18
        public static let blobBlink = 0.1
        public static let blobWink = 0.08
        public static let blobPulse = 2.0
        public static let glassSaturate = 1.8
    }
    public enum Ratio {
        public static let quarterTurn = 0.25
        public static let imageTile = 1.3333
        public static let fieldValueMax = 0.6
        public static let dragTether = 0.3
        public static let drawingZoomStep = 0.01
        public static let angleCatch = 0.34
        public static let turnCatch = 0.05
        public static let windowOpen = 0.9
        public static let pictureAspect = 0.75
        public static let tempoBrisk = 0.75
        public static let segmentSinkWidth = 0.6
        public static let segmentDrawerHandle = 0.36
        public static let elevationScale = 0.2
        public static let planMarkStroke = 2.0
        public static let planSinkDepth = 0.08
        public static let planApplianceBand = 0.12
        public static let planDrawerGrip = 0.18
        public static let planInset = 0.06
        public static let planHandle = 0.18
        public static let planChainLine = 0.62
        public static let planTick = 0.22
        public static let planStampTracking = 0.08
        public static let textShimmerBand = 0.3
        public static let spreadLane = 0.5
        public static let caretOn = 0.5
        public static let orbPaceCurious = 1.4
        public static let orbPaceListen = 2.3
        public static let orbPaceJoy = 1.25
        public static let orbPaceLow = 0.375
        public static let orbPaceSleep = 0.25
        public static let orbPaceBusy = 3.3
        public static let video = 1.7778
        public static let sliderHeadroom = 1.25
        public static let dragAcceleration = 1.35
        public static let blobStretchMax = 0.16
        public static let fieldTrailingMax = 0.5
        public static let overviewTileLine = 1.5
        public static let tapeFade = 0.4
        public static let arrowShiftStep = 10.0
        public static let swallowPhases = [0.1, 0.3, 0.6]
        public static let gridSteps = [2.0, 2.5, 2.0]
        public static let surfaceScale = 0.1
        public static let focusShare = 0.25
    }
    public enum Glyph {
        public static let stackBox = 20.0
        public static let stackWidth = 14.0
        public static let stackHeight = 10.0
        public static let stackOpenX = [3.0, 3.0, 3.0]
        public static let stackOpenY = [4.0, 6.2, 8.4]
        public static let stackShutX = [2.0, 3.6, 5.2]
        public static let stackShutY = [7.0, 5.2, 3.4]
        public static let stackFlapTop = 1.4
        public static let stackFlapDepth = 4.2
        public static let orbSpotShare = 0.58
        public static let orbOrbitShare = 0.24
        public static let orbGlossX = 0.35
        public static let orbGlossY = 0.28
        public static let orbGlossStop = 0.45
        public static let orbEyeBox = 28.0
        public static let orbEyeGap = 8.0
        public static let orbLookFile = [2.0, -1.2]
        public static let orbLookTyping = [0.6, 0.2]
        public static let orbLookWork = [0.4, 1.5]
        public static let orbLookThink = [-1.4, -1.5]
        public static let orbLookNotice = [1.6, -1.4]
        public static let orbEyeOpen = [10.0, 12.0, 10.0, 14.0, 10.0, 16.0, 3.6]
        public static let orbEyeCurious = [10.0, 11.2, 10.0, 14.0, 10.0, 16.8, 3.6]
        public static let orbEyeSleep = [8.0, 16.2, 10.0, 16.2, 12.0, 16.2, 1.5]
        public static let orbEyeClosed = [8.0, 14.5, 10.0, 14.5, 12.0, 14.5, 1.5]
        public static let orbEyeListen = [8.0, 12.8, 10.0, 16.6, 12.0, 12.8, 1.5]
        public static let orbEyeJoy = [8.0, 15.6, 10.0, 11.6, 12.0, 15.6, 1.5]
        public static let orbEyeLow = [10.0, 15.0, 10.0, 16.1, 10.0, 17.2, 3.6]
        public static let spinnerThinShare = 0.22
        public static let spinnerQuarterShare = 0.25
        public static let spinnerStatusShare = 0.3
        public static let syncArcStart = -90.0
        public static let syncSweep = 720.0
        public static let syncErrorArc = 0.25
        public static let lidBlinkTurn = 0.5
        public static let lidWinkShut = 0.44
        public static let lidWinkOpen = 0.68
        public static let pulsePeakAt = 0.5
        public static let searchTapeLensCenter = 7.0
        public static let searchTapeLensRadius = 5.5
        public static let searchTapeHandleStart = 11.0
        public static let searchTapeHandleEnd = 14.5
        public static let searchTapeHandleShare = 0.25
    }
    public enum TextStyle {
        public static let body = TypeStyle(size: TextSize.body, weight: Weight.regular, tracking: 0.0, lineHeight: LineHeight.body * TextSize.body, monospaced: false)
        public static let bodyEmphasis = TypeStyle(size: TextSize.body, weight: Weight.medium, tracking: 0.0, lineHeight: LineHeight.body * TextSize.body, monospaced: false)
        public static let bodyLight = TypeStyle(size: TextSize.body, weight: Weight.light, tracking: 0.0, lineHeight: LineHeight.body * TextSize.body, monospaced: false)
        public static let bodyStrong = TypeStyle(size: TextSize.body, weight: Weight.semibold, tracking: 0.0, lineHeight: LineHeight.body * TextSize.body, monospaced: false)
        public static let caption = TypeStyle(size: TextSize.small, weight: Weight.regular, tracking: 0.0, lineHeight: LineHeight.small, monospaced: false)
        public static let captionEmphasis = TypeStyle(size: TextSize.small, weight: Weight.medium, tracking: 0.0, lineHeight: LineHeight.small, monospaced: false)
        public static let control = TypeStyle(size: TextSize.small, weight: Weight.medium, tracking: Tracking.control, lineHeight: LineHeight.small, monospaced: false)
        public static let mark = TypeStyle(size: TextSize.small, weight: Weight.medium, tracking: Tracking.mark, lineHeight: LineHeight.counter * TextSize.small, monospaced: false)
        public static let markSmall = TypeStyle(size: TextSize.blobFace, weight: Weight.medium, tracking: Tracking.mark, lineHeight: LineHeight.counter * TextSize.blobFace, monospaced: false)
        public static let title = TypeStyle(size: TextSize.title, weight: Weight.medium, tracking: Tracking.title, lineHeight: LineHeight.title * TextSize.title, monospaced: false)
        public static let mailBody = TypeStyle(size: TextSize.body, weight: Weight.regular, tracking: 0.0, lineHeight: LineHeight.mailBody * TextSize.body, monospaced: false)
        public static let code = TypeStyle(size: TextSize.small, weight: Weight.regular, tracking: 0.0, lineHeight: LineHeight.small, monospaced: true)
        public static let compact = TypeStyle(size: TextSize.compact, weight: Weight.regular, tracking: 0.0, lineHeight: LineHeight.small, monospaced: false)
        public static let display = TypeStyle(size: TextSize.display, weight: Weight.light, tracking: 0.0, lineHeight: LineHeight.counter * TextSize.display, monospaced: false)
    }
    public enum Transition {
    }
    public enum Spring {
    }
}

public struct TypeStyle: Sendable, Equatable {
    public let size: Double
    public let weight: Int
    public let tracking: Double
    public let lineHeight: Double
    public let monospaced: Bool
}

public struct Timing: Sendable, Equatable {
    public let duration: Double
    public let delay: Double
    public let easing: CubicBezier
}

public struct SpringMotion: Sendable, Equatable {
    public let response: Double
    public let dampingFraction: Double

    public init(response: Double, dampingFraction: Double) {
        self.response = response
        self.dampingFraction = dampingFraction
    }
}

public struct StackStep: Sendable, Equatable {
    public let surface: ColorValue
    public let ink: ColorValue
    public let gloss: ColorValue
    public let seam: ColorValue
}

public extension Tokens {
    static let stackLight: [StackStep] = [StackStep(surface: ColorValue(0.9608, 0.9608, 0.9608, 1.0), ink: ColorValue(0.0902, 0.0902, 0.0902, 1.0), gloss: ColorValue(1.0, 1.0, 1.0, 0.9), seam: ColorValue(0.0, 0.0, 0.0, 0.2)), StackStep(surface: ColorValue(0.9216, 0.9216, 0.9216, 1.0), ink: ColorValue(0.0902, 0.0902, 0.0902, 1.0), gloss: ColorValue(1.0, 1.0, 1.0, 0.9), seam: ColorValue(0.0, 0.0, 0.0, 0.2)), StackStep(surface: ColorValue(0.851, 0.851, 0.851, 1.0), ink: ColorValue(0.0902, 0.0902, 0.0902, 1.0), gloss: ColorValue(1.0, 1.0, 1.0, 0.9), seam: ColorValue(0.0, 0.0, 0.0, 0.2)), StackStep(surface: ColorValue(0.6392, 0.6392, 0.6392, 1.0), ink: ColorValue(0.0902, 0.0902, 0.0902, 1.0), gloss: ColorValue(1.0, 1.0, 1.0, 0.22), seam: ColorValue(0.0, 0.0, 0.0, 0.2)), StackStep(surface: ColorValue(0.4196, 0.4196, 0.4196, 1.0), ink: ColorValue(1.0, 1.0, 1.0, 1.0), gloss: ColorValue(1.0, 1.0, 1.0, 0.22), seam: ColorValue(0.0, 0.0, 0.0, 0.2))]
    static let stackDark: [StackStep] = [StackStep(surface: ColorValue(0.1216, 0.1216, 0.1216, 1.0), ink: ColorValue(0.9804, 0.9804, 0.9804, 1.0), gloss: ColorValue(1.0, 1.0, 1.0, 0.22), seam: ColorValue(0.0, 0.0, 0.0, 0.7)), StackStep(surface: ColorValue(0.1804, 0.1804, 0.1804, 1.0), ink: ColorValue(0.9804, 0.9804, 0.9804, 1.0), gloss: ColorValue(1.0, 1.0, 1.0, 0.22), seam: ColorValue(0.0, 0.0, 0.0, 0.7)), StackStep(surface: ColorValue(0.2275, 0.2275, 0.2275, 1.0), ink: ColorValue(0.9804, 0.9804, 0.9804, 1.0), gloss: ColorValue(1.0, 1.0, 1.0, 0.22), seam: ColorValue(0.0, 0.0, 0.0, 0.7)), StackStep(surface: ColorValue(0.302, 0.302, 0.302, 1.0), ink: ColorValue(0.9804, 0.9804, 0.9804, 1.0), gloss: ColorValue(1.0, 1.0, 1.0, 0.22), seam: ColorValue(0.0, 0.0, 0.0, 0.7)), StackStep(surface: ColorValue(0.4196, 0.4196, 0.4196, 1.0), ink: ColorValue(0.9804, 0.9804, 0.9804, 1.0), gloss: ColorValue(1.0, 1.0, 1.0, 0.22), seam: ColorValue(0.0, 0.0, 0.0, 0.7))]
}
