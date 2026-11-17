import CoreGraphics
import Foundation

public struct SheetLine {
    public let name: String
    public let maker: String
    public let stock: String
    public let picture: () -> CGImage?

    public init(name: String, maker: String, stock: String, picture: @escaping () -> CGImage?) {
        self.name = name
        self.maker = maker
        self.stock = stock
        self.picture = picture
    }
}
