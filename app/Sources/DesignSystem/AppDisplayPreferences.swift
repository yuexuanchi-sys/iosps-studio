import Foundation
import Observation
import SwiftUI

/// User-selected appearance mode for day/night eye-care display.
public enum EyeCareMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case system
    case day
    case night

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .system: "跟随系统"
        case .day: "日间"
        case .night: "夜间"
        }
    }

    public var descriptionText: String {
        switch self {
        case .system: "自动与 macOS 系统外观保持一致"
        case .day: "柔和暖纸底色，降低纯白刺眼眩光"
        case .night: "低眩光深暖炭灰界面，适合夜间长时间使用"
        }
    }
}

/// Resolved visual tone applied to UI chrome only (never applied to photo canvas, video monitor, or exported media).
public enum EyeCareResolvedTone: String, Equatable, Sendable {
    case standard
    case dayEyeCare
    case nightEyeCare
}

/// Pure, testable local-time scheduler for automatic day/night eye-care switching.
public struct EyeCareSchedule: Equatable, Sendable {
    public var isEnabled: Bool
    /// Local hour (`0...23`) when daytime begins (default 07:00).
    public var dayStartHour: Int
    /// Local hour (`0...23`) when nighttime begins (default 19:00).
    public var nightStartHour: Int

    public init(isEnabled: Bool = false, dayStartHour: Int = 7, nightStartHour: Int = 19) {
        self.isEnabled = isEnabled
        self.dayStartHour = min(23, max(0, dayStartHour))
        self.nightStartHour = min(23, max(0, nightStartHour))
    }

    /// Returns whether `date` falls in daytime according to `calendar`'s local time zone.
    public func isDaytime(at date: Date, calendar: Calendar = .autoupdatingCurrent) -> Bool {
        let hour = calendar.component(.hour, from: date)
        if dayStartHour == nightStartHour {
            return true
        }
        if dayStartHour < nightStartHour {
            return hour >= dayStartHour && hour < nightStartHour
        }
        return hour >= dayStartHour || hour < nightStartHour
    }

    public func activeMode(at date: Date, calendar: Calendar = .autoupdatingCurrent) -> EyeCareMode {
        isDaytime(at: date, calendar: calendar) ? .day : .night
    }
}

/// Unified global UI scale helper (85%–150%, independent of photo canvas zoom, timeline zoom, and export resolution).
public enum AppInterfaceScale {
    public static let defaultScale: Double = 1.0
    public static let minScale: Double = 0.85
    public static let maxScale: Double = 1.50
    public static let presets: [Double] = [0.85, 0.90, 1.0, 1.15, 1.25, 1.35, 1.50]

    public static func clamped(_ value: Double) -> Double {
        guard value.isFinite else { return defaultScale }
        let rounded = (value * 100.0).rounded() / 100.0
        return min(maxScale, max(minScale, rounded))
    }

    public static func percentageLabel(for scale: Double) -> String {
        let pct = Int((clamped(scale) * 100.0).rounded())
        return pct == 100 ? "100%（默认）" : "\(pct)%"
    }

    public static func dynamicTypeSize(for scale: Double) -> DynamicTypeSize {
        let s = clamped(scale)
        switch s {
        case ..<0.92: return .small
        case ..<1.08: return .medium
        case ..<1.20: return .large
        case ..<1.32: return .xLarge
        case ..<1.45: return .xxLarge
        default: return .xxxLarge
        }
    }

    public static func scaledFont(_ baseSize: CGFloat, by scale: Double, minSize: CGFloat = 9, maxSize: CGFloat = 64) -> CGFloat {
        let clampedScale = clamped(scale)
        return min(maxSize, max(minSize, (baseSize * clampedScale).rounded(.toNearestOrAwayFromZero)))
    }
}

/// Quality tier for the offline 3D Optical Archive Hall & Unified 360° LightBox canvas (ADR-0009).
public enum StageRenderQuality: String, Codable, CaseIterable, Identifiable, Sendable {
    case high
    case balanced
    case performance

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .high: "典藏高画质"
        case .balanced: "均衡流畅"
        case .performance: "轻省节能"
        }
    }

    public var descriptionText: String {
        switch self {
        case .high: "完整共享深度 SSAO、景深散景与物理磨砂折射（推荐 Apple Silicon）"
        case .balanced: "中等阴影与折射分辨率，兼顾光学质感与低功耗"
        case .performance: "关闭后处理与高耗折射，极致省电流畅"
        }
    }
}

/// Persistent app-wide display settings shared across all five main pages, Settings, and Video Editor.
@MainActor
@Observable
public final class AppDisplaySettings {
    public static let eyeCareModeKey = "iosps.ui.eyeCareMode"
    public static let autoScheduleKey = "iosps.ui.eyeCareAutoSchedule"
    public static let dayStartHourKey = "iosps.ui.eyeCareDayStartHour"
    public static let nightStartHourKey = "iosps.ui.eyeCareNightStartHour"
    public static let interfaceScaleKey = "iosps.ui.interfaceScale"
    public static let legacyVideoScaleKey = "iosps.video.interfaceScale"
    public static let motionLevelKey = "iosps.ui.motionLevel"
    public static let interactionSoundKey = "iosps.ui.interactionSoundEnabled"
    public static let stageRenderQualityKey = "iosps.ui.stageRenderQuality"

    private let defaults: UserDefaults

    public var eyeCareMode: EyeCareMode {
        didSet {
            defaults.set(eyeCareMode.rawValue, forKey: Self.eyeCareModeKey)
        }
    }

    public var autoScheduleByLocalTime: Bool {
        didSet {
            defaults.set(autoScheduleByLocalTime, forKey: Self.autoScheduleKey)
        }
    }

    public var dayStartHour: Int {
        didSet {
            let clamped = min(12, max(4, dayStartHour))
            if clamped != dayStartHour {
                dayStartHour = clamped
                return
            }
            defaults.set(dayStartHour, forKey: Self.dayStartHourKey)
        }
    }

    public var nightStartHour: Int {
        didSet {
            let clamped = min(23, max(16, nightStartHour))
            if clamped != nightStartHour {
                nightStartHour = clamped
                return
            }
            defaults.set(nightStartHour, forKey: Self.nightStartHourKey)
        }
    }

    public var interfaceScale: Double {
        didSet {
            let clamped = AppInterfaceScale.clamped(interfaceScale)
            if abs(clamped - interfaceScale) > 0.0001 {
                interfaceScale = clamped
                return
            }
            defaults.set(clamped, forKey: Self.interfaceScaleKey)
            defaults.set(clamped, forKey: Self.legacyVideoScaleKey)
        }
    }

    public var motionLevel: MotionLevel {
        didSet {
            defaults.set(motionLevel.rawValue, forKey: Self.motionLevelKey)
        }
    }

    public var interactionSoundEnabled: Bool {
        didSet {
            defaults.set(interactionSoundEnabled, forKey: Self.interactionSoundKey)
        }
    }

    public var stageRenderQuality: StageRenderQuality {
        didSet {
            defaults.set(stageRenderQuality.rawValue, forKey: Self.stageRenderQualityKey)
        }
    }

    /// Monotonic token incremented when the user requests immediate 3D GPU resource release.
    public private(set) var stageGPUReleaseRevision: Int = 0

    public func requestStageGPURelease() {
        stageGPUReleaseRevision += 1
    }

    public var schedule: EyeCareSchedule {
        EyeCareSchedule(isEnabled: autoScheduleByLocalTime, dayStartHour: dayStartHour, nightStartHour: nightStartHour)
    }

    public var isDefaultScale: Bool {
        abs(interfaceScale - AppInterfaceScale.defaultScale) < 0.005
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let savedMode = defaults.string(forKey: Self.eyeCareModeKey).flatMap(EyeCareMode.init(rawValue:)) ?? .system
        self.eyeCareMode = savedMode
        self.autoScheduleByLocalTime = defaults.bool(forKey: Self.autoScheduleKey)
        let savedDay = defaults.object(forKey: Self.dayStartHourKey) as? Int ?? 7
        let savedNight = defaults.object(forKey: Self.nightStartHourKey) as? Int ?? 19
        self.dayStartHour = min(12, max(4, savedDay))
        self.nightStartHour = min(23, max(16, savedNight))

        if let storedGlobal = defaults.object(forKey: Self.interfaceScaleKey) as? Double {
            self.interfaceScale = AppInterfaceScale.clamped(storedGlobal)
        } else if let legacyVideo = defaults.object(forKey: Self.legacyVideoScaleKey) as? Double {
            let migrated = AppInterfaceScale.clamped(legacyVideo)
            self.interfaceScale = migrated
            defaults.set(migrated, forKey: Self.interfaceScaleKey)
        } else {
            self.interfaceScale = AppInterfaceScale.defaultScale
        }

        let savedMotion = defaults.string(forKey: Self.motionLevelKey)
            .flatMap(MotionLevel.init(rawValue:)) ?? .full
        self.motionLevel = savedMotion
        self.interactionSoundEnabled = defaults.bool(forKey: Self.interactionSoundKey)
        let savedQuality = defaults.string(forKey: Self.stageRenderQualityKey)
            .flatMap(StageRenderQuality.init(rawValue:)) ?? .high
        self.stageRenderQuality = savedQuality
    }

    /// Computes effective motion level honoring macOS system Reduce Motion.
    public func resolvedMotionLevel(systemReduceMotion: Bool) -> MotionLevel {
        ShiguangbuMotion.effectiveLevel(preference: motionLevel, reduceMotion: systemReduceMotion)
    }

    public func resetInterfaceScale() {
        interfaceScale = AppInterfaceScale.defaultScale
    }

    public func adjustInterfaceScale(by delta: Double) {
        interfaceScale = AppInterfaceScale.clamped(interfaceScale + delta)
    }

    /// Computes the effective appearance mode at `date` using local calendar time when auto-schedule is on.
    public func effectiveMode(at date: Date = .now, calendar: Calendar = .autoupdatingCurrent) -> EyeCareMode {
        if autoScheduleByLocalTime {
            return schedule.activeMode(at: date, calendar: calendar)
        }
        return eyeCareMode
    }

    /// SwiftUI preferredColorScheme override (`nil` means follow macOS system appearance).
    public func preferredColorScheme(at date: Date = .now, calendar: Calendar = .autoupdatingCurrent) -> ColorScheme? {
        switch effectiveMode(at: date, calendar: calendar) {
        case .system: nil
        case .day: .light
        case .night: .dark
        }
    }

    /// Eye-care chrome tone applied only to UI chrome palettes, never to media canvas or exports.
    public func resolvedTone(at date: Date = .now, calendar: Calendar = .autoupdatingCurrent) -> EyeCareResolvedTone {
        switch effectiveMode(at: date, calendar: calendar) {
        case .system: .standard
        case .day: .dayEyeCare
        case .night: .nightEyeCare
        }
    }
}

private struct EyeCareToneKey: EnvironmentKey {
    static let defaultValue: EyeCareResolvedTone = .standard
}

private struct InterfaceScaleKey: EnvironmentKey {
    static let defaultValue: Double = AppInterfaceScale.defaultScale
}

public extension EnvironmentValues {
    var eyeCareTone: EyeCareResolvedTone {
        get { self[EyeCareToneKey.self] }
        set { self[EyeCareToneKey.self] = newValue }
    }

    var iospsInterfaceScale: Double {
        get { self[InterfaceScaleKey.self] }
        set { self[InterfaceScaleKey.self] = newValue }
    }
}
