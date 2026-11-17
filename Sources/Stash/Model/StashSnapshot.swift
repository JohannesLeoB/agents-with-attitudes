import AppKit
import Chrome
import Design
import Shell
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

public struct StashSnapshot: Sendable {
    public let position: Int
    public let name: String
    public let quantity: Int
    public let unit: String
    public let minimum: Int
    public let container: String
    public let category: String
}
