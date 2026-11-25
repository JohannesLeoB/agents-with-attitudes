import Foundation

/// Reads a request's text into components and scope by the words of the pack.
struct EstimateRequestParser: Sendable {
    private let lexicon: MaterialLexicon
    private let cost: CostModel
    private let words: EstimatePack.Request

    init(_ pack: EstimatePack) {
        lexicon = MaterialLexicon(pack.lexicon)
        cost = CostModel(pack.cost)
        words = pack.request
    }

    private func mentions(_ text: String, _ list: [String]) -> Bool {
        list.contains { text.contains($0) }
    }

    /// The words as one regex alternative, spaces matching any run of whitespace.
    private func either(_ list: [String]) -> String {
        list.map { NSRegularExpression.escapedPattern(for: $0).replacingOccurrences(of: " ", with: #"\s+"#) }.joined(separator: "|")
    }

    private static let number = #"([0-9]+(?:[,.][0-9]+)?)"#

    func parse(_ text: String) -> EstimateInput {
        let lower = text.lowercased()
        let materials = lexicon.materialCanonicals(in: lower)
        var scope = parseScope(lower)
        var components: [EstimateComponent] = []
        let drawerCount = parseDrawerCount(lower)

        if let run = parseRun(lower) {
            components.append(EstimateComponent(type: .baseCabinetRun, quantity: run, unit: .runningMetre, drawerCount: drawerCount, materials: materials, componentClass: .kitchenRun))
        } else if let width = parseBaseUnitWidth(lower) {
            components.append(EstimateComponent(type: .baseCabinetRun, quantity: 1, unit: .piece, widthM: width, drawerCount: drawerCount, materials: materials, componentClass: .baseUnit))
        } else if mentions(lower, words.runGuessWords) {
            components.append(EstimateComponent(type: .baseCabinetRun, quantity: words.runGuessM, unit: .runningMetre, drawerCount: drawerCount, materials: materials, scopeNotes: [EstimateNote("estimate.note.runMissing")], sizeQuality: .estimated, componentClass: .kitchenRun))
        }

        if mentions(lower, words.aggregateWords) {
            components.append(EstimateComponent(type: .aggregateKitchen, quantity: 1, unit: .scope, materials: materials, componentClass: .aggregateKitchen))
        }

        if mentions(lower, words.islandWords) {
            let marker = words.islandWords.first { lower.contains($0) } ?? ""
            let dimensions = parseDimension(after: marker, in: lower) ?? parseDimension(after: "", in: lower)
            let quantity = dimensions?.width ?? 1
            let footprint = (dimensions?.width ?? 0) * (dimensions?.height ?? 0)
            components.append(EstimateComponent(type: .island, quantity: footprint > 0 ? footprint : quantity, unit: footprint > 0 ? .squareMetre : .runningMetre, widthM: dimensions?.width, heightM: dimensions?.height, depthM: dimensions?.depth, materials: materials, componentClass: .island))
        }

        let standaloneTall = mentions(lower, words.tallStandaloneWords)
        let genericTall = mentions(lower, words.tallWords)
        let hasRun = components.contains { $0.componentClass == .kitchenRun }
        let hasIsland = components.contains { $0.componentClass == .island }

        let dimensions = hasIsland ? nil : parseDimension(after: "", in: lower)
        let hasExplicitTallDim = dimensions != nil

        if standaloneTall || (genericTall && (!hasRun || hasExplicitTallDim)) {
            let width = dimensions?.width
            let estimated = width == nil
            components.append(EstimateComponent(
                type: .tallCabinetBlock,
                quantity: width ?? 1.0,
                unit: .runningMetre,
                widthM: width,
                heightM: dimensions?.height,
                depthM: dimensions?.depth,
                materials: materials,
                scopeNotes: estimated ? [EstimateNote("estimate.note.tallWidthMissing")] : [],
                sizeQuality: estimated ? .estimated : .measured,
                componentClass: .tallCabinetBlock))
        }

        if mentions(lower, words.wallWords) {
            components.append(EstimateComponent(type: .wallCabinets, quantity: parseRun(lower) ?? 1, unit: .runningMetre, materials: materials))
        }

        if mentions(lower, words.worktopWords) || lexicon.mentionsWorktopSurface(in: lower) {
            if !scope.excludesWorktop && !scope.excludesStone {
                let area = parseArea(lower) ?? 1
                components.append(EstimateComponent(type: .stoneCountertop, quantity: area, unit: area == 1 ? .scope : .squareMetre, materials: materials, componentClass: .worktopSurface))
            }
        }

        if mentions(lower, words.deliveryWords) && !components.contains(where: { $0.type == .delivery }) {
            components.append(EstimateComponent(type: .delivery, quantity: 1, unit: .scope, materials: []))
        }

        if mentions(lower, words.installationWords) && !components.contains(where: { $0.type == .installation }) {
            components.append(EstimateComponent(type: .installation, quantity: 1, unit: .scope, materials: []))
        }

        if components.isEmpty {
            components.append(EstimateComponent(type: .other, quantity: 1, unit: .scope, materials: materials))
            scope.notes.append(EstimateNote("estimate.scope.unmapped"))
        }

        components = components.map(normalizeImplausibleSize)
        return EstimateInput(rawText: text, components: components, materials: materials, scope: scope)
    }

    /// Whether the request reads as a whole kitchen rather than single pieces.
    func isKitchen(_ text: String) -> Bool {
        mentions(text.lowercased(), words.kitchenWords)
    }

    private func normalizeImplausibleSize(_ component: EstimateComponent) -> EstimateComponent {
        let caps = words.sizeCaps
        let found: Double?
        switch component.componentClass {
        case .kitchenRun: found = caps.run
        case .tallCabinetBlock: found = caps.tall
        case .island: found = component.unit == .squareMetre ? caps.islandArea : caps.island
        case .worktopSurface: found = caps.worktop
        case .baseUnit where component.unit == .piece && component.widthM != nil: found = caps.singleUnit
        default: found = nil
        }
        guard let cap = found else { return component }
        let measured = (component.componentClass == .baseUnit ? (component.widthM ?? 0) : component.quantity)
        guard measured > cap, measured > 0 else { return component }
        var capped = component
        if component.componentClass == .baseUnit { capped.widthM = cap } else { capped.quantity = cap }
        capped.sizeQuality = .implausible
        capped.scopeNotes = component.scopeNotes + [
            EstimateNote("estimate.note.sizeImplausible", [EstimateNote.measure(measured), component.unit.rawValue, EstimateNote.measure(cap)]),
        ]
        return capped
    }

    private func parseScope(_ lower: String) -> ScopeFlags {
        var scope = ScopeFlags()
        scope.includesDelivery = mentions(lower, words.deliveryWords) && !mentions(lower, words.withoutDelivery)
        scope.includesInstallation = mentions(lower, words.installationWords) && !mentions(lower, words.withoutInstallation)
        scope.excludesAppliances = mentions(lower, words.withoutAppliances)
        scope.excludesWorktop = mentions(lower, words.withoutWorktop)
        scope.excludesStone = mentions(lower, words.withoutStone)
        if scope.excludesAppliances { scope.notes.append(EstimateNote("estimate.scope.appliancesExcluded")) }
        if scope.excludesWorktop { scope.notes.append(EstimateNote("estimate.scope.worktopExcluded")) }
        if scope.excludesStone { scope.notes.append(EstimateNote("estimate.scope.stoneExcluded")) }
        if scope.includesDelivery { scope.notes.append(EstimateNote("estimate.scope.deliveryIncluded")) }
        if scope.includesInstallation { scope.notes.append(EstimateNote("estimate.scope.installationIncluded")) }
        return scope
    }

    private func parseRun(_ lower: String) -> Double? {
        var patterns: [String] = []
        if !words.runUnits.isEmpty { patterns.append(Self.number + #"\s*(?:"# + either(words.runUnits) + #")\b"#) }
        if !words.lengthUnits.isEmpty {
            let length = Self.number + #"\s*(?:"# + either(words.lengthUnits) + ")"
            if !words.runWords.isEmpty { patterns.append(length + #"\s+(?:"# + either(words.runWords) + ")") }
            if !words.runSuffixes.isEmpty { patterns.append(length + #"\s+(?:\w+)?(?:"# + either(words.runSuffixes) + #")\b"#) }
        }
        return firstDouble(patterns: patterns, in: lower)
    }

    private func parseBaseUnitWidth(_ lower: String) -> Double? {
        let short = words.singleUnitShort
        let mentionsShort = !short.isEmpty && (lower.hasPrefix(short + " ") || lower.contains(" " + short + " "))
        guard mentions(lower, words.singleUnitWords) || mentionsShort else { return nil }
        var patterns: [String] = []
        if let noun = words.singleUnitWords.first {
            patterns.append(Self.number + #"\s*cm\s+(?:[\p{L}-]+\s+){0,2}"# + either([noun]))
        }
        patterns.append(Self.number + #"\s*cm"#)
        guard let centimeters = firstDouble(patterns: patterns, in: lower) else { return cost.cabinetWidthM }
        return centimeters / 100
    }

    private func parseArea(_ lower: String) -> Double? {
        guard !words.areaUnits.isEmpty else { return nil }
        return firstDouble(patterns: [Self.number + #"\s*(?:"# + either(words.areaUnits) + #")\b"#], in: lower)
    }

    private func parseDrawerCount(_ lower: String) -> Int {
        let counts = either(words.numberWords.keys.sorted { $0.count > $1.count })
        var total = 0
        var counted = Set<String.Index>()
        for word in words.drawerWords {
            let pattern = #"([0-9]+"# + (counts.isEmpty ? "" : "|" + counts) + #")\s+(?:[\p{L}-]+\s+){0,2}[\p{L}-]*"# + either([word]) + #"\b"#
            for match in matches(pattern: pattern, in: lower) where counted.insert(match.1.startIndex).inserted {
                let token = String(match.1)
                total += Int(token) ?? words.numberWords[token] ?? 0
            }
        }
        return total
    }

    private func parseDimension(after marker: String, in lower: String) -> (width: Double, height: Double?, depth: Double?)? {
        let searchArea: String
        if marker.isEmpty {
            searchArea = lower
        } else if let range = lower.range(of: marker) {
            searchArea = String(lower[range.lowerBound...])
        } else {
            searchArea = lower
        }
        let pattern = #"([0-9]+(?:[,.][0-9]+)?)\s*x\s*([0-9]+(?:[,.][0-9]+)?)(?:\s*x\s*([0-9]+(?:[,.][0-9]+)?))?\s*m?"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let nsRange = NSRange(searchArea.startIndex..<searchArea.endIndex, in: searchArea)
        guard let result = regex.firstMatch(in: searchArea, range: nsRange),
              let firstRange = Range(result.range(at: 1), in: searchArea),
              let secondRange = Range(result.range(at: 2), in: searchArea) else { return nil }
        let width = NumberParser.double(String(searchArea[firstRange])) ?? 0
        let second = NumberParser.double(String(searchArea[secondRange]))
        let third: Double?
        if result.numberOfRanges > 3,
           result.range(at: 3).location != NSNotFound,
           let thirdRange = Range(result.range(at: 3), in: searchArea) {
            third = NumberParser.double(String(searchArea[thirdRange]))
        } else {
            third = nil
        }
        return (width, second, third)
    }

    private func firstDouble(patterns: [String], in text: String) -> Double? {
        for pattern in patterns {
            if let match = matches(pattern: pattern, in: text).first,
               let value = NumberParser.double(String(match.1)) {
                return value
            }
        }
        return nil
    }

    private func matches(pattern: String, in text: String) -> [(Substring, Substring)] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return [] }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, range: nsRange).compactMap { result in
            guard result.numberOfRanges >= 2,
                  let r0 = Range(result.range(at: 0), in: text),
                  let r1 = Range(result.range(at: 1), in: text) else { return nil }
            return (text[r0], text[r1])
        }
    }
}
