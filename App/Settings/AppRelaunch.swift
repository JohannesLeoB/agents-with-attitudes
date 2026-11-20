import AppKit
import Chrome
import Core
import Design
import Hub
import Observation
import Shell
import SwiftUI
import UniformTypeIdentifiers

enum AppRelaunch {
    @MainActor
    static func run() async -> (any Error)? {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        do {
            _ = try await NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration)
        } catch {
            return error
        }
        NSApp.terminate(nil)
        return nil
    }
}
