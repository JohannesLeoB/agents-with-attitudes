import AppKit
import Chrome
import Design
import Shell
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

public struct StashChangeFailure: Error, Sendable, Equatable {
    public let text: String
}
