import Foundation

public struct AssemblyElectrics: Equatable {
    public var voltages: [Double]
    public var voltageUnknown: Int
    public var currentTotal: Double?
    public var currentUnknown: Int
    public var parts: Int
}
