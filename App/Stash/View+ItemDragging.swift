import Chrome
import Design
import Stash
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

extension View {
    func itemDraggable(_ item: Item, images: ImageStore) -> some View {
        draggable(ItemDragPayload(positions: [item.position])) { ItemDragImage(item: item, images: images) }
    }
}

extension View {
    func dragSpot(_ target: DragTarget?) -> some View {
        modifier(DragSpot(target: target))
    }
}

extension View {
    func itemDropTarget(accepts: Bool = true, springLoaded: (() -> Void)? = nil, onDrop: @escaping ([Int]) -> Bool) -> some View {
        modifier(ItemDropTarget(accepts: accepts, springLoaded: springLoaded, onDrop: onDrop))
    }
}
