import CoreGraphics
import CoreImage
import Foundation

/// Built-in 12 original offline 3D `.cube` LUT filter presets for F-09.
nonisolated enum PhotoFilterPreset: String, CaseIterable, Identifiable, Codable, Equatable, Hashable, Sendable {
    case warmPaper = "warm-paper"
    case birthdayCandle = "birthday-candle"
    case sunnyAfternoon = "sunny-afternoon"
    case sakuraPastel = "sakura-pastel"
    case kodakGold = "kodak-gold"
    case fujiFresh = "fuji-fresh"
    case sunsetGlow = "sunset-glow"
    case vintageFade = "vintage-fade"
    case nordicCool = "nordic-cool"
    case forestMood = "forest-mood"
    case classicBW = "classic-bw"
    case warmSepia = "warm-sepia"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .warmPaper: "暖纸相册"
        case .birthdayCandle: "烛光微醺"
        case .sunnyAfternoon: "晴日午后"
        case .sakuraPastel: "樱粉柔雾"
        case .kodakGold: "暖金胶片"
        case .fujiFresh: "清新青绿"
        case .sunsetGlow: "晚霞橘光"
        case .vintageFade: "复古褪色"
        case .nordicCool: "清冷蓝调"
        case .forestMood: "森系深绿"
        case .classicBW: "经典黑白"
        case .warmSepia: "旧时光棕"
        }
    }

    var accessibilityID: String { "photo-editor-filter-\(rawValue)" }

    /// Representative sRGB tint swatch shown beside the preset name in the UI grid.
    var swatchRGB: (red: Double, green: Double, blue: Double) {
        switch self {
        case .warmPaper: (0.91, 0.80, 0.65)
        case .birthdayCandle: (0.94, 0.66, 0.34)
        case .sunnyAfternoon: (0.95, 0.83, 0.45)
        case .sakuraPastel: (0.94, 0.75, 0.82)
        case .kodakGold: (0.89, 0.72, 0.36)
        case .fujiFresh: (0.42, 0.74, 0.67)
        case .sunsetGlow: (0.92, 0.54, 0.38)
        case .vintageFade: (0.76, 0.68, 0.58)
        case .nordicCool: (0.48, 0.66, 0.86)
        case .forestMood: (0.31, 0.55, 0.39)
        case .classicBW: (0.50, 0.50, 0.50)
        case .warmSepia: (0.68, 0.54, 0.38)
        }
    }

    /// Resolves the bundled `.cube` LUT file inside `IOSPS.app/Contents/Resources/LUTs/`.
    func bundledURL(in bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: rawValue, withExtension: "cube", subdirectory: "LUTs")
    }
}

/// Errors thrown when loading or parsing a standard `.cube` 3D LUT.
nonisolated enum CubeLUTError: Error, LocalizedError, Equatable, Sendable {
    case missingResource(String)
    case invalidHeader
    case unsupportedDimension(Int)
    case malformedEntry(Int)
    case entryCountMismatch(expected: Int, actual: Int)

    var errorDescription: String? {
        switch self {
        case .missingResource(let name): "无法找到内置滤镜数据（\(name)）。"
        case .invalidHeader: "滤镜查找表缺少有效的 LUT_3D_SIZE 声明。"
        case .unsupportedDimension(let size): "不支持的 3D LUT 尺寸：\(size)。"
        case .malformedEntry(let line): "滤镜查找表第 \(line) 行格式无效。"
        case .entryCountMismatch(let expected, let actual): "滤镜查找表数据点数量不匹配（预期 \(expected)，实际 \(actual)）。"
        }
    }
}

/// Parsed 3D LUT stored in Core Image `CIColorCube` float32 RGBA memory order (R fastest, G middle, B slowest).
nonisolated struct ParsedCubeLUT: Equatable, Sendable {
    let dimension: Int
    let rgbaFloatData: Data

    /// Parses standard Adobe/IRIDAS `.cube` 1D or 3D LUT text into packed `Float32` RGBA cube data.
    /// Automatically resamples 65³ industry LUTs down to 33³ so Core Image `CIColorCube` (max 64) succeeds.
    static func parse(_ text: String) throws -> ParsedCubeLUT {
        var dimension3D: Int?
        var dimension1D: Int?
        var domainMin: (Float, Float, Float) = (0, 0, 0)
        var domainMax: (Float, Float, Float) = (1, 1, 1)
        var rgbTriples: [Float] = []
        var lineNumber = 0

        for rawLine in text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
            lineNumber += 1
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty || line.hasPrefix("#") {
                continue
            }
            let tokens = line.split(whereSeparator: \.isWhitespace)
            guard let head = tokens.first else { continue }
            let keyword = head.uppercased()
            if keyword == "TITLE" {
                continue
            }
            if keyword == "DOMAIN_MIN" {
                if tokens.count == 4,
                   let r = Float(tokens[1]), r.isFinite,
                   let g = Float(tokens[2]), g.isFinite,
                   let b = Float(tokens[3]), b.isFinite {
                    domainMin = (r, g, b)
                }
                continue
            }
            if keyword == "DOMAIN_MAX" {
                if tokens.count == 4,
                   let r = Float(tokens[1]), r.isFinite,
                   let g = Float(tokens[2]), g.isFinite,
                   let b = Float(tokens[3]), b.isFinite {
                    domainMax = (r, g, b)
                }
                continue
            }
            if keyword == "LUT_3D_SIZE" {
                guard tokens.count == 2, let parsed = Int(tokens[1]) else {
                    throw CubeLUTError.invalidHeader
                }
                guard (2...65).contains(parsed) else {
                    throw CubeLUTError.unsupportedDimension(parsed)
                }
                dimension3D = parsed
                rgbTriples.reserveCapacity(parsed * parsed * parsed * 3)
                continue
            }
            if keyword == "LUT_1D_SIZE" {
                guard tokens.count == 2, let parsed = Int(tokens[1]) else {
                    throw CubeLUTError.invalidHeader
                }
                guard (2...4096).contains(parsed) else {
                    throw CubeLUTError.unsupportedDimension(parsed)
                }
                dimension1D = parsed
                rgbTriples.reserveCapacity(parsed * 3)
                continue
            }
            guard tokens.count == 3,
                  let r = Float(tokens[0]), r.isFinite,
                  let g = Float(tokens[1]), g.isFinite,
                  let b = Float(tokens[2]), b.isFinite else {
                throw CubeLUTError.malformedEntry(lineNumber)
            }
            let sr = domainMax.0 - domainMin.0 > 1e-6 ? 1.0 / (domainMax.0 - domainMin.0) : 1.0
            let sg = domainMax.1 - domainMin.1 > 1e-6 ? 1.0 / (domainMax.1 - domainMin.1) : 1.0
            let sb = domainMax.2 - domainMin.2 > 1e-6 ? 1.0 / (domainMax.2 - domainMin.2) : 1.0
            rgbTriples.append(min(1, max(0, (r - domainMin.0) * sr)))
            rgbTriples.append(min(1, max(0, (g - domainMin.1) * sg)))
            rgbTriples.append(min(1, max(0, (b - domainMin.2) * sb)))
        }

        if let size = dimension3D {
            let expectedEntries = size * size * size
            let actualEntries = rgbTriples.count / 3
            guard actualEntries == expectedEntries else {
                throw CubeLUTError.entryCountMismatch(expected: expectedEntries, actual: actualEntries)
            }
            if size == 65 {
                return Self.resample3D(rgbTriples, from: 65, to: 33)
            }
            var floats: [Float] = []
            floats.reserveCapacity(expectedEntries * 4)
            var idx = 0
            while idx + 2 < rgbTriples.count {
                floats.append(rgbTriples[idx])
                floats.append(rgbTriples[idx + 1])
                floats.append(rgbTriples[idx + 2])
                floats.append(1.0)
                idx += 3
            }
            let data = floats.withUnsafeBufferPointer { Data(buffer: $0) }
            return ParsedCubeLUT(dimension: size, rgbaFloatData: data)
        }

        if let size1D = dimension1D {
            let actualEntries = rgbTriples.count / 3
            guard actualEntries == size1D else {
                throw CubeLUTError.entryCountMismatch(expected: size1D, actual: actualEntries)
            }
            return Self.expand1DTo3D(rgbTriples, count: size1D, targetDimension: 17)
        }

        throw CubeLUTError.invalidHeader
    }

    private static func resample3D(_ triples: [Float], from dim: Int, to target: Int) -> ParsedCubeLUT {
        @inline(__always)
        func sample(_ r: Int, _ g: Int, _ b: Int, _ ch: Int) -> Float {
            triples[(r + dim * (g + dim * b)) * 3 + ch]
        }
        var floats: [Float] = []
        floats.reserveCapacity(target * target * target * 4)
        let scale = Float(dim - 1) / Float(target - 1)
        for bi in 0..<target {
            let bf = Float(bi) * scale
            let b0 = Int(bf.rounded(.down))
            let b1 = min(dim - 1, b0 + 1)
            let bt = bf - Float(b0)
            for gi in 0..<target {
                let gf = Float(gi) * scale
                let g0 = Int(gf.rounded(.down))
                let g1 = min(dim - 1, g0 + 1)
                let gt = gf - Float(g0)
                for ri in 0..<target {
                    let rf = Float(ri) * scale
                    let r0 = Int(rf.rounded(.down))
                    let r1 = min(dim - 1, r0 + 1)
                    let rt = rf - Float(r0)
                    for ch in 0..<3 {
                        let c00 = sample(r0, g0, b0, ch) * (1 - rt) + sample(r1, g0, b0, ch) * rt
                        let c10 = sample(r0, g1, b0, ch) * (1 - rt) + sample(r1, g1, b0, ch) * rt
                        let c01 = sample(r0, g0, b1, ch) * (1 - rt) + sample(r1, g0, b1, ch) * rt
                        let c11 = sample(r0, g1, b1, ch) * (1 - rt) + sample(r1, g1, b1, ch) * rt
                        let c0 = c00 * (1 - gt) + c10 * gt
                        let c1 = c01 * (1 - gt) + c11 * gt
                        floats.append(min(1, max(0, c0 * (1 - bt) + c1 * bt)))
                    }
                    floats.append(1.0)
                }
            }
        }
        let data = floats.withUnsafeBufferPointer { Data(buffer: $0) }
        return ParsedCubeLUT(dimension: target, rgbaFloatData: data)
    }

    private static func expand1DTo3D(_ triples: [Float], count: Int, targetDimension target: Int) -> ParsedCubeLUT {
        func evalChannel(_ ch: Int, x: Float) -> Float {
            let pos = min(Float(count - 1), max(0, x * Float(count - 1)))
            let i0 = Int(pos.rounded(.down))
            let i1 = min(count - 1, i0 + 1)
            let t = pos - Float(i0)
            return triples[i0 * 3 + ch] * (1 - t) + triples[i1 * 3 + ch] * t
        }
        var floats: [Float] = []
        floats.reserveCapacity(target * target * target * 4)
        for bi in 0..<target {
            let b = Float(bi) / Float(target - 1)
            for gi in 0..<target {
                let g = Float(gi) / Float(target - 1)
                for ri in 0..<target {
                    let r = Float(ri) / Float(target - 1)
                    floats.append(evalChannel(0, x: r))
                    floats.append(evalChannel(1, x: g))
                    floats.append(evalChannel(2, x: b))
                    floats.append(1.0)
                }
            }
        }
        let data = floats.withUnsafeBufferPointer { Data(buffer: $0) }
        return ParsedCubeLUT(dimension: target, rgbaFloatData: data)
    }

    static func load(from url: URL) throws -> ParsedCubeLUT {
        let text = try String(contentsOf: url, encoding: .utf8)
        return try parse(text)
    }
}

/// Thread-safe registry resolving bundled AssetPacks and user-imported `.cube` LUT IDs to local file URLs.
nonisolated enum StudioLUTRegistry {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var registeredURLs: [String: URL] = [:]

    static func register(id: String, url: URL) {
        lock.withLock {
            registeredURLs[id] = url.standardizedFileURL
        }
    }

    static func resolveURL(id: String?, path: String?, bundle: Bundle = .main) -> URL? {
        if let id, let url = lock.withLock({ registeredURLs[id] }),
           FileManager.default.isReadableFile(atPath: url.path) {
            return url
        }
        if let id, let bundled = bundle.url(forResource: id, withExtension: "cube", subdirectory: "AssetPacks/gtg-color-grading") {
            return bundled
        }
        if let id, let builtin = bundle.url(forResource: id, withExtension: "cube", subdirectory: "LUTs") {
            return builtin
        }
        if let path, !path.isEmpty {
            let candidate = URL(fileURLWithPath: path)
            if FileManager.default.isReadableFile(atPath: candidate.path) {
                return candidate
            }
        }
        return nil
    }
}

/// Thread-safe in-memory cache of parsed `.cube` LUT buffers for responsive live previews.
nonisolated enum CubeLUTCache {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var byURL: [URL: ParsedCubeLUT] = [:]

    static func lut(for preset: PhotoFilterPreset, bundle: Bundle = .main) throws -> ParsedCubeLUT {
        guard let url = preset.bundledURL(in: bundle) else {
            throw CubeLUTError.missingResource("\(preset.rawValue).cube")
        }
        return try lut(at: url)
    }

    static func lut(at url: URL) throws -> ParsedCubeLUT {
        let key = url.standardizedFileURL
        if let cached = lock.withLock({ byURL[key] }) {
            return cached
        }
        let parsed = try ParsedCubeLUT.load(from: key)
        lock.withLock {
            byURL[key] = parsed
        }
        return parsed
    }
}

/// Settings for applying a bundled or imported 3D `.cube` LUT filter preset with adjustable blend intensity (`0...1`).
nonisolated struct PhotoLUTFilterSettings: Codable, Equatable, Hashable, Sendable {
    var preset: PhotoFilterPreset? = nil
    var intensity: Double = 1.0
    var externalLUTID: String? = nil
    var externalLUTName: String? = nil
    var externalLUTPath: String? = nil

    init(
        preset: PhotoFilterPreset? = nil,
        intensity: Double = 1.0,
        externalLUTID: String? = nil,
        externalLUTName: String? = nil,
        externalLUTPath: String? = nil
    ) {
        self.preset = preset
        self.intensity = intensity
        self.externalLUTID = externalLUTID
        self.externalLUTName = externalLUTName
        self.externalLUTPath = externalLUTPath
    }

    var hasExternalSelection: Bool {
        (externalLUTID?.isEmpty == false) || (externalLUTPath?.isEmpty == false)
    }

    var resolvedDisplayName: String? {
        if let preset { return preset.displayName }
        if let externalLUTName, !externalLUTName.isEmpty { return externalLUTName }
        if let externalLUTID, !externalLUTID.isEmpty { return externalLUTID }
        return nil
    }

    var isIdentity: Bool {
        (preset == nil && !hasExternalSelection) || normalized.intensity <= 0
    }

    var intensityPercentage: Int {
        Int((normalized.intensity * 100).rounded())
    }

    var normalized: Self {
        let clamped = intensity.isFinite ? min(1.0, max(0.0, intensity)) : 1.0
        return Self(
            preset: preset,
            intensity: clamped,
            externalLUTID: preset == nil ? externalLUTID : nil,
            externalLUTName: preset == nil ? externalLUTName : nil,
            externalLUTPath: preset == nil ? externalLUTPath : nil
        )
    }

    private func resolveCube(
        cubeLoader: (PhotoFilterPreset) throws -> ParsedCubeLUT
    ) throws -> ParsedCubeLUT? {
        let s = normalized
        guard s.intensity > 0 else { return nil }
        if let preset = s.preset {
            return try cubeLoader(preset)
        }
        if let url = StudioLUTRegistry.resolveURL(id: s.externalLUTID, path: s.externalLUTPath) {
            return try CubeLUTCache.lut(at: url)
        }
        if let id = s.externalLUTID ?? s.externalLUTName {
            throw CubeLUTError.missingResource(id)
        }
        return nil
    }

    /// Applies the selected `.cube` LUT in Core Image space for real-time GPU canvas rendering.
    func applyCI(
        to original: CIImage,
        cubeLoader: (PhotoFilterPreset) throws -> ParsedCubeLUT = { try CubeLUTCache.lut(for: $0) }
    ) -> CIImage? {
        let s = normalized
        guard !s.isIdentity else {
            return original
        }
        guard let cube = try? resolveCube(cubeLoader: cubeLoader) else { return nil }
        let filtered = original.applyingFilter("CIColorCube", parameters: [
            "inputCubeDimension": cube.dimension,
            "inputCubeData": cube.rgbaFloatData,
        ])
        if s.intensity >= 1.0 {
            return filtered.cropped(to: original.extent)
        }
        return original.applyingFilter("CIDissolveTransition", parameters: [
            kCIInputTargetImageKey: filtered,
            kCIInputTimeKey: s.intensity,
        ]).cropped(to: original.extent)
    }

    /// Applies the selected `.cube` LUT via Core Image `CIColorCube` and linearly blends by `intensity`.
    func apply(
        to image: CGImage,
        cubeLoader: (PhotoFilterPreset) throws -> ParsedCubeLUT = { try CubeLUTCache.lut(for: $0) }
    ) throws -> CGImage {
        let s = normalized
        guard !s.isIdentity, let cube = try resolveCube(cubeLoader: cubeLoader) else {
            return image
        }
        let width = image.width
        let height = image.height
        let extent = CGRect(x: 0, y: 0, width: width, height: height)
        let original = CIImage(cgImage: image)
        let filtered = original.applyingFilter("CIColorCube", parameters: [
            "inputCubeDimension": cube.dimension,
            "inputCubeData": cube.rgbaFloatData,
        ])
        let output: CIImage
        if s.intensity >= 1.0 {
            output = filtered
        } else {
            output = original.applyingFilter("CIDissolveTransition", parameters: [
                kCIInputTargetImageKey: filtered,
                kCIInputTimeKey: s.intensity,
            ])
        }
        return try PixelAdjust.render(output.cropped(to: extent), width: width, height: height, isMask: false)
    }
}
