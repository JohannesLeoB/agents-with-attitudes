import AppKit
import Core
import Foundation
import Observation
import Shell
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
