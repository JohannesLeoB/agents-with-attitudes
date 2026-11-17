import Design
import Observation
import SwiftUI

public enum DragTarget: Hashable {
    case drop(DropTarget)
    case group(String)

    public var drop: DropTarget? {
        if case .drop(let target) = self { return target }
        return nil
    }
}
