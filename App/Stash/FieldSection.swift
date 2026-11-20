struct FieldSection: Identifiable {
    let key: String
    let lines: [FieldLine]

    var id: String { key }
}
