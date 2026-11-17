import CoreGraphics
import CoreVideo
import Foundation
import Vision

public struct ScannedCode: Equatable, Sendable {
    public let payload: String
    public let symbology: String
}

public enum BarcodeScan {
    public static func decode(_ image: CGImage) throws -> [ScannedCode] {
        try run(VNImageRequestHandler(cgImage: image, options: [:]))
    }

    public static func decode(_ buffer: CVPixelBuffer) throws -> [ScannedCode] {
        try run(VNImageRequestHandler(cvPixelBuffer: buffer, options: [:]))
    }

    private static func run(_ handler: VNImageRequestHandler) throws -> [ScannedCode] {
        let request = VNDetectBarcodesRequest()
        try handler.perform([request])
        return (request.results ?? []).compactMap { observation in
            guard let payload = observation.payloadStringValue, !payload.isEmpty else { return nil }
            return ScannedCode(payload: payload, symbology: observation.symbology.rawValue)
        }
    }
}

public enum ScanMatch: Equatable {
    case item(Int)
    case ambiguous([Int])
    case unknown
}

public enum ScanResolver {
    public static func resolve(_ payload: String, items: [Item]) -> ScanMatch {
        let code = payload.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !code.isEmpty else { return .unknown }

        if let position = skuPosition(code) {
            return items.contains { $0.position == position } ? .item(position) : .unknown
        }

        var hits: [Int] = []
        if let digits = significantDigits(code) {
            hits = items.filter { significantDigits($0.ean) == digits }.map(\.position)
        }
        if hits.isEmpty {
            let lowered = code.lowercased()
            hits = items.filter {
                (!$0.manufacturerNumber.isEmpty && $0.manufacturerNumber.lowercased() == lowered)
                    || (!$0.modelType.isEmpty && $0.modelType.lowercased() == lowered)
            }.map(\.position)
        }
        switch hits.count {
        case 0: return .unknown
        case 1: return .item(hits[0])
        default: return .ambiguous(hits.sorted())
        }
    }

    public enum Field: Equatable {
        case ean
        case manufacturerNumber
    }

    public static func field(for code: String) -> Field {
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        let isNumeric = !trimmed.isEmpty && trimmed.allSatisfy(\.isNumber)
        return isNumeric && [8, 12, 13, 14].contains(trimmed.count) ? .ean : .manufacturerNumber
    }

    public static func searchURL(for code: String) -> URL? {
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, var components = URLComponents(string: "https://www.google.com/search") else { return nil }
        components.queryItems = [URLQueryItem(name: "q", value: trimmed)]
        return components.url
    }

    public static func skuPosition(_ code: String) -> Int? {
        let upper = code.uppercased()
        guard upper.hasPrefix("IN-") else { return nil }
        let number = upper.dropFirst(3)
        guard !number.isEmpty, number.allSatisfy(\.isNumber) else { return nil }
        return Int(number)
    }

    public static func significantDigits(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.allSatisfy(\.isNumber) else { return nil }
        let stripped = trimmed.drop { $0 == "0" }
        return stripped.isEmpty ? nil : String(stripped)
    }
}
