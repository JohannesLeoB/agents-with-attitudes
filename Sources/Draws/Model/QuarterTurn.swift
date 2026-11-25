import Foundation

public enum QuarterTurn {
    public static let degrees = 90
    public static let full = 360

    public static func after(_ turn: Int) -> Int {
        (turn + degrees) % full
    }

    public static func after(_ angle: Double) -> Double {
        (angle + Double(degrees)).truncatingRemainder(dividingBy: Double(full))
    }

    public static func isSideways(_ turn: Int) -> Bool {
        ((turn % full) + full) % (degrees * 2) == degrees
    }
}
