import Chrome
import Project

struct CartLine {
    let title: String
    let meta: String
    let open: @MainActor () -> Void
}

typealias CartLineResolver = @MainActor (CartItem, Appearance) -> CartLine?
