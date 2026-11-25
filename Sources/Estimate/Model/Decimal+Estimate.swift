import Foundation

extension Decimal {
    init(finite value: Double) {
        self = value.isFinite ? Decimal(value) : Decimal(0)
    }

    init(written value: Double) {
        self = value.isFinite ? Decimal(string: String(value)) ?? Decimal(value) : Decimal(0)
    }

    var double: Double { NSDecimalNumber(decimal: self).doubleValue }
}
