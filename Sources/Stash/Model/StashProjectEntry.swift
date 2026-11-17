import AppKit
import Chrome
import Design
import Shell
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

public struct StashProjectEntry: Sendable, Equatable {
    public let position: Int
    public let name: String
    public let unit: String
    public let assembly: Int
    public let state: String
    public let needed: Int
    public let free: Int
    public let shortage: Int
}
