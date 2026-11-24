import Design
import Observation
import SwiftUI

/// The timing of a face that has moods: a mood shown for a moment after something happened, and sleep after a quiet while.
@MainActor
@Observable
public final class MoodClock<Mood: Equatable> {
    public private(set) var flash: Mood?
    public private(set) var sleeping = false
    @ObservationIgnored private var flashing: Task<Void, Never>?

    public init() {}

    /// Shows the mood for a moment; `first` runs before the hold starts, e.g. a hop or a shake.
    public func show(_ mood: Mood, first: (@MainActor () async -> Void)? = nil) {
        flashing?.cancel()
        flash = mood
        flashing = Task { [weak self] in
            await first?()
            try? await Task.sleep(for: .seconds(Tokens.Duration.moodHold))
            guard !Task.isCancelled else { return }
            self?.flash = nil
        }
    }

    /// Falls asleep after a quiet while if the face is resting; any change wakes it.
    public func doze(_ resting: Bool) async {
        sleeping = false
        guard resting else { return }
        try? await Task.sleep(for: .seconds(Tokens.Duration.orbSleep))
        guard !Task.isCancelled else { return }
        sleeping = true
    }
}
