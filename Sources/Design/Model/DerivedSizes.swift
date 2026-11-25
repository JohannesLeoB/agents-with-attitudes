extension Tokens.Size {
    /// The gap around a mark sitting in a capsule as tall as the blob, so the mark is centred in it.
    public static var capsuleMarkInset: Double { (blobHeight - symbolSize) / 2 }
}

/// Rounded shapes set inside another one round less by exactly their inset, so both corners share a centre.
extension Tokens.Radius {
    /// Rows inside a menu, which keeps them a small step from its edge.
    public static var menuRow: Double { contextMenu - Tokens.Spacing.step4 }

    /// The picture well inside a tile, which keeps it a small step from the tile's edge.
    public static var tileWell: Double { row - Tokens.Spacing.step4 }
}
