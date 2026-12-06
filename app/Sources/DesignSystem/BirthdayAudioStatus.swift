import Foundation
import SwiftUI

/// Immutable view snapshot for the offline birthday audio greeting player.
public struct BirthdayAudioStatus: Equatable, Sendable {
    public let sourceTitle: String
    public let isCustomAudio: Bool
    public let isAvailable: Bool
    public let isPlaying: Bool
    public let currentTimeSeconds: Double
    public let durationSeconds: Double
    public let notice: String?

    public init(
        sourceTitle: String,
        isCustomAudio: Bool,
        isAvailable: Bool,
        isPlaying: Bool,
        currentTimeSeconds: Double,
        durationSeconds: Double,
        notice: String? = nil
    ) {
        self.sourceTitle = sourceTitle
        self.isCustomAudio = isCustomAudio
        self.isAvailable = isAvailable
        self.isPlaying = isPlaying
        self.currentTimeSeconds = currentTimeSeconds
        self.durationSeconds = durationSeconds
        self.notice = notice
    }

    public var progress: Double {
        guard durationSeconds > 0 else { return 0 }
        return min(max(currentTimeSeconds / durationSeconds, 0), 1)
    }

    public var formattedTime: String {
        "\(Self.format(currentTimeSeconds)) / \(Self.format(durationSeconds))"
    }

    private static func format(_ seconds: Double) -> String {
        let clamped = max(0, Int(seconds.rounded(.down)))
        let minutes = clamped / 60
        let remainder = clamped % 60
        return String(format: "%02d:%02d", minutes, remainder)
    }
}

/// Compact warm-album Chinese audio bar shared by Birthday Home and Fullscreen Celebration.
@MainActor
public struct BirthdayAudioBar: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.eyeCareTone) private var eyeCareTone
    private let status: BirthdayAudioStatus
    private let onTogglePlayback: () -> Void
    private let onReplay: () -> Void
    private let homeMusicAutoplay: Binding<Bool>?

    public init(
        status: BirthdayAudioStatus,
        onTogglePlayback: @escaping () -> Void,
        onReplay: @escaping () -> Void,
        homeMusicAutoplay: Binding<Bool>? = nil
    ) {
        self.status = status
        self.onTogglePlayback = onTogglePlayback
        self.onReplay = onReplay
        self.homeMusicAutoplay = homeMusicAutoplay
    }

    public var body: some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, eyeCareTone: eyeCareTone)
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Button(action: onTogglePlayback) {
                    Label(
                        status.isPlaying ? "暂停祝福" : "播放祝福",
                        systemImage: status.isPlaying ? "pause.fill" : "play.fill"
                    )
                    .font(.caption.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(palette.buttonTint)
                .controlSize(.small)
                .disabled(!status.isAvailable)
                .accessibilityIdentifier("birthday-audio-play-pause")

                Button(action: onReplay) {
                    Label("重头播放", systemImage: "arrow.counterclockwise")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(!status.isAvailable)
                .accessibilityIdentifier("birthday-audio-replay")

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Image(systemName: status.isCustomAudio ? "waveform" : "music.note")
                            .font(.caption2)
                            .foregroundStyle(palette.accent)
                            .accessibilityHidden(true)
                        Text(verbatim: status.sourceTitle)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(palette.ink)
                            .lineLimit(1)
                            .accessibilityIdentifier("birthday-audio-source")
                        Spacer(minLength: 4)
                        Text(verbatim: status.formattedTime)
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(palette.secondaryInk)
                            .accessibilityIdentifier("birthday-audio-time")
                    }
                    ProgressView(value: status.progress)
                        .tint(palette.accent)
                        .controlSize(.mini)
                        .accessibilityHidden(true)
                }
            }

            if let homeMusicAutoplay {
                Toggle("自动播放", isOn: homeMusicAutoplay)
                    .font(.caption)
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .foregroundStyle(palette.secondaryInk)
                    .tint(palette.buttonTint)
                    .accessibilityLabel(Text("首页音乐自动播放"))
                    .accessibilityIdentifier("birthday-audio-autoplay")
            }

            if let notice = status.notice {
                Text(verbatim: notice)
                    .font(.caption2)
                    .foregroundStyle(palette.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("birthday-audio-notice")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(palette.surfaceTint, in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(palette.subtleBorder, lineWidth: 1)
                .allowsHitTesting(false)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("birthday-audio-bar")
    }
}
