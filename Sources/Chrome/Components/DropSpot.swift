import CoreTransferable
import Design
import Shell
import SwiftUI
import UniformTypeIdentifiers

public enum DropPlace: Sendable, Equatable {
    case onto
    case before
    case after
}

public enum DropAxis: Sendable {
    case none
    case vertical
    case horizontal
}

public struct DropSpot<Payload: Transferable & Sendable>: ViewModifier {
    let types: [UTType]
    let axis: DropAxis
    let accepts: Bool
    let perform: @MainActor @Sendable (Payload, DropPlace) -> Void
    @State private var place: DropPlace?
    @State private var size = CGSize.zero

    public init(types: [UTType], axis: DropAxis, accepts: Bool, perform: @escaping @MainActor @Sendable (Payload, DropPlace) -> Void) {
        self.types = types
        self.axis = axis
        self.accepts = accepts
        self.perform = perform
    }

    public func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .onDrop(of: types, delegate: DropSpotDelegate<Payload>(types: types, axis: axis, size: size, accepts: accepts,
                                                                   place: $place, perform: perform))
            .dropMark(accepts ? place : nil, axis: axis)
    }
}

@MainActor
private struct DropSpotDelegate<Payload: Transferable & Sendable>: DropDelegate {
    let types: [UTType]
    let axis: DropAxis
    let size: CGSize
    let accepts: Bool
    @Binding var place: DropPlace?
    let perform: @MainActor @Sendable (Payload, DropPlace) -> Void

    func validateDrop(info: DropInfo) -> Bool {
        accepts && info.hasItemsConforming(to: types)
    }

    func dropEntered(info: DropInfo) {
        place = spot(info.location)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        place = spot(info.location)
        return DropProposal(operation: .move)
    }

    func dropExited(info: DropInfo) {
        place = nil
    }

    func performDrop(info: DropInfo) -> Bool {
        let at = spot(info.location)
        place = nil
        guard accepts, let provider = info.itemProviders(for: types).first else { return false }
        let perform = perform
        _ = provider.loadTransferable(type: Payload.self) { result in
            guard case .success(let payload) = result else { return }
            Task { @MainActor in perform(payload, at) }
        }
        return true
    }

    private func spot(_ location: CGPoint) -> DropPlace {
        switch axis {
        case .none: .onto
        case .vertical: location.y < size.height / 2 ? .before : .after
        case .horizontal: location.x < size.width / 2 ? .before : .after
        }
    }
}

public struct DropMark: ViewModifier {
    @Environment(\.appearance) private var appearance
    let place: DropPlace?
    let axis: DropAxis

    public init(place: DropPlace?, axis: DropAxis) {
        self.place = place
        self.axis = axis
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row), style: .continuous) }

    private var edge: Alignment {
        switch (axis, place) {
        case (.horizontal, .before): .leading
        case (.horizontal, .after): .trailing
        case (_, .after): .bottom
        default: .top
        }
    }

    public func body(content: Content) -> some View {
        let line = CGFloat(Tokens.Size.dropLineWidth)
        content
            .overlay {
                if place == .onto {
                    shape
                        .strokeBorder(appearance.color(\.ink), lineWidth: CGFloat(Tokens.Size.selectionRingWidth))
                        .background(appearance.color(\.hover), in: shape)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }
            }
            .overlay(alignment: edge) {
                if place == .before || place == .after {
                    Capsule()
                        .fill(appearance.color(\.ink))
                        .frame(width: axis == .horizontal ? line : nil, height: axis == .horizontal ? nil : line)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }
            }
            .scaleEffect(place == .onto ? CGFloat(Tokens.Scale.dropTarget) : 1)
            .animation(appearance.still ? nil : .spring(response: Tokens.Spring.target.response, dampingFraction: Tokens.Spring.target.dampingFraction),
                       value: place)
    }
}

extension View {
    public func dropMark(_ place: DropPlace?, axis: DropAxis = .vertical) -> some View {
        modifier(DropMark(place: place, axis: axis))
    }

    public func dropSpot<Payload: Transferable & Sendable>(_ payload: Payload.Type, types: [UTType] = [.json], axis: DropAxis = .none,
                                                          accepts: Bool = true,
                                                          perform: @escaping @MainActor @Sendable (Payload, DropPlace) -> Void) -> some View {
        modifier(DropSpot<Payload>(types: types, axis: axis, accepts: accepts, perform: perform))
    }
}
