import AppKit
import Chrome
import Design
import Shell
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

public struct StashReorderLine: Sendable, Equatable {
    public let position: Int
    public let name: String
    public let unit: String
    public let quantity: Int
    public let minimum: Int
    public let target: Int
    public let suggested: Int
    public let projectShortage: Int
    public let reason: String
    public let link: String
}
