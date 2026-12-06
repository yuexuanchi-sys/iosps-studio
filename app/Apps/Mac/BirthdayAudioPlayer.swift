import AVFoundation
import CoreMedia
import DesignSystem
import Foundation
import Observation

/// Offline birthday voice and built-in music-box player with corrupt-file fallback and auto-stop.
@MainActor
@Observable
final class BirthdayAudioPlayer {
    private static let builtInTitle = String(localized: "内置八音盒 · 生日旋律")
    private static let customTitle = String(localized: "专属语音祝福")
    private static let unavailableTitle = String(localized: "语音祝福")

    @ObservationIgnored private let player = AVPlayer()
    @ObservationIgnored private var timeObserver: Any?
    @ObservationIgnored private var endObserver: NSObjectProtocol?

    private(set) var sourceTitle: String = BirthdayAudioPlayer.builtInTitle
    private(set) var isCustomAudio = false
    private(set) var isAvailable = false
    private(set) var isPlaying = false
    private(set) var currentTimeSeconds: Double = 0
    private(set) var durationSeconds: Double = 0
    private(set) var notice: String?
    private(set) var activeURL: URL?

    var status: BirthdayAudioStatus {
        BirthdayAudioStatus(
            sourceTitle: sourceTitle,
            isCustomAudio: isCustomAudio,
            isAvailable: isAvailable,
            isPlaying: isPlaying,
            currentTimeSeconds: currentTimeSeconds,
            durationSeconds: durationSeconds,
            notice: notice
        )
    }

    init() {
        player.actionAtItemEnd = .pause
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.1, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            Task { @MainActor [weak self] in
                guard let self, self.isPlaying else { return }
                let seconds = time.seconds
                if seconds.isFinite {
                    self.currentTimeSeconds = min(max(0, seconds), self.durationSeconds)
                }
            }
        }
    }

    isolated deinit {
        if let timeObserver {
            player.removeTimeObserver(timeObserver)
        }
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
        player.pause()
    }

    func configure(customURL: URL?, customValidationError: Bool, fallbackURL: URL?) {
        stop()
        clearEndObserver()

        if let customURL, let duration = Self.validatedDuration(for: customURL) {
            install(
                url: customURL,
                duration: duration,
                title: Self.customTitle,
                isCustom: true,
                notice: nil
            )
            return
        }

        let customFailed = customURL != nil || customValidationError
        if let fallbackURL, let duration = Self.validatedDuration(for: fallbackURL) {
            let fallbackNotice = customFailed
                ? String(localized: "未能读取本地语音文件，已自动切换为内置八音盒旋律；文字祝福完整保留。")
                : nil
            install(
                url: fallbackURL,
                duration: duration,
                title: Self.builtInTitle,
                isCustom: false,
                notice: fallbackNotice
            )
            return
        }

        player.replaceCurrentItem(with: nil)
        activeURL = nil
        isAvailable = false
        isCustomAudio = false
        isPlaying = false
        currentTimeSeconds = 0
        durationSeconds = 0
        sourceTitle = Self.unavailableTitle
        notice = customFailed
            ? String(localized: "本地语音文件暂不可用，文字祝福已完整保留。")
            : String(localized: "音频文件暂不可用，文字祝福已完整保留。")
    }

    func play() {
        guard isAvailable, activeURL != nil else { return }
        if durationSeconds > 0, currentTimeSeconds >= durationSeconds - 0.05 {
            player.seek(to: .zero)
            currentTimeSeconds = 0
        }
        player.play()
        isPlaying = true
    }

    func pause() {
        player.pause()
        isPlaying = false
    }

    func togglePlayback() {
        if isPlaying {
            pause()
        } else {
            play()
        }
    }

    func replay() {
        guard isAvailable, activeURL != nil else { return }
        player.seek(to: .zero)
        currentTimeSeconds = 0
        player.play()
        isPlaying = true
    }

    func stop() {
        player.pause()
        if player.currentItem != nil {
            player.seek(to: .zero)
        }
        currentTimeSeconds = 0
        isPlaying = false
    }

    private func install(
        url: URL,
        duration: Double,
        title: String,
        isCustom: Bool,
        notice: String?
    ) {
        let item = AVPlayerItem(url: url)
        player.replaceCurrentItem(with: item)
        activeURL = url
        sourceTitle = title
        isCustomAudio = isCustom
        isAvailable = true
        durationSeconds = duration
        currentTimeSeconds = 0
        isPlaying = false
        self.notice = notice

        endObserver = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isPlaying = false
                self.currentTimeSeconds = self.durationSeconds
            }
        }
    }

    private func clearEndObserver() {
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
    }

    /// Synchronously validates audio header and stream decodability without touching audio output hardware.
    static func validatedDuration(for url: URL) -> Double? {
        guard url.isFileURL else { return nil }
        do {
            let file = try AVAudioFile(forReading: url)
            let sampleRate = file.processingFormat.sampleRate
            guard file.length > 0, sampleRate > 0 else { return nil }
            let duration = Double(file.length) / sampleRate
            return duration.isFinite && duration > 0 ? duration : nil
        } catch {
            return nil
        }
    }
}
