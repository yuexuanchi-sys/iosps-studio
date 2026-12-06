import AppKit
import Foundation
import SwiftUI

/// User-selected motion intensity tier for "拾光簿 · 光影典藏室".
/// Automatically degrades to `.staticEyeCare` whenever macOS Reduce Motion is enabled.
public enum MotionLevel: String, Codable, CaseIterable, Identifiable, Sendable {
    case full
    case lite
    case staticEyeCare

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .full: "完整光影"
        case .lite: "轻量流畅"
        case .staticEyeCare: "静态护眼"
        }
    }

    public var descriptionText: String {
        switch self {
        case .full: "完整空间弹簧、3D 悬停倾角、暖光序幕与粒子氛围"
        case .lite: "保留柔和过渡与轻弹手感，关闭 3D 视差并简化粒子"
        case .staticEyeCare: "关闭动态过渡与粒子，呈现稳定清晰的静态典藏版式"
        }
    }

    public var symbolName: String {
        switch self {
        case .full: "sparkles"
        case .lite: "wind"
        case .staticEyeCare: "eye"
        }
    }
}

/// Unified physical spring and motion policy shared across all pages of "拾光簿".
public enum ShiguangbuMotion {
    /// Resolves the effective motion level honoring macOS system Reduce Motion.
    public static func effectiveLevel(preference: MotionLevel, reduceMotion: Bool) -> MotionLevel {
        reduceMotion ? .staticEyeCare : preference
    }

    /// Crisp tactile spring for button press, pill switches, and hover feedback.
    public static func tactileSnap(for level: MotionLevel) -> Animation? {
        switch level {
        case .full:
            .spring(response: 0.24, dampingFraction: 0.78)
        case .lite:
            .easeOut(duration: 0.12)
        case .staticEyeCare:
            nil
        }
    }

    /// Physical extraction spring for card focus, detail stage elevation, and drawer slides.
    public static func cardExtract(for level: MotionLevel) -> Animation? {
        switch level {
        case .full:
            .spring(response: 0.38, dampingFraction: 0.82)
        case .lite:
            .easeInOut(duration: 0.16)
        case .staticEyeCare:
            nil
        }
    }

    /// Spatial glide spring for top-level module switches and panel expansion.
    public static func moduleGlide(for level: MotionLevel) -> Animation? {
        switch level {
        case .full:
            .spring(response: 0.34, dampingFraction: 0.86)
        case .lite:
            .easeInOut(duration: 0.16)
        case .staticEyeCare:
            nil
        }
    }

    /// Ceremonial unfolding spring for intro curtain, 3D box explosion/reassembly, and card flips.
    public static func ceremonialUnfold(for level: MotionLevel) -> Animation? {
        switch level {
        case .full:
            .spring(response: 0.56, dampingFraction: 0.82)
        case .lite:
            .easeOut(duration: 0.22)
        case .staticEyeCare:
            nil
        }
    }

    public static func allows3DParallax(for level: MotionLevel) -> Bool {
        level == .full
    }

    public static func allowsParticles(for level: MotionLevel) -> Bool {
        level != .staticEyeCare
    }

    public static func prefersReducedMotion(for level: MotionLevel) -> Bool {
        level == .staticEyeCare
    }
}

/// Pure offline procedural tactile micro-sound synthesizer (in-memory PCM WAV via NSSound).
/// Completely isolated from AVPlayer birthday music and NovaCut audio playback.
@MainActor
public enum AtelierSoundFeedback {
    public enum Cue: String, CaseIterable, Sendable {
        case tap
        case chapterTick
        case unfold
        case bookmark
        case confirm
    }

    private static var cachedData: [Cue: Data] = [:]

    /// Plays a gentle, short offline micro-sound when enabled and not conflicting with active playback or tests.
    public static func play(_ cue: Cue, enabled: Bool, mutedByActivePlayback: Bool = false) {
        guard enabled, !mutedByActivePlayback else { return }
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            return
        }
        let wav: Data
        if let existing = cachedData[cue] {
            wav = existing
        } else {
            let generated = synthesizeWAVData(for: cue)
            cachedData[cue] = generated
            wav = generated
        }
        guard let sound = NSSound(data: wav) else { return }
        sound.volume = 0.22
        sound.play()
    }

    /// Deterministically synthesizes a short warm wooden/chime 44.1kHz mono 16-bit PCM WAV buffer in memory.
    public nonisolated static func synthesizeWAVData(for cue: Cue) -> Data {
        let sampleRate = 44_100
        let spec: (freq1: Double, freq2: Double, duration: Double, decay: Double) = switch cue {
        case .tap: (660, 1320, 0.028, 120)
        case .chapterTick: (528, 792, 0.036, 95)
        case .unfold: (440, 659.25, 0.075, 42)
        case .bookmark: (587.33, 880, 0.045, 72)
        case .confirm: (523.25, 783.99, 0.065, 52)
        }

        let frameCount = max(1, Int(Double(sampleRate) * spec.duration))
        var samples = [Int16](repeating: 0, count: frameCount)
        for index in 0..<frameCount {
            let t = Double(index) / Double(sampleRate)
            let attack = min(1.0, t / 0.0025)
            let envelope = attack * exp(-spec.decay * t)
            let fundamental = sin(2.0 * .pi * spec.freq1 * t)
            let overtone = 0.32 * sin(2.0 * .pi * spec.freq2 * t)
            let sample = (fundamental + overtone) * envelope * 0.45
            let clamped = max(-1.0, min(1.0, sample))
            samples[index] = Int16((clamped * 32_767.0).rounded())
        }

        let dataSize = frameCount * MemoryLayout<Int16>.size
        let chunkSize = 36 + dataSize
        var data = Data(capacity: 44 + dataSize)

        func appendASCII(_ string: String) {
            data.append(contentsOf: string.utf8)
        }
        func appendLE32(_ value: UInt32) {
            var le = value.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }
        func appendLE16(_ value: UInt16) {
            var le = value.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }

        appendASCII("RIFF")
        appendLE32(UInt32(chunkSize))
        appendASCII("WAVE")
        appendASCII("fmt ")
        appendLE32(16) // PCM fmt chunk size
        appendLE16(1)  // PCM format
        appendLE16(1)  // Mono
        appendLE32(UInt32(sampleRate))
        appendLE32(UInt32(sampleRate * 2)) // Byte rate
        appendLE16(2)  // Block align
        appendLE16(16) // Bits per sample
        appendASCII("data")
        appendLE32(UInt32(dataSize))
        samples.withUnsafeBytes { raw in
            data.append(contentsOf: raw)
        }
        return data
    }
}

private struct ShiguangbuMotionLevelKey: EnvironmentKey {
    static let defaultValue: MotionLevel = .full
}

private struct ShiguangbuSoundFeedbackKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

public extension EnvironmentValues {
    var shiguangbuMotionLevel: MotionLevel {
        get { self[ShiguangbuMotionLevelKey.self] }
        set { self[ShiguangbuMotionLevelKey.self] = newValue }
    }

    var shiguangbuSoundFeedbackEnabled: Bool {
        get { self[ShiguangbuSoundFeedbackKey.self] }
        set { self[ShiguangbuSoundFeedbackKey.self] = newValue }
    }
}
