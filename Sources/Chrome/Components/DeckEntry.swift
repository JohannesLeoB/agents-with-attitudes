import Shell

public struct DeckEntry: Identifiable, Equatable, Sendable {
    public let id: String
    public let mark: MarkFace
    public let name: String
    public let help: String
    public let alert: Bool
    public let alertHint: String
    public let menuTitle: String
    public let faint: Bool

    public init(id: String, mark: MarkFace, name: String, help: String, alert: Bool, alertHint: String, menuTitle: String,
                faint: Bool = false) {
        self.id = id
        self.mark = mark
        self.name = name
        self.help = help
        self.alert = alert
        self.alertHint = alertHint
        self.menuTitle = menuTitle
        self.faint = faint
    }
}
