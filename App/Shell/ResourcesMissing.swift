import AppKit
import Foundation
import Observation
import SwiftUI

struct ResourcesMissing: Error {
    let underlying: any Error
}
