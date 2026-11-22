import AppKit
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

public enum StashPlan: Sendable, Equatable {
    case notFound
    case ambiguous([String])
    case found(title: String, status: String, entries: [StashProjectEntry], file: String)
}
