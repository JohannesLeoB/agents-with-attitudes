import Chrome
import Core
import Design
import Draws
import Estimate
import SwiftUI

/// The live price range of the configured kitchen: written out like the joiner request, estimated without recording.
@MainActor
enum DrawsPrice {
    static func wire(_ draws: DrawsState, engine: EstimateEngine) {
        draws.guessPrice = { [weak draws] text, cabinets in
            guard let draws, cabinets > 0 else { return nil }
            let override = EstimateOverride(cabinetCount: cabinets)
            guard let estimate = try? await engine.preview(projectID: draws.projectID, text: text, override: override) else { return nil }
            return PriceGuess(low: estimate.minNet, high: estimate.maxNet, likely: estimate.midNet, confidence: estimate.confidence)
        }
    }
}

/// Price band in the configurator's inspector; it follows the drawing after a short pause.
struct PriceBlock: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    @State private var guess: PriceGuess?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let guess {
                LaneSection(id: "draws.price", title: appearance.string("draws.price")) {
                    PriceBand(from: Text(verbatim: euros(guess.low)), note: appearance.text("draws.price.guess"), to: Text(verbatim: euros(guess.high)),
                              start: 0, share: 1)
                        .padding(.horizontal, Raster.markEdge)
                        .padding(.bottom, Raster.contentTop)
                }
            }
        }
        .task(id: draws.current) {
            try? await Task.sleep(for: .seconds(Tokens.Duration.priceSettle))
            guard !Task.isCancelled, let variant = draws.current else { return }
            let text = DrawsText.mail(draws, variant, file: nil, appearance).body
            let cabinets = PlanEngine.inventory(variant, packs: draws.packs, library: draws.library()).cabinets
            guess = await draws.guessPrice(text, cabinets)
        }
    }

    private func euros(_ value: Double) -> String {
        appearance.format("draws.price.value", Format.number(Int((value / 100).rounded() * 100)))
    }
}
