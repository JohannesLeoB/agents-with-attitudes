import AppKit
import Chrome
import Design
import Shell
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

public enum StashChange: Sendable, Equatable {
    case book(position: Int, delta: Int)
    case setStock(position: Int, to: Int)
    case basket(position: Int, quantity: Int, name: String)
    case project(position: Int, quantity: Int, name: String)
    case create(fields: [String: String], quantity: Int?, source: String?)
    case update(position: Int, fields: [String: String], source: String?)
    case status(position: Int, to: String)
    case delete(position: Int)
}
