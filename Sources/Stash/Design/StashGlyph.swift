import Chrome
import Shell
import SwiftUI

enum StashGlyph {
    static func known(_ name: String) -> IconPath? {
        if let icon = icons[name] { return icon.path }
        if let data = drawn[name] { return IconPath(data: data) }
        return nil
    }

    static func path(_ name: String) -> IconPath? {
        if name.isEmpty { return nil }
        if let icon = icons[name] { return icon.path }
        if let data = drawn[name] { return IconPath(data: data) }
        return Icon.folder.path
    }

    private static let icons: [String: Icon] = [
        "square.grid.2x2": .grid, "gearshape": .system, "pencil.line": .compose, "lock": .lock,
        "archivebox": .archive, "exclamationmark.triangle": .alert, "tray.full": .inbox, "plus": .plus,
        "questionmark.folder": .folder, "doc": .doc, "photo": .attach, "link": .link,
        "xmark": .close, "trash": .trash, "square.and.arrow.down": .save, "ellipsis": .more,
    ]

    private static let drawn: [String: String] = [
        "cpu": "M5 5h6v6H5ZM7 2.5V5M9 2.5V5M7 11v2.5M9 11v2.5M2.5 7H5M2.5 9H5M11 7h2.5M11 9h2.5",
        "bolt": "M9 2L4 9h4l-1 5 5-7H8Z",
        "bolt.horizontal": "M9 2L4 9h4l-1 5 5-7H8Z",
        "lightbulb": "M8 2.5a4 4 0 0 0-2 7.5v1.5h4V10a4 4 0 0 0-2-7.5ZM6.5 13.5h3",
        "wrench.and.screwdriver": "M10.5 2.5a3 3 0 0 0-2.8 4L2.5 11.7l1.8 1.8L9.5 8.3a3 3 0 0 0 4-2.8l-2 2-2-1 .5-2.5Z",
        "drop": "M8 2.5C6 5.5 4.5 7.2 4.5 9.5a3.5 3.5 0 0 0 7 0C11.5 7.2 10 5.5 8 2.5Z",
        "shippingbox": "M2.5 5L8 2.5 13.5 5v6L8 13.5 2.5 11ZM2.5 5L8 7.5 13.5 5M8 7.5v6",
        "checkmark.circle": "M8 13.5a5.5 5.5 0 1 0 0-11 5.5 5.5 0 0 0 0 11ZM5.5 8l1.8 1.8L10.8 6",
        "plusminus": "M5 3v6M2 6h6M9.5 12h5",
        "questionmark.circle": "M8 13.5a5.5 5.5 0 1 0 0-11 5.5 5.5 0 0 0 0 11ZM6.5 6.5a1.5 1.5 0 1 1 2.2 1.3c-.5.3-.7.6-.7 1.2M8 11.5v.25",
        "arrow.down.to.line": "M8 2.5v8M4.5 7L8 10.5 11.5 7M3 13.5h10",
        "hammer": "M9 3.5l3.5 3.5-1.5 1.5-1-1L5 12.5 3.5 11l4.5-5-1-1Z",
        "cart": "M2 3h2l1.5 7h6.5l1.5-5H5M6.5 13.2v.3M11.5 13.2v.3",
        "square.and.arrow.up": "M8 10V2.5M4.5 6L8 2.5 11.5 6M3 13h10",
        "doc.on.doc": "M5.5 5.5h8v8h-8ZM3 10.5V2.5h8",
        "minus.circle": "M8 13.5a5.5 5.5 0 1 0 0-11 5.5 5.5 0 0 0 0 11ZM5.5 8h5",
        "barcode.viewfinder": "M2.5 5.5v-3h3M10.5 2.5h3v3M13.5 10.5v3h-3M5.5 13.5h-3v-3M5 5.5v5M8 5.5v5M11 5.5v5",
        "arrow.triangle.2.circlepath": "M13 6.5A5 5 0 0 0 4 5M3 2.5V5h2.5M3 9.5A5 5 0 0 0 12 11M13 13.5V11h-2.5",
        "tray.and.arrow.down": "M2.5 9.5v3.5h11V9.5M8 2.5v7M5.5 7L8 9.5 10.5 7",
        "arrow.up.right.square": "M9.5 2.5h4v4M13.5 2.5L8 8M12 9.5v3h-9v-9h3",
        "arrow.up.forward.square": "M9.5 2.5h4v4M13.5 2.5L8 8M12 9.5v3h-9v-9h3",
        "basket": "M2.5 6.5h11l-1.2 6.5H3.7ZM5.5 6.5L8 2.5l2.5 4M6.5 9v2.5M9.5 9v2.5",
    ]
}
