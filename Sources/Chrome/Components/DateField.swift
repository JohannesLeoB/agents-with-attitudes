import Design
import SwiftUI

/// Date and time typed into a field, in the app's language; earlier than `from` cannot be chosen.
public struct DateField: View {
    @Environment(\.appearance) private var appearance
    @Binding var date: Date
    let from: Date?
    let label: Text

    public init(date: Binding<Date>, from: Date? = nil, label: Text) {
        _date = date
        self.from = from
        self.label = label
    }

    public var body: some View {
        Group {
            if let from {
                DatePicker(selection: $date, in: from..., displayedComponents: [.date, .hourAndMinute]) { label }
            } else {
                DatePicker(selection: $date, displayedComponents: [.date, .hourAndMinute]) { label }
            }
        }
        .labelsHidden()
        .datePickerStyle(.field)
        .environment(\.locale, appearance.locale)
        .help(label)
    }
}

/// A colour chosen in the system colour panel, without opacity.
public struct ColorWell: View {
    @Binding var color: Color
    let label: Text

    public init(color: Binding<Color>, label: Text) {
        _color = color
        self.label = label
    }

    public var body: some View {
        ColorPicker(selection: $color, supportsOpacity: false) { label }
            .labelsHidden()
            .help(label)
    }
}
