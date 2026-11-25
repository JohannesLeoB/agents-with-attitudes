import Accelerate
import CoreGraphics
import Foundation
import ImageIO

/// A grey raster, rows from the top, 0 black to 255 white.
public struct GrayImage: Sendable {
    public var width: Int
    public var height: Int
    public var pixels: [Float]

    public init(width: Int, height: Int, pixels: [Float]) {
        self.width = width
        self.height = height
        self.pixels = pixels
    }

    public init(width: Int, height: Int, fill: Float = 255) {
        self.init(width: width, height: height, pixels: Array(repeating: fill, count: width * height))
    }
}

public enum PlanCompareError: Error, Equatable {
    case unreadable(URL)
    case empty(URL)
}

/// Compares two sets of drawings: rasters every page, pairs the pages, lays each newer page onto its older one
/// (shift, scale and turn by phase correlation) and gathers the places that differ.
public enum PlanCompare {
    public static func run(older: URL, newer: URL, setup: CompareSetup = CompareSetup()) throws -> PlanComparison {
        let olderSet = try raster(older, dpi: setup.dpi)
        let newerSet = try raster(newer, dpi: setup.dpi)
        let (pairs, unmatched) = pair(olderSet, newerSet)
        var pages: [PlanPagePair] = []
        for match in pairs {
            let below = olderSet[match.older]
            guard let index = match.newer else {
                pages.append(PlanPagePair(olderPage: match.older + 1, newerPage: nil, distance: match.distance, width: below.width,
                                          height: below.height, alignment: nil, findings: [], groups: []))
                continue
            }
            let (laid, alignment) = align(below, newerSet[index], setup: setup)
            var found = findings(below, laid, setup: setup)
            for number in found.findings.indices { found.findings[number].number = number + 1 }
            let groups = group(&found.findings, olderOnly: found.olderOnly, newerOnly: found.newerOnly, width: found.width)
            pages.append(PlanPagePair(olderPage: match.older + 1, newerPage: index + 1, distance: match.distance, width: found.width,
                                      height: found.height, alignment: alignment, findings: found.findings, groups: groups))
        }
        return PlanComparison(setup: setup, olderPages: olderSet.count, newerPages: newerSet.count, pairs: pages,
                              unmatchedNewer: unmatched.map { $0 + 1 })
    }

    // MARK: Raster

    public static func raster(_ url: URL, dpi: Int) throws -> [GrayImage] {
        if url.pathExtension.lowercased() == "pdf" {
            guard let document = CGPDFDocument(url as CFURL) else { throw PlanCompareError.unreadable(url) }
            guard document.numberOfPages > 0 else { throw PlanCompareError.empty(url) }
            return try (1...document.numberOfPages).map { number in
                guard let page = document.page(at: number) else { throw PlanCompareError.empty(url) }
                return raster(page, dpi: dpi)
            }
        }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw PlanCompareError.unreadable(url)
        }
        return [gray(image, width: image.width, height: image.height) { context, size in
            context.draw(image, in: CGRect(origin: .zero, size: size))
        }]
    }

    static func raster(_ page: CGPDFPage, dpi: Int) -> GrayImage {
        let box = page.getBoxRect(.cropBox)
        let turned = page.rotationAngle % 180 != 0
        let factor = CGFloat(dpi) / 72
        let width = max(1, Int(((turned ? box.height : box.width) * factor).rounded()))
        let height = max(1, Int(((turned ? box.width : box.height) * factor).rounded()))
        return gray(nil, width: width, height: height) { context, size in
            context.interpolationQuality = .high
            context.setShouldAntialias(true)
            context.concatenate(page.getDrawingTransform(.cropBox, rect: CGRect(origin: .zero, size: size), rotate: 0, preserveAspectRatio: true))
            context.drawPDFPage(page)
        }
    }

    private static func gray(_: CGImage?, width: Int, height: Int, draw: (CGContext, CGSize) -> Void) -> GrayImage {
        var bytes = [UInt8](repeating: 255, count: width * height)
        bytes.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                          space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
            context.setFillColor(gray: 1, alpha: 1)
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
            draw(context, CGSize(width: width, height: height))
        }
        return GrayImage(width: width, height: height, pixels: bytes.map(Float.init))
    }

    // MARK: Pairing

    /// The page averaged down to size × size and normalised, to tell pages apart.
    static func signature(_ image: GrayImage, size: Int = 160) -> [Float] {
        var values = [Float](repeating: 0, count: size * size)
        image.pixels.withUnsafeBufferPointer { pixels in
            for row in 0..<size {
                let top = row * image.height / size, bottom = max(top + 1, (row + 1) * image.height / size)
                for column in 0..<size {
                    let left = column * image.width / size, right = max(left + 1, (column + 1) * image.width / size)
                    var sum: Float = 0
                    for y in top..<min(bottom, image.height) {
                        for x in left..<min(right, image.width) { sum += pixels[y * image.width + x] }
                    }
                    values[row * size + column] = sum / Float(max(1, (bottom - top) * (right - left)))
                }
            }
        }
        let mean = values.reduce(0, +) / Float(values.count)
        let spread = sqrt(values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Float(values.count)) + 1e-6
        return values.map { ($0 - mean) / spread }
    }

    struct Match {
        let older: Int
        let newer: Int?
        let distance: Double?
    }

    /// Each older page takes the closest newer page still free, when it is clearly closer than the next best.
    static func pair(_ olderSet: [GrayImage], _ newerSet: [GrayImage]) -> ([Match], [Int]) {
        let below = olderSet.map { signature($0) }, above = newerSet.map { signature($0) }
        var taken = Set<Int>()
        var matches: [Match] = []
        for (index, first) in below.enumerated() {
            var costs: [(Double, Int)] = []
            for (other, second) in above.enumerated() where !taken.contains(other) {
                var sum: Float = 0
                for k in 0..<first.count { sum += abs(first[k] - second[k]) }
                costs.append((Double(sum / Float(first.count)), other))
            }
            costs.sort { $0.0 < $1.0 }
            guard let best = costs.first else {
                matches.append(Match(older: index, newer: nil, distance: nil))
                continue
            }
            let next = costs.count > 1 ? costs[1].0 : .infinity
            let distance = (best.0 * 100).rounded() / 100
            if best.0 < 12, best.0 < next * 0.75 {
                taken.insert(best.1)
                matches.append(Match(older: index, newer: best.1, distance: distance))
            } else {
                matches.append(Match(older: index, newer: nil, distance: distance))
            }
        }
        return (matches, newerSet.indices.filter { !taken.contains($0) })
    }

    // MARK: Alignment

    static func powerOfTwo(_ n: Int) -> Int {
        var power = 0
        while (1 << power) < n { power += 1 }
        return power
    }

    static func hanning(_ n: Int) -> [Float] {
        guard n > 1 else { return [1] }
        return (0..<n).map { 0.5 - 0.5 * cos(2 * .pi * Float($0) / Float(n - 1)) }
    }

    /// The top-left height × width of the image, mean-free and windowed, in a field of fieldHeight × fieldWidth.
    static func prepared(_ image: GrayImage, height: Int, width: Int, fieldHeight: Int, fieldWidth: Int) -> [Float] {
        var sum: Float = 0
        for y in 0..<height { for x in 0..<width { sum += image.pixels[y * image.width + x] } }
        let mean = sum / Float(height * width)
        let rows = hanning(height), columns = hanning(width)
        var field = [Float](repeating: 0, count: fieldHeight * fieldWidth)
        for y in 0..<height {
            for x in 0..<width { field[y * fieldWidth + x] = (image.pixels[y * image.width + x] - mean) * rows[y] * columns[x] }
        }
        return field
    }

    /// Normalised cross power spectrum of two fields of the same power-of-two size, back in space.
    static func correlation(_ first: [Float], _ second: [Float], height: Int, width: Int) -> [Float] {
        let count = height * width
        let logWidth = powerOfTwo(width), logHeight = powerOfTwo(height)
        guard let setup = vDSP_create_fftsetup(vDSP_Length(max(logWidth, logHeight)), FFTRadix(kFFTRadix2)) else { return [] }
        defer { vDSP_destroy_fftsetup(setup) }
        var firstReal = first, firstImaginary = [Float](repeating: 0, count: count)
        var secondReal = second, secondImaginary = [Float](repeating: 0, count: count)
        var resultReal = [Float](repeating: 0, count: count), resultImaginary = [Float](repeating: 0, count: count)
        firstReal.withUnsafeMutableBufferPointer { ar in firstImaginary.withUnsafeMutableBufferPointer { ai in
        secondReal.withUnsafeMutableBufferPointer { br in secondImaginary.withUnsafeMutableBufferPointer { bi in
        resultReal.withUnsafeMutableBufferPointer { rr in resultImaginary.withUnsafeMutableBufferPointer { ri in
            var a = DSPSplitComplex(realp: ar.baseAddress!, imagp: ai.baseAddress!)
            var b = DSPSplitComplex(realp: br.baseAddress!, imagp: bi.baseAddress!)
            var r = DSPSplitComplex(realp: rr.baseAddress!, imagp: ri.baseAddress!)
            vDSP_fft2d_zip(setup, &a, 1, 0, vDSP_Length(logWidth), vDSP_Length(logHeight), FFTDirection(FFT_FORWARD))
            vDSP_fft2d_zip(setup, &b, 1, 0, vDSP_Length(logWidth), vDSP_Length(logHeight), FFTDirection(FFT_FORWARD))
            for k in 0..<count {
                let real = ar[k] * br[k] + ai[k] * bi[k]
                let imaginary = ai[k] * br[k] - ar[k] * bi[k]
                let magnitude = sqrt(real * real + imaginary * imaginary) + 1e-9
                rr[k] = real / magnitude
                ri[k] = imaginary / magnitude
            }
            vDSP_fft2d_zip(setup, &r, 1, 0, vDSP_Length(logWidth), vDSP_Length(logHeight), FFTDirection(FFT_INVERSE))
        }}}}}}
        return resultReal
    }

    static func peak(_ field: [Float], height: Int, width: Int) -> (dy: Int, dx: Int, quality: Double) {
        guard !field.isEmpty else { return (0, 0, 0) }
        var best = 0
        for index in 1..<field.count where field[index] > field[best] { best = index }
        let row = best / width, column = best % width
        var mean: Float = 0
        for value in field { mean += abs(value) }
        mean /= Float(field.count)
        return (row <= height / 2 ? row : row - height, column <= width / 2 ? column : column - width, Double(field[best] / (mean + 1e-9)))
    }

    /// Whole-pixel shift that lays the second image onto the first.
    static func offset(_ first: GrayImage, _ second: GrayImage) -> (dy: Int, dx: Int, quality: Double) {
        let height = min(first.height, second.height), width = min(first.width, second.width)
        let fieldHeight = 1 << powerOfTwo(height), fieldWidth = 1 << powerOfTwo(width)
        let field = correlation(prepared(first, height: height, width: width, fieldHeight: fieldHeight, fieldWidth: fieldWidth),
                                prepared(second, height: height, width: width, fieldHeight: fieldHeight, fieldWidth: fieldWidth),
                                height: fieldHeight, width: fieldWidth)
        let found = peak(field, height: fieldHeight, width: fieldWidth)
        return (-found.dy, -found.dx, found.quality)
    }

    /// log(1 + |FFT|), centred.
    static func spectrum(_ image: GrayImage, height: Int, width: Int, fieldHeight: Int, fieldWidth: Int) -> [Float] {
        let count = fieldHeight * fieldWidth
        let logWidth = powerOfTwo(fieldWidth), logHeight = powerOfTwo(fieldHeight)
        guard let setup = vDSP_create_fftsetup(vDSP_Length(max(logWidth, logHeight)), FFTRadix(kFFTRadix2)) else { return [] }
        defer { vDSP_destroy_fftsetup(setup) }
        var real = prepared(image, height: height, width: width, fieldHeight: fieldHeight, fieldWidth: fieldWidth)
        var imaginary = [Float](repeating: 0, count: count)
        real.withUnsafeMutableBufferPointer { r in imaginary.withUnsafeMutableBufferPointer { i in
            var split = DSPSplitComplex(realp: r.baseAddress!, imagp: i.baseAddress!)
            vDSP_fft2d_zip(setup, &split, 1, 0, vDSP_Length(logWidth), vDSP_Length(logHeight), FFTDirection(FFT_FORWARD))
        }}
        var centred = [Float](repeating: 0, count: count)
        for y in 0..<fieldHeight {
            let row = (y + fieldHeight / 2) % fieldHeight
            for x in 0..<fieldWidth {
                let k = row * fieldWidth + (x + fieldWidth / 2) % fieldWidth
                centred[y * fieldWidth + x] = log1p(sqrt(real[k] * real[k] + imaginary[k] * imaginary[k]))
            }
        }
        return centred
    }

    /// Log-polar sampling over half a turn, since the magnitude spectrum is symmetric.
    static func logPolar(_ field: [Float], height: Int, width: Int, radii: Int = 256, angles: Int = 360) -> (samples: [Float], base: Double) {
        let middleY = Double(height) / 2, middleX = Double(width) / 2
        let base = log(min(middleY, middleX)) / Double(radii)
        var samples = [Float](repeating: 0, count: radii * angles)
        for ring in 0..<radii {
            let radius = exp(Double(ring) * base)
            for step in 0..<angles {
                let angle = Double.pi * Double(step) / Double(angles)
                let y = min(height - 1, max(0, Int(middleY + radius * sin(angle))))
                let x = min(width - 1, max(0, Int(middleX + radius * cos(angle))))
                samples[ring * angles + step] = field[y * width + x]
            }
        }
        return (samples, base)
    }

    static func scaleAndTurn(_ first: GrayImage, _ second: GrayImage) -> (scale: Double, degrees: Double, quality: Double) {
        let height = min(first.height, second.height), width = min(first.width, second.width)
        let fieldHeight = 1 << powerOfTwo(height), fieldWidth = 1 << powerOfTwo(width)
        let radii = 256, angles = 360
        let (polarFirst, base) = logPolar(spectrum(first, height: height, width: width, fieldHeight: fieldHeight, fieldWidth: fieldWidth),
                                          height: fieldHeight, width: fieldWidth, radii: radii, angles: angles)
        let (polarSecond, _) = logPolar(spectrum(second, height: height, width: width, fieldHeight: fieldHeight, fieldWidth: fieldWidth),
                                        height: fieldHeight, width: fieldWidth, radii: radii, angles: angles)
        let rows = 1 << powerOfTwo(radii), columns = 1 << powerOfTwo(angles)
        func field(_ samples: [Float]) -> [Float] {
            let mean = samples.reduce(0, +) / Float(samples.count)
            let windowRows = hanning(radii), windowColumns = hanning(angles)
            var out = [Float](repeating: 0, count: rows * columns)
            for y in 0..<radii { for x in 0..<angles { out[y * columns + x] = (samples[y * angles + x] - mean) * windowRows[y] * windowColumns[x] } }
            return out
        }
        let found = peak(correlation(field(polarFirst), field(polarSecond), height: rows, width: columns), height: rows, width: columns)
        return (exp(Double(found.dy) * base), Double(found.dx) * 180 / Double(angles), found.quality)
    }

    /// Scales and turns about the middle, then shifts; each target pixel samples its source bilinearly.
    static func transformed(_ image: GrayImage, scale: Double, degrees: Double, dy: Double = 0, dx: Double = 0) -> GrayImage {
        let width = image.width, height = image.height
        let middleX = Double(width) / 2, middleY = Double(height) / 2
        let angle = degrees * .pi / 180
        let c = cos(angle) / scale, s = sin(angle) / scale
        var out = [Float](repeating: 255, count: width * height)
        image.pixels.withUnsafeBufferPointer { pixels in
            out.withUnsafeMutableBufferPointer { target in
                for y in 0..<height {
                    let v = Double(y) - middleY + dy
                    for x in 0..<width {
                        let u = Double(x) - middleX + dx
                        let sourceX = middleX + c * u + s * v
                        let sourceY = middleY - s * u + c * v
                        let left = Int(sourceX.rounded(.down)), top = Int(sourceY.rounded(.down))
                        guard left >= 0, top >= 0, left + 1 < width, top + 1 < height else { continue }
                        let tx = Float(sourceX - Double(left)), ty = Float(sourceY - Double(top))
                        let p00 = pixels[top * width + left], p01 = pixels[top * width + left + 1]
                        let p10 = pixels[(top + 1) * width + left], p11 = pixels[(top + 1) * width + left + 1]
                        target[y * width + x] = (p00 * (1 - tx) + p01 * tx) * (1 - ty) + (p10 * (1 - tx) + p11 * tx) * ty
                    }
                }
            }
        }
        return GrayImage(width: width, height: height, pixels: out)
    }

    public static func align(_ older: GrayImage, _ newer: GrayImage, setup: CompareSetup = CompareSetup(), turning: Bool = true) -> (GrayImage, PlanAlignment) {
        var alignment = PlanAlignment()
        if turning {
            let found = scaleAndTurn(older, newer)
            alignment.turnQuality = (found.quality * 10).rounded() / 10
            let range = setup.scaleRange
            if found.scale > range[0], found.scale < range[1], abs(found.degrees) < setup.largestTurn, found.quality > setup.turnQuality {
                alignment.scale = found.scale
                alignment.degrees = found.degrees
            }
        }
        let turned = alignment.scale != 1 || alignment.degrees != 0
        var laid = turned ? transformed(newer, scale: alignment.scale, degrees: alignment.degrees) : newer
        var shift = offset(older, laid)
        laid = transformed(newer, scale: alignment.scale, degrees: alignment.degrees, dy: Double(shift.dy), dx: Double(shift.dx))
        let rest = offset(older, laid)
        if rest.dy != 0 || rest.dx != 0 {
            shift = (shift.dy + rest.dy, shift.dx + rest.dx, rest.quality)
            laid = transformed(newer, scale: alignment.scale, degrees: alignment.degrees, dy: Double(shift.dy), dx: Double(shift.dx))
        }
        alignment.dy = shift.dy
        alignment.dx = shift.dx
        alignment.quality = (shift.quality * 10).rounded() / 10
        alignment.scale = (alignment.scale * 1e5).rounded() / 1e5
        alignment.degrees = (alignment.degrees * 1e3).rounded() / 1e3
        return (laid, alignment)
    }

    // MARK: Findings

    static func change(olderOnly: Int, newerOnly: Int) -> PlanChange {
        newerOnly < Int(Double(olderOnly) * 0.25) ? .removed : olderOnly < Int(Double(newerOnly) * 0.25) ? .added : .changed
    }

    struct Found {
        var findings: [PlanFinding]
        let olderOnly: [Bool]
        let newerOnly: [Bool]
        let width: Int
        let height: Int
    }

    /// Changed pixels counted in cells; neighbouring busy cells make one finding, findings too large are split at their thinnest place.
    static func findings(_ older: GrayImage, _ newer: GrayImage, setup: CompareSetup) -> Found {
        let height = min(older.height, newer.height), width = min(older.width, newer.width)
        let threshold = Float(setup.threshold)
        var differs = [Bool](repeating: false, count: width * height)
        var olderOnly = differs, newerOnly = differs
        for y in 0..<height {
            for x in 0..<width {
                let below = older.pixels[y * older.width + x], above = newer.pixels[y * newer.width + x]
                guard abs(below - above) > threshold else { continue }
                let k = y * width + x
                differs[k] = true
                if below < above { olderOnly[k] = true } else if above < below { newerOnly[k] = true }
            }
        }
        let cell = setup.cell
        let rows = height / cell, columns = width / cell
        var busy = [Int](repeating: 0, count: rows * columns), olderCells = busy, newerCells = busy
        for y in 0..<rows * cell {
            for x in 0..<columns * cell {
                let k = y * width + x, c = (y / cell) * columns + x / cell
                if differs[k] { busy[c] += 1 }
                if olderOnly[k] { olderCells[c] += 1 }
                if newerOnly[k] { newerCells[c] += 1 }
            }
        }
        let dense = max(2, cell * cell / 5)
        var seen = [Bool](repeating: false, count: rows * columns)
        func sum(_ field: [Int], _ top: Int, _ bottom: Int, _ left: Int, _ right: Int) -> Int {
            var total = 0
            for y in top..<bottom { for x in left..<right { total += field[y * columns + x] } }
            return total
        }
        var found: [PlanFinding] = []
        for row in 0..<rows {
            for column in 0..<columns {
                let start = row * columns + column
                guard busy[start] >= dense, !seen[start] else { continue }
                var stack = [(row, column)]
                seen[start] = true
                var ys: [Int] = [], xs: [Int] = []
                while let (y, x) = stack.popLast() {
                    ys.append(y)
                    xs.append(x)
                    for (ny, nx) in [(y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)] where ny >= 0 && ny < rows && nx >= 0 && nx < columns {
                        let next = ny * columns + nx
                        if busy[next] >= dense, !seen[next] {
                            seen[next] = true
                            stack.append((ny, nx))
                        }
                    }
                }
                guard ys.count >= setup.minimumCells, let top = ys.min(), let bottom = ys.max(), let left = xs.min(), let right = xs.max() else { continue }
                let olderCount = sum(olderCells, top, bottom + 1, left, right + 1), newerCount = sum(newerCells, top, bottom + 1, left, right + 1)
                found.append(PlanFinding(number: 0, x: left * cell, y: top * cell, width: (right + 1 - left) * cell, height: (bottom + 1 - top) * cell,
                                         change: change(olderOnly: olderCount, newerOnly: newerCount),
                                         pixels: sum(busy, top, bottom + 1, left, right + 1), olderOnly: olderCount, newerOnly: newerCount))
            }
        }
        let largest = Int(setup.largestFinding / setup.millimetresPerPixel)
        func count(_ mask: [Bool], _ finding: PlanFinding) -> Int {
            var total = 0
            for y in finding.y..<min(height, finding.y + finding.height) {
                for x in finding.x..<min(width, finding.x + finding.width) where mask[y * width + x] { total += 1 }
            }
            return total
        }
        var done: [PlanFinding] = []
        var stack = found
        while let finding = stack.popLast() {
            if finding.width <= largest, finding.height <= largest {
                done.append(finding)
                continue
            }
            let across = finding.width >= finding.height
            let length = across ? finding.width : finding.height
            var profile = [Int](repeating: 0, count: length)
            for y in finding.y..<min(height, finding.y + finding.height) {
                for x in finding.x..<min(width, finding.x + finding.width) where differs[y * width + x] {
                    profile[across ? x - finding.x : y - finding.y] += 1
                }
            }
            let low = length / 3, high = max(length / 3 + 1, 2 * length / 3)
            var cut = length / 2
            if high > low {
                cut = low
                for k in low..<min(high, length) where profile[k] < profile[cut] { cut = k }
            }
            var first = finding, second = finding
            if across {
                first.width = cut
                second.x = finding.x + cut
                second.width = finding.width - cut
            } else {
                first.height = cut
                second.y = finding.y + cut
                second.height = finding.height - cut
            }
            for var part in [first, second] where part.width >= cell && part.height >= cell {
                let olderCount = count(olderOnly, part), newerCount = count(newerOnly, part)
                guard olderCount + newerCount >= 12 else { continue }
                part.olderOnly = olderCount
                part.newerOnly = newerCount
                part.pixels = count(differs, part)
                part.change = change(olderOnly: olderCount, newerOnly: newerCount)
                stack.append(part)
            }
        }
        done.sort { $0.pixels > $1.pixels }
        return Found(findings: done, olderOnly: olderOnly, newerOnly: newerOnly, width: width, height: height)
    }

    // MARK: Groups

    /// Findings whose changed pixels look alike and are about the same size share a group.
    static func group(_ findings: inout [PlanFinding], olderOnly: [Bool], newerOnly: [Bool], width: Int, edge: Int = 28,
                      likeness: Float = 0.62) -> [PlanGroup] {
        func stamp(_ finding: PlanFinding) -> [Float]? {
            guard finding.width > 0, finding.height > 0 else { return nil }
            var values = [Float](repeating: 0, count: edge * edge)
            for y in 0..<edge {
                let sourceY = min(finding.height - 1, y * finding.height / edge)
                for x in 0..<edge {
                    let sourceX = min(finding.width - 1, x * finding.width / edge)
                    let k = (finding.y + sourceY) * width + finding.x + sourceX
                    guard k < olderOnly.count else { continue }
                    let on = switch finding.change {
                    case .added: newerOnly[k]
                    case .removed: olderOnly[k]
                    case .changed: olderOnly[k] || newerOnly[k]
                    }
                    values[y * edge + x] = on ? 255 : 0
                }
            }
            let mean = values.reduce(0, +) / Float(values.count)
            values = values.map { $0 - mean }
            let norm = sqrt(values.reduce(0) { $0 + $1 * $1 })
            return norm > 1e-6 ? values.map { $0 / norm } : nil
        }
        struct Kind {
            var number: Int
            var pattern: [Float]
            var members: [Int]
            var width: Int
            var height: Int
            var change: PlanChange
        }
        var kinds: [Kind] = []
        for index in findings.indices {
            guard let pattern = stamp(findings[index]) else {
                findings[index].group = 0
                continue
            }
            if let match = kinds.firstIndex(where: { kind in
                var dot: Float = 0
                for k in 0..<pattern.count { dot += pattern[k] * kind.pattern[k] }
                return dot > likeness && abs(findings[index].width - kind.width) < max(14, Int(Double(kind.width) * 0.4))
                    && abs(findings[index].height - kind.height) < max(14, Int(Double(kind.height) * 0.4))
            }) {
                kinds[match].members.append(findings[index].number)
                findings[index].group = kinds[match].number
            } else {
                kinds.append(Kind(number: kinds.count + 1, pattern: pattern, members: [findings[index].number], width: findings[index].width,
                                  height: findings[index].height, change: findings[index].change))
                findings[index].group = kinds.count
            }
        }
        return kinds.filter { $0.members.count > 1 }
            .map { PlanGroup(number: $0.number, count: $0.members.count, change: $0.change, members: $0.members) }
            .sorted { $0.count > $1.count }
    }
}
