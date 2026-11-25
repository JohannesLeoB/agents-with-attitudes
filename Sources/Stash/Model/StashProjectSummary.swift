import AppKit
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

public struct StashProjectSummary: Sendable, Equatable {
    public let name: String
    public let number: String
    public let status: String
    public let lines: Int
    public let shortages: Int
}
