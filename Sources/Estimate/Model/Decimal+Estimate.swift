import Foundation

extension Decimal {
    init(finite value: Double) {
        self = value.isFinite ? Decimal(value) : Decimal(0)
    }

    /// A factor as written: 1.18 stays 1.18 instead of its nearest binary value.
    init(written value: Double) {
        self = value.isFinite ? Decimal(string: String(value)) ?? Decimal(value) : Decimal(0)
    }

    var double: Double { NSDecimalNumber(decimal: self).doubleValue }
}
