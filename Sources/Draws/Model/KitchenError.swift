import Foundation

public enum KitchenError: Error, Equatable, Sendable {
    case empty
    case turn(Int)
    case join(Int)
    case size(String, String)
    case host(String)
    case unknown(String, String)
    case split(String, String)
    case fit(String, String)
    case overlap(String, String)
    case edit(String, String)
}
