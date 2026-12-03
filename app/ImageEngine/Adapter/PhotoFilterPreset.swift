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

    /// Parses standard Adobe/IRIDAS `.cube` 3D LUT text into packed `Float32` RGBA cube data.
    static func parse(_ text: String) throws -> ParsedCubeLUT {
        var dimension: Int?
        var floats: [Float] = []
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
            if keyword == "TITLE" || keyword == "DOMAIN_MIN" || keyword == "DOMAIN_MAX" {
                continue
            }
            if keyword == "LUT_3D_SIZE" {
                guard tokens.count == 2, let parsed = Int(tokens[1]) else {
                    throw CubeLUTError.invalidHeader
                }
                guard (2...64).contains(parsed) else {
                    throw CubeLUTError.unsupportedDimension(parsed)
                }
                dimension = parsed
                floats.reserveCapacity(parsed * parsed * parsed * 4)
                continue
            }
            guard tokens.count == 3,
                  let r = Float(tokens[0]), r.isFinite,
                  let g = Float(tokens[1]), g.isFinite,
                  let b = Float(tokens[2]), b.isFinite else {
                throw CubeLUTError.malformedEntry(lineNumber)
            }
            floats.append(min(1, max(0, r)))
            floats.append(min(1, max(0, g)))
            floats.append(min(1, max(0, b)))
            floats.append(1.0)
        }

        guard let size = dimension else {
            throw CubeLUTError.invalidHeader
        }
        let expectedEntries = size * size * size
        let actualEntries = floats.count / 4
        guard actualEntries == expectedEntries else {
            throw CubeLUTError.entryCountMismatch(expected: expectedEntries, actual: actualEntries)
        }
        let data = floats.withUnsafeBufferPointer { Data(buffer: $0) }
        return ParsedCubeLUT(dimension: size, rgbaFloatData: data)
    }

    static func load(from url: URL) throws -> ParsedCubeLUT {
        let text = try String(contentsOf: url, encoding: .utf8)
        return try parse(text)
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

/// Settings for applying a bundled 3D `.cube` LUT filter preset with adjustable blend intensity (`0...1`).
nonisolated struct PhotoLUTFilterSettings: Codable, Equatable, Hashable, Sendable {
    var preset: PhotoFilterPreset? = nil
    var intensity: Double = 1.0

    var isIdentity: Bool {
        preset == nil || normalized.intensity <= 0
    }

    var intensityPercentage: Int {
        Int((normalized.intensity * 100).rounded())
    }

    var normalized: Self {
        let clamped = intensity.isFinite ? min(1.0, max(0.0, intensity)) : 1.0
        return Self(preset: preset, intensity: clamped)
    }

    /// Applies the selected `.cube` LUT in Core Image space for real-time GPU canvas rendering.
    func applyCI(
        to original: CIImage,
        cubeLoader: (PhotoFilterPreset) throws -> ParsedCubeLUT = { try CubeLUTCache.lut(for: $0) }
    ) -> CIImage? {
        let s = normalized
        guard let preset = s.preset, s.intensity > 0 else {
            return original
        }
        guard let cube = try? cubeLoader(preset) else { return nil }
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
        guard let preset = s.preset, s.intensity > 0 else {
            return image
        }
        let cube = try cubeLoader(preset)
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
