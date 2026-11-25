import SwiftUI

public extension View {
    func sheet<Value, Sheet: View>(unwrapping value: Binding<Value?>, @ViewBuilder content: @escaping (Value) -> Sheet) -> some View {
        sheet(isPresented: Binding(get: { value.wrappedValue != nil }, set: { if !$0 { value.wrappedValue = nil } })) {
            if let shown = value.wrappedValue { content(shown) }
        }
    }
}
