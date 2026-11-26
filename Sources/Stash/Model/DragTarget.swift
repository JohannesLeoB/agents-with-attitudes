import Observation
import SwiftUI

public enum DragTarget: Hashable {
    case drop(DropTarget)
    case group(String)
    case checkout(String)

    public var takes: Bool {
        switch self {
        case .drop, .checkout: true
        case .group: false
        }
    }

    public var drop: DropTarget? {
        if case .drop(let target) = self { return target }
        return nil
    }
}
