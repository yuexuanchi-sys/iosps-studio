import CoreGraphics
import Foundation
import SwiftUI

/// Five chapters arranged in the circular spatial atelier hall band.
public enum AtelierChapter: Int, CaseIterable, Identifiable, Codable, Sendable {
    case keepsake = 0
    case memories = 1
    case photo = 2
    case movie = 3
    case video = 4

    public var id: Int { rawValue }

    public var code: String {
        String(format: "%02d", rawValue + 1)
    }

    public var title: String {
        switch self {
        case .keepsake: "拾光扉页"
        case .memories: "作品回忆"
        case .photo: "修图工坊"
        case .movie: "回忆短片"
        case .video: "视频剪辑"
        }
    }

    public var subtitle: String {
        switch self {
        case .keepsake: "专属祝福与立体拾光盒"
        case .memories: "按时间重温保存的修图作品"
        case .photo: "调色、图层、贴纸与拼图"
        case .movie: "照片套用模板一键生成短片"
        case .video: "多轨拼接、转场配乐与字幕"
        }
    }

    public var symbolName: String {
        switch self {
        case .keepsake: "book.pages"
        case .memories: "photo.on.rectangle.angled"
        case .photo: "slider.horizontal.3"
        case .movie: "film.stack"
        case .video: "scissors"
        }
    }

    public var destination: HomeDestination? {
        switch self {
        case .keepsake: nil
        case .memories: .memories
        case .photo: .photo
        case .movie: .movie
        case .video: .video
        }
    }

    public var accessibilityIdentifier: String {
        destination?.accessibilityIdentifier ?? "home-entry-keepsake"
    }
}

/// Pure, unit-testable circular chapter-band state machine with persisted resting chapter memory.
public struct AtelierChapterStripState: Equatable, Sendable {
    public static let storageKey = "iosps.home.lastAtelierChapter"

    public private(set) var activeChapter: AtelierChapter
    public private(set) var rapidStepCount: Int = 0

    public init(activeChapter: AtelierChapter = .keepsake) {
        self.activeChapter = activeChapter
    }

    public init(defaults: UserDefaults) {
        let raw = defaults.object(forKey: Self.storageKey) as? Int ?? 0
        self.activeChapter = AtelierChapter(rawValue: raw) ?? .keepsake
    }

    public var counterLabel: String {
        "\(activeChapter.code) / 0\(AtelierChapter.allCases.count)"
    }

    /// Circularly advances the focused chapter (wrapping infinitely around 0...4).
    public mutating func step(by delta: Int, persistTo defaults: UserDefaults? = nil) {
        let count = AtelierChapter.allCases.count
        let nextRaw = ((activeChapter.rawValue + delta) % count + count) % count
        activeChapter = AtelierChapter(rawValue: nextRaw) ?? .keepsake
        rapidStepCount += 1
        defaults?.set(activeChapter.rawValue, forKey: Self.storageKey)
    }

    public mutating func select(_ chapter: AtelierChapter, persistTo defaults: UserDefaults? = nil) {
        activeChapter = chapter
        rapidStepCount += 1
        defaults?.set(activeChapter.rawValue, forKey: Self.storageKey)
    }

    public mutating func settleRapidSwitching() {
        rapidStepCount = 0
    }

    /// Shortest circular distance (`-2...2`) from `activeChapter` to `chapter`.
    public func relativeOffset(of chapter: AtelierChapter) -> Int {
        let count = AtelierChapter.allCases.count
        var diff = chapter.rawValue - activeChapter.rawValue
        if diff > count / 2 { diff -= count }
        if diff < -count / 2 { diff += count }
        return diff
    }
}

/// Pure, unit-testable state machine for the interactive 360° 6-layer deconstructable "拾光盒".
public struct KeepsakeBox3DState: Equatable, Sendable {
    public enum MaterialStyle: String, CaseIterable, Identifiable, Codable, Sendable {
        case clearGlass
        case frostedPaper

        public var id: String { rawValue }

        public var displayName: String {
            switch self {
            case .clearGlass: "澄澈玻璃"
            case .frostedPaper: "磨砂宣纸"
            }
        }

        public var descriptionText: String {
            switch self {
            case .clearGlass: "透亮折射微光，通透端详六层记忆夹层"
            case .frostedPaper: "温润手工棉纸，柔化光晕与烫金装帧质感"
            }
        }
    }

    public enum LayerKind: Int, CaseIterable, Identifiable, Codable, Sendable {
        case outerHaloGlass = 0
        case goldSpinePlate = 1
        case blessingLetter = 2
        case candleWishArt = 3
        case secretEggSlip = 4
        case musicBoxBase = 5

        public var id: Int { rawValue }

        public var code: String {
            String(format: "0%d", rawValue + 1)
        }

        public var title: String {
            switch self {
            case .outerHaloGlass: "外封光晕罩"
            case .goldSpinePlate: "烫金书脊铭牌"
            case .blessingLetter: "专属祝福信笺"
            case .candleWishArt: "烛光许愿画"
            case .secretEggSlip: "悄悄话密笺"
            case .musicBoxBase: "八音盒声纹基底"
            }
        }

        public var subtitle: String {
            switch self {
            case .outerHaloGlass: "护封暖日微光 · 可直达全屏庆生仪式"
            case .goldSpinePlate: "镌刻公历生日倒计时与相识纪念日"
            case .blessingLetter: "手工棉纸承托的完整专属祝福正文"
            case .candleWishArt: "轻吹烛火许愿并记录今年心愿便签"
            case .secretEggSlip: "藏于典藏暗格的多签温暖悄悄话"
            case .musicBoxBase: "纯离线原创八音盒与专属语音底座"
            }
        }

        public var symbolName: String {
            switch self {
            case .outerHaloGlass: "sparkles.rectangle.stack"
            case .goldSpinePlate: "calendar.badge.clock"
            case .blessingLetter: "envelope.open"
            case .candleWishArt: "flame.fill"
            case .secretEggSlip: "heart.text.square"
            case .musicBoxBase: "music.note.list"
            }
        }

        public var actionTitle: String {
            switch self {
            case .outerHaloGlass: "进入全屏生日模式"
            case .goldSpinePlate: "回到扉页看纪念日"
            case .blessingLetter: "回到扉页读祝福"
            case .candleWishArt: "打开心愿便签"
            case .secretEggSlip: "翻阅悄悄话彩蛋"
            case .musicBoxBase: "播放 / 暂停祝福音频"
            }
        }

        /// Axial position in box-local Z space (`-2.5` at back base to `+2.5` at outer front cover).
        public var axialSlot: Double {
            2.5 - Double(rawValue)
        }
    }

    public struct ProjectedLayer: Sendable {
        public let layer: LayerKind
        public let offsetX: CGFloat
        public let offsetY: CGFloat
        public let depthZ: Double
        public let isBackFacing: Bool
    }

    public static let defaultYaw: Double = -26
    public static let defaultPitch: Double = 14
    public static let minZoom: Double = 0.65
    public static let maxZoom: Double = 1.85
    public static let maxPan: CGFloat = 150

    public var yawDegrees: Double
    public var pitchDegrees: Double
    public var zoom: Double
    public var panOffset: CGSize
    public var material: MaterialStyle
    public var isExploded: Bool
    public var selectedLayer: LayerKind?

    public init(
        yawDegrees: Double = defaultYaw,
        pitchDegrees: Double = defaultPitch,
        zoom: Double = 1.0,
        panOffset: CGSize = .zero,
        material: MaterialStyle = .clearGlass,
        isExploded: Bool = false,
        selectedLayer: LayerKind? = nil
    ) {
        self.yawDegrees = Self.normalizeYaw(yawDegrees)
        self.pitchDegrees = Self.clampPitch(pitchDegrees)
        self.zoom = Self.clampZoom(zoom)
        self.panOffset = Self.clampPan(panOffset)
        self.material = material
        self.isExploded = isExploded
        self.selectedLayer = selectedLayer
    }

    public mutating func rotate(deltaYaw: Double, deltaPitch: Double) {
        yawDegrees = Self.normalizeYaw(yawDegrees + deltaYaw)
        pitchDegrees = Self.clampPitch(pitchDegrees + deltaPitch)
    }

    public mutating func adjustZoom(by delta: Double) {
        zoom = Self.clampZoom(zoom + delta)
    }

    public mutating func setZoom(_ value: Double) {
        zoom = Self.clampZoom(value)
    }

    public mutating func pan(deltaX: CGFloat, deltaY: CGFloat) {
        panOffset = Self.clampPan(CGSize(width: panOffset.width + deltaX, height: panOffset.height + deltaY))
    }

    /// Switches material while preserving current rotation, zoom, pan, explosion, and selected layer.
    public mutating func setMaterial(_ style: MaterialStyle) {
        material = style
    }

    public mutating func toggleMaterial() {
        material = material == .clearGlass ? .frostedPaper : .clearGlass
    }

    public mutating func setExploded(_ exploded: Bool) {
        isExploded = exploded
        if !exploded {
            selectedLayer = nil
        } else if selectedLayer == nil {
            selectedLayer = .blessingLetter
        }
    }

    public mutating func toggleExploded() {
        setExploded(!isExploded)
    }

    /// Reassembles the 6 layers back into a compact closed keepsake box while preserving camera orientation.
    public mutating func reassemble() {
        isExploded = false
        selectedLayer = nil
    }

    /// Resets camera orientation, zoom, and pan offset back to the archival hero angle.
    public mutating func resetCamera() {
        yawDegrees = Self.defaultYaw
        pitchDegrees = Self.defaultPitch
        zoom = 1.0
        panOffset = .zero
    }

    public var normalizedYawDisplay: Int {
        let wrapped = ((Int(yawDegrees.rounded()) % 360) + 360) % 360
        return wrapped
    }

    public var zoomPercentage: Int {
        Int((zoom * 100.0).rounded())
    }

    /// Computes true 3D screen-space projection and depth ordering for all 6 keepsake layers.
    public func projectedLayers(separation: Double? = nil) -> [ProjectedLayer] {
        let step = separation ?? (isExploded ? 40.0 : 5.5)
        let yawRad = yawDegrees * .pi / 180.0
        let pitchRad = pitchDegrees * .pi / 180.0

        // Rotate local normal vector (0, 0, z) by pitch (X) then yaw (Y).
        let sinYaw = sin(yawRad)
        let cosYaw = cos(yawRad)
        let sinPitch = sin(pitchRad)
        let cosPitch = cos(pitchRad)

        // Box front normal (0, 0, 1) after rotation:
        // After pitch around X: (0, -sinPitch, cosPitch)
        // After yaw around Y: (cosPitch * sinYaw, -sinPitch, cosPitch * cosYaw)
        let normalX = cosPitch * sinYaw
        let normalY = -sinPitch
        let normalZ = cosPitch * cosYaw
        let backFacing = normalZ < 0

        return LayerKind.allCases.map { layer in
            let localZ = layer.axialSlot * step
            let sx = CGFloat(localZ * normalX * zoom)
            let sy = CGFloat(localZ * normalY * zoom)
            let depth = localZ * normalZ
            return ProjectedLayer(
                layer: layer,
                offsetX: sx,
                offsetY: sy,
                depthZ: depth,
                isBackFacing: backFacing
            )
        }
        .sorted { $0.depthZ < $1.depthZ }
    }

    private static func normalizeYaw(_ degrees: Double) -> Double {
        guard degrees.isFinite else { return defaultYaw }
        var normalized = degrees.truncatingRemainder(dividingBy: 360.0)
        if normalized > 180.0 { normalized -= 360.0 }
        if normalized <= -180.0 { normalized += 360.0 }
        return normalized
    }

    private static func clampPitch(_ degrees: Double) -> Double {
        guard degrees.isFinite else { return defaultPitch }
        return min(72.0, max(-72.0, degrees))
    }

    private static func clampZoom(_ value: Double) -> Double {
        guard value.isFinite else { return 1.0 }
        return min(maxZoom, max(minZoom, (value * 100.0).rounded() / 100.0))
    }

    private static func clampPan(_ size: CGSize) -> CGSize {
        CGSize(
            width: min(maxPan, max(-maxPan, size.width.isFinite ? size.width : 0)),
            height: min(maxPan, max(-maxPan, size.height.isFinite ? size.height : 0))
        )
    }
}
