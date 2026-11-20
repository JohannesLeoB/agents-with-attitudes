import Stash

extension StashState {
    func report(_ outcome: SaveFlow.Outcome) {
        switch outcome {
        case .cancelled: break
        case .saved(let name): notify(Phrase("stash.save.done", name))
        case .failed(let error): fail(error, title: Phrase("stash.save.failed"))
        }
    }
}
