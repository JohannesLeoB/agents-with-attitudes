import Design
import SwiftUI

extension Animation {
    public static func spring(_ motion: SpringMotion) -> Animation {
        .spring(response: motion.response, dampingFraction: motion.dampingFraction)
    }
}
