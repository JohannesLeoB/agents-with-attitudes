import AppKit
import Assistant
import Chrome
import Core
import Design
import Foundation
import Hub
import Mail
import Observation
import Project
import Shell
import Stash
import SwiftUI

struct ShellResources {
    static let directoryName = "areas"

    let directory: AreaDirectory

    init(bundle: Bundle) throws {
        do {
            directory = try AreaDirectory(data: BundleResourceStore(bundle: bundle).data(forResource: Self.directoryName, withExtension: "json"))
        } catch {
            throw ResourcesMissing(underlying: error)
        }
    }
}
