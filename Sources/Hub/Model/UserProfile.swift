import Foundation

public struct UserProfile: Equatable, Sendable {
    public var name = ""
    public var role = ""
    public var code = ""
    public var phone = ""
    public var birthdays = false

    init(name: String = "", role: String = "", code: String = "", phone: String = "", birthdays: Bool = false) {
        self.name = name
        self.role = role
        self.code = code
        self.phone = phone
        self.birthdays = birthdays
    }

    static func normalized(_ text: String, finished: Bool) -> String {
        let collapsed = collapsed(text)
        return finished ? collapsed.trimmingCharacters(in: .whitespacesAndNewlines) : collapsed
    }

    private static func collapsed(_ text: String) -> String {
        var result = ""
        var spaced = false
        for character in text {
            if character.isWhitespace {
                if !spaced { result.append(" ") }
                spaced = true
            } else {
                result.append(character)
                spaced = false
            }
        }
        return result
    }
}
