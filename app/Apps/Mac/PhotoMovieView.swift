import AppKit
import AVFoundation
import AVKit
import DesignSystem
import Foundation
import SwiftUI
import TemplateKit
import UniformTypeIdentifiers

struct PhotoMovieView: View {
    private enum PickerKind: Equatable {
        case photos, music
    }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.eyeCareTone) private var eyeCareTone
    @Environment(\.iospsInterfaceScale) private var interfaceScale
    @Environment(\.shiguangbuMotionLevel) private var motionLevel
    @Environment(\.shiguangbuSoundFeedbackEnabled) private var soundEnabled
    let session: PhotoMovieSession
    let onSendToEditor: () -> Void
    let onSendExportedMovieToEditor: (URL) -> Void
    var onOpenAssetLibrary: (() -> Void)? = nil
    var onSaveAsTemplate: (() -> Void)? = nil
    @State private var pickerKind = PickerKind.photos
    @State private var showsPicker = false
    @State private var dropTargeted = false
    @State private var pickerMessage: String?
    @Namespace private var templateRackNamespace

    private var hasPhotos: Bool { !session.photos.isEmpty }
    private var busy: Bool { session.operation != nil }
    private var selection: Int { session.selectedPhotoIndex }

    var body: some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, surface: .gallery, eyeCareTone: eyeCareTone)
        VStack(alignment: .leading, spacing: 10) {
            header(palette: palette)
            Rectangle().fill(palette.subtleBorder).frame(height: 0.75)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    screeningMonitor(palette: palette)
                    filmstripPhotoSequence(palette: palette)
                        .disabled(busy)
                    templateStrip(palette: palette)
                        .disabled(busy)
                    captionAndMusicRow(palette: palette)
                }
                .padding(.vertical, 2)
            }
            feedback(palette: palette)
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .padding(.bottom, 14)
        .frame(minWidth: 700, minHeight: 460)
        .background { ArchivalPaperBackdrop(surface: .gallery) }
        .onAppear { clampSelection() }
        .onChange(of: session.photos.count) { clampSelection() }
        .onDisappear(perform: session.pausePreview)
        .fileImporter(
            isPresented: $showsPicker,
            allowedContentTypes: pickerKind == .photos ? [.jpeg, .png, .heic] : [.audio],
            allowsMultipleSelection: pickerKind == .photos,
            onCompletion: acceptSelection
        )
    }

    private func header(palette: WarmAlbumPalette) -> some View {
        HStack(spacing: 8) {
            HStack(spacing: 7) {
                Capsule()
                    .fill(LinearGradient(colors: [palette.copperGlow, palette.goldLeaf], startPoint: .top, endPoint: .bottom))
                    .frame(width: 3.5, height: 18)
                    .accessibilityHidden(true)
                Text("回忆短片")
                    .font(.system(size: AppInterfaceScale.scaledFont(22, by: interfaceScale, minSize: 18, maxSize: 30), weight: .semibold, design: .serif))
                    .foregroundStyle(palette.ink)
                    .fixedSize(horizontal: true, vertical: false)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("photo-movie-title")
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Button("添加照片…") { presentPicker(.photos) }
                        .accessibilityIdentifier("photo-movie-add-photos")
                    if let onOpenAssetLibrary {
                        Button("素材库", systemImage: "square.grid.2x2", action: onOpenAssetLibrary)
                            .accessibilityIdentifier("photo-movie-asset-library")
                    }
                    if let onSaveAsTemplate {
                        Button("存为模板", action: onSaveAsTemplate)
                            .accessibilityIdentifier("photo-movie-save-template")
                    }
                    Button("自定义配乐…") { presentPicker(.music) }
                        .accessibilityIdentifier("photo-movie-select-music")
                    Button("送去剪辑", action: onSendToEditor)
                        .disabled(!hasPhotos)
                        .accessibilityIdentifier("photo-movie-send-to-video")
                }
                .padding(.vertical, 2)
            }
            Button("导出 MP4…", action: chooseExportDestination)
                .buttonStyle(.borderedProminent)
                .tint(palette.buttonTint)
                .fixedSize(horizontal: true, vertical: false)
                .disabled(!hasPhotos)
                .accessibilityIdentifier("photo-movie-export")
        }
        .disabled(busy)
    }

    private func screeningMonitor(palette: WarmAlbumPalette) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // Centered Widescreen Neutral Darkroom Screening Room Bezel (zero color cast on preview)
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(dropTargeted && !session.hasPreview ? StudioPalette.panel : StudioPalette.canvas)
                if session.hasPreview {
                    PhotoMoviePlayerView(player: session.player)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .padding(4)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "film.stack")
                            .font(.system(size: 28, weight: .light))
                            .foregroundStyle(StudioPalette.accent)
                            .accessibilityHidden(true)
                        Text(hasPhotos ? "点击下方「生成并播放预览」观赏 1080p 短片" : "添加或拖入照片，一键生成回忆短片")
                            .font(.subheadline)
                            .foregroundStyle(StudioPalette.caption)
                            .multilineTextAlignment(.center)
                        Text("SCREENING ROOM · 1080p 中性色彩渲染")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .tracking(1.2)
                            .foregroundStyle(StudioPalette.caption.opacity(0.62))
                    }
                    .padding(14)
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(dropTargeted ? StudioPalette.accent : StudioPalette.border, lineWidth: dropTargeted ? 1.8 : 0.9)
                    .allowsHitTesting(false)
            }
            .shadow(color: Color.black.opacity(palette.isDarkTheme ? 0.34 : 0.14), radius: 14, x: 0, y: 6)
            .overlay {
                if !session.hasPreview {
                    FinderDropTarget(acceptsDrops: !busy && !showsPicker, isTargeted: $dropTargeted) { files in
                        guard session.importPhotos(files) != nil else { return false }
                        pickerMessage = nil
                        return true
                    }
                    .accessibilityHidden(true)
                }
            }
            .frame(minHeight: 196, idealHeight: 238, maxHeight: 280)

            HStack(spacing: 8) {
                Button("生成并播放预览", systemImage: "play.rectangle") {
                    AtelierSoundFeedback.play(.tap, enabled: soundEnabled, mutedByActivePlayback: session.isPlaying)
                    session.preview()
                }
                .disabled(!hasPhotos || busy)
                .accessibilityIdentifier("photo-movie-preview")

                if session.hasPreview {
                    Button(session.isPlaying ? "暂停" : "继续播放", systemImage: session.isPlaying ? "pause.fill" : "play.fill", action: session.togglePlayback)
                        .disabled(busy)
                        .accessibilityIdentifier("photo-movie-play-pause")
                }
                Spacer()
                HStack(spacing: 6) {
                    Text(formattedTimecode(seconds: session.estimatedDurationSeconds))
                        .font(.caption.monospaced().weight(.semibold))
                        .foregroundStyle(palette.accent)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(palette.surfaceTint, in: RoundedRectangle(cornerRadius: 4))
                        .accessibilityIdentifier("photo-movie-timecode")
                    Text("预计时长 \(session.estimatedDurationSeconds, format: .number.precision(.fractionLength(2))) 秒")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(palette.secondaryInk)
                        .accessibilityIdentifier("photo-movie-duration")
                }
            }
        }
    }

    // Horizontal 35mm Sprocket Filmstrip Photo Sequence beneath the Screening Monitor
    private func filmstripPhotoSequence(palette: WarmAlbumPalette) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text("35mm 胶片照片带")
                    .font(.system(size: 13, weight: .semibold, design: .serif))
                    .foregroundStyle(palette.ink)
                KineticNumberText("\(session.photos.count) 帧", font: .caption.monospaced().weight(.semibold), color: palette.accent)
                Spacer()
                if hasPhotos {
                    HStack(spacing: 6) {
                        Button("前移") { move(by: -1) }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                            .disabled(selection <= 0)
                            .accessibilityIdentifier("photo-movie-move-up")
                        Button("后移") { move(by: 1) }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                            .disabled(selection >= session.photos.count - 1)
                            .accessibilityIdentifier("photo-movie-move-down")
                        Button("移除", role: .destructive) {
                            session.removePhoto(at: selection)
                            clampSelection()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                        .accessibilityIdentifier("photo-movie-remove")
                    }
                }
            }

            VStack(spacing: 4) {
                sprocketPerforations(palette: palette)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        if session.photos.isEmpty {
                            Button {
                                presentPicker(.photos)
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "plus.rectangle.on.rectangle")
                                        .foregroundStyle(palette.accent)
                                    Text("还没有照片，点击添加或直接拖入上方银幕")
                                        .font(.caption)
                                        .foregroundStyle(palette.secondaryInk)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 16)
                            }
                            .buttonStyle(.plain)
                        } else {
                            ForEach(session.photos.indices, id: \.self) { index in
                                let item = session.photos[index]
                                let active = index == selection
                                Button {
                                    session.selectedPhotoIndex = index
                                } label: {
                                    VStack(alignment: .leading, spacing: 3) {
                                        ZStack(alignment: .topLeading) {
                                            photoThumbnail(for: item)
                                                .frame(width: 78, height: 52)
                                                .clipShape(RoundedRectangle(cornerRadius: 4))
                                            Text(String(format: "%02d", index + 1))
                                                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                                .foregroundStyle(.white)
                                                .padding(.horizontal, 4)
                                                .padding(.vertical, 1)
                                                .background(Color.black.opacity(0.62), in: RoundedRectangle(cornerRadius: 2))
                                                .padding(3)
                                        }
                                        Text(verbatim: item.name)
                                            .font(.system(size: 10, weight: active ? .semibold : .regular))
                                            .foregroundStyle(active ? palette.accent : palette.ink)
                                            .lineLimit(1)
                                            .frame(width: 78, alignment: .leading)
                                    }
                                    .padding(4)
                                    .background(active ? palette.surfaceTint : Color.clear, in: RoundedRectangle(cornerRadius: 6))
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 6)
                                            .strokeBorder(active ? palette.accent : palette.subtleBorder, lineWidth: active ? 1.5 : 0.7)
                                    }
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("photo-movie-photo-\(index)")
                            }

                            Button {
                                presentPicker(.photos)
                            } label: {
                                VStack(spacing: 4) {
                                    Image(systemName: "plus")
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(palette.accent)
                                    Text("添加照片")
                                        .font(.system(size: 9.5))
                                        .foregroundStyle(palette.secondaryInk)
                                }
                                .frame(width: 68, height: 68)
                                .overlay {
                                    RoundedRectangle(cornerRadius: 6)
                                        .strokeBorder(palette.subtleBorder, style: StrokeStyle(lineWidth: 0.9, dash: [3, 3]))
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 6)
                    .animation(ShiguangbuMotion.tactileSnap(for: motionLevel), value: session.photos.map(\.id))
                }
                .accessibilityLabel("照片顺序")

                sprocketPerforations(palette: palette)
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 6)
            .background(palette.paper.opacity(0.75), in: RoundedRectangle(cornerRadius: 8))
            .overlay {
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(palette.subtleBorder, lineWidth: 0.8)
                    .allowsHitTesting(false)
            }
        }
    }

    private func sprocketPerforations(palette: WarmAlbumPalette) -> some View {
        HStack(spacing: 12) {
            ForEach(0..<28, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 1)
                    .fill(palette.secondaryInk.opacity(0.22))
                    .frame(width: 7, height: 3)
            }
        }
        .frame(maxWidth: .infinity)
        .clipped()
        .accessibilityHidden(true)
    }

    private func captionAndMusicRow(palette: WarmAlbumPalette) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                openingCaptionField(palette: palette)
                musicBar(palette: palette)
                    .frame(maxWidth: 340)
            }
            VStack(spacing: 8) {
                openingCaptionField(palette: palette)
                musicBar(palette: palette)
            }
        }
    }

    private func openingCaptionField(palette: WarmAlbumPalette) -> some View {
        HStack(spacing: 8) {
            Text("片头祝福")
                .font(.caption.weight(.medium))
                .foregroundStyle(palette.secondaryInk)
            TextField(
                "选填，留空使用模板默认文案",
                text: Binding(
                    get: { session.customOpeningCaption },
                    set: { session.setOpeningCaption($0) }
                )
            )
            .textFieldStyle(.roundedBorder)
            .disabled(busy)
            .accessibilityIdentifier("photo-movie-opening-caption")
        }
    }

    // Film Cartridge Template Rack
    private func templateStrip(palette: WarmAlbumPalette) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("胶片模板匣架")
                    .font(.headline)
                    .foregroundStyle(palette.ink)
                Spacer()
                HStack(spacing: 4) {
                    Text("共 \(session.catalog.count) 套内置模板")
                        .font(.caption)
                        .foregroundStyle(palette.secondaryInk)
                    if !session.extraTemplates.isEmpty {
                        Text("· +\(session.extraTemplates.count) 扩展/自定")
                            .font(.caption)
                            .foregroundStyle(palette.accent)
                    }
                }
            }
            ScrollView(.horizontal, showsIndicators: true) {
                HStack(spacing: 8) {
                    ForEach(session.allTemplates.indices, id: \.self) { index in
                        let descriptor = session.allTemplates[index]
                        let template = descriptor.template
                        let selected = template.id == session.selectedTemplateID
                        let swatches = templateSwatches(for: index, palette: palette)
                        Button {
                            AtelierSoundFeedback.play(.chapterTick, enabled: soundEnabled, mutedByActivePlayback: session.isPlaying)
                            if let anim = ShiguangbuMotion.tactileSnap(for: motionLevel) {
                                withAnimation(anim) { session.selectTemplate(id: template.id) }
                            } else {
                                session.selectTemplate(id: template.id)
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                // Film cartridge mood color strip
                                HStack(spacing: 2) {
                                    ForEach(swatches.indices, id: \.self) { sIdx in
                                        Capsule()
                                            .fill(swatches[sIdx])
                                            .frame(height: 3.5)
                                    }
                                }
                                .accessibilityHidden(true)

                                HStack(spacing: 4) {
                                    Text(verbatim: template.name)
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(palette.ink)
                                        .lineLimit(1)
                                    if descriptor.isRecommended {
                                        Text("推荐")
                                            .font(.caption2)
                                            .foregroundStyle(palette.accent)
                                            .padding(.horizontal, 4)
                                            .padding(.vertical, 1)
                                            .background(palette.accent.opacity(0.16), in: Capsule())
                                    }
                                    Spacer(minLength: 0)
                                    if selected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.caption)
                                            .foregroundStyle(palette.accent)
                                            .accessibilityHidden(true)
                                    }
                                }
                                Text(verbatim: descriptor.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(palette.secondaryInk)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .frame(width: 140, alignment: .leading)
                            .background(
                                selected ? palette.surfaceTint : palette.paper,
                                in: RoundedRectangle(cornerRadius: 11)
                            )
                            .overlay {
                                if selected {
                                    RoundedRectangle(cornerRadius: 11)
                                        .strokeBorder(palette.accent, lineWidth: 1.6)
                                        .matchedGeometryEffect(id: "movie-template-ring", in: templateRackNamespace)
                                } else {
                                    RoundedRectangle(cornerRadius: 11)
                                        .strokeBorder(palette.border, lineWidth: 1)
                                }
                            }
                            .hoverTilt3D(cornerRadius: 11, maxDegrees: 2.6, liftOffset: -1.5)
                        }
                        .buttonStyle(TactilePressButtonStyle(motionLevel: motionLevel))
                        .accessibilityIdentifier("photo-movie-template-\(template.id)")
                    }
                }
                .padding(.vertical, 3)
            }
        }
    }

    private func templateSwatches(for index: Int, palette: WarmAlbumPalette) -> [Color] {
        let presets: [[Color]] = [
            [palette.goldLeaf, palette.copperGlow, palette.accent],
            [Color(red: 0.90, green: 0.62, blue: 0.34), Color(red: 0.72, green: 0.36, blue: 0.28), palette.goldLeaf],
            [Color(red: 0.36, green: 0.56, blue: 0.48), Color(red: 0.78, green: 0.72, blue: 0.54), palette.copperGlow],
            [Color(red: 0.28, green: 0.38, blue: 0.58), palette.goldLeaf, Color(red: 0.62, green: 0.54, blue: 0.74)],
        ]
        return presets[index % presets.count]
    }

    private func musicBar(palette: WarmAlbumPalette) -> some View {
        HStack(spacing: 8) {
            Image(systemName: session.musicMode == .muted ? "speaker.slash" : "music.note")
                .foregroundStyle(palette.accent)
                .accessibilityHidden(true)
            Text(verbatim: session.activeMusicDisplayName)
                .foregroundStyle(palette.ink)
                .lineLimit(1)
                .truncationMode(.middle)
                .accessibilityIdentifier("photo-movie-music-name")
            Spacer()
            if session.musicMode != .templateDefault {
                Button("恢复模板配乐", action: session.useTemplateMusic)
                    .buttonStyle(.borderless)
                    .disabled(busy)
                    .accessibilityIdentifier("photo-movie-use-template-music")
            }
            if session.musicMode != .muted {
                Button("静音", action: session.muteMusic)
                    .buttonStyle(.borderless)
                    .disabled(busy)
                    .accessibilityIdentifier("photo-movie-mute-music")
            }
        }
        .font(.subheadline)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(palette.paper, in: RoundedRectangle(cornerRadius: 10))
        .overlay {
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(palette.border, lineWidth: 1)
        }
    }

    @ViewBuilder
    private func photoThumbnail(for item: PhotoMovieSession.PhotoItem) -> some View {
        if let image = NSImage(contentsOf: item.thumbnailURL) {
            Image(nsImage: image)
                .resizable()
                .scaledToFill()
        } else {
            Image(systemName: "photo")
        }
    }

    @ViewBuilder
    private func feedback(palette: WarmAlbumPalette) -> some View {
        if session.operation == .exporting {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("正在导出回忆短片…")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(palette.ink)
                        Spacer()
                        KineticNumberText(
                            "\(Int((session.progress * 100).rounded()))%",
                            font: .caption.weight(.bold),
                            color: palette.accent
                        )
                    }
                    // Fluid copper-gold light ribbon progress bar
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule().fill(palette.surfaceTint)
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [palette.buttonTint, palette.copperGlow, palette.goldLeaf],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(8, proxy.size.width * min(1, max(0, session.progress))))
                                .animation(ShiguangbuMotion.tactileSnap(for: motionLevel), value: session.progress)
                        }
                    }
                    .frame(height: 7)
                }
                Button("取消导出", action: session.cancelCurrentOperation)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("photo-movie-cancel-export")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(palette.paper, in: RoundedRectangle(cornerRadius: 10))
            .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(palette.border, lineWidth: 1) }
        } else if session.operation == .previewing {
            HStack(spacing: 10) {
                ProgressView("正在生成预览…", value: session.progress, total: 1.0)
                    .tint(palette.accent)
                Button("取消", action: session.cancelCurrentOperation)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("photo-movie-cancel-preview")
            }
        } else if session.operation == .importing {
            ProgressView("正在导入照片…")
                .controlSize(.small)
        }

        if let message = pickerMessage ?? session.message {
            HStack(spacing: 10) {
                Text(verbatim: message)
                    .foregroundStyle(palette.ink)
                    .accessibilityIdentifier("photo-movie-status")
                Spacer()
                if let exportedURL = session.lastExportURL,
                   FileManager.default.fileExists(atPath: exportedURL.path),
                   session.operation == nil {
                    Button("将导出短片送去剪辑", systemImage: "scissors") {
                        onSendExportedMovieToEditor(exportedURL)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(palette.buttonTint)
                    .controlSize(.small)
                    .accessibilityIdentifier("photo-movie-send-export-to-video")
                    .transition(motionLevel == .staticEyeCare ? .identity : .opacity.combined(with: .move(edge: .trailing)))
                }
            }
            .animation(ShiguangbuMotion.cardExtract(for: motionLevel), value: session.lastExportURL)
        }

        if !session.importIssues.isEmpty {
            ScrollView {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(session.importIssues) { issue in
                        Text(verbatim: "\(issue.name) · \(issue.explanation)")
                    }
                }
            }
            .frame(maxHeight: 52)
            .accessibilityIdentifier("photo-movie-import-issues")
        }
    }

    private func formattedTimecode(seconds: Double) -> String {
        let clamped = max(0, seconds)
        let mins = Int(clamped) / 60
        let secs = Int(clamped) % 60
        let frames = Int(((clamped - floor(clamped)) * 30.0).rounded()) % 30
        return String(format: "%02d:%02d:%02d", mins, secs, frames)
    }

    private func move(by offset: Int) {
        let target = selection + offset
        guard session.photos.indices.contains(target) else { return }
        AtelierSoundFeedback.play(.tap, enabled: soundEnabled, mutedByActivePlayback: session.isPlaying)
        if let anim = ShiguangbuMotion.tactileSnap(for: motionLevel) {
            withAnimation(anim) {
                session.movePhoto(from: selection, by: offset)
                session.selectedPhotoIndex = target
            }
        } else {
            session.movePhoto(from: selection, by: offset)
            session.selectedPhotoIndex = target
        }
    }

    private func clampSelection() {
        session.selectedPhotoIndex = min(session.selectedPhotoIndex, max(0, session.photos.count - 1))
    }

    private func presentPicker(_ kind: PickerKind) {
        pickerKind = kind
        pickerMessage = nil
        showsPicker = true
    }

    private func acceptSelection(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            if pickerKind == .photos {
                session.importPhotos(urls)
            } else if let url = urls.first {
                session.selectMusic(url)
            }
        case .failure:
            pickerMessage = String(localized: "无法打开选取结果。请重试。")
        }
    }

    private func chooseExportDestination() {
        guard let window = NSApp.keyWindow else { return }
        pickerMessage = nil
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.mpeg4Movie]
        panel.nameFieldStringValue = "回忆短片.mp4"
        panel.beginSheetModal(for: window) { response in
            guard response == .OK, let destination = panel.url else { return }
            session.export(at: destination)
        }
    }
}

private struct PhotoMoviePlayerView: NSViewRepresentable {
    let player: AVPlayer

    func makeNSView(context: Context) -> AVPlayerView {
        // Use AppKit AVPlayerView directly; SwiftUI VideoPlayer aborts on the macOS 26.7 runner.
        let view = AVPlayerView()
        view.controlsStyle = .inline
        view.setAccessibilityIdentifier("photo-movie-player")
        return view
    }

    func updateNSView(_ view: AVPlayerView, context: Context) {
        if view.player !== player {
            view.player = player
        }
    }
}
