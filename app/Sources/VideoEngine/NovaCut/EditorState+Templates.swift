import Foundation
import TemplateKit

extension EditorState {
    /// Applies a versioned video effect preset (color grading + optional LUT + optional transitions)
    /// to selected clips, or to all video clips if none is selected, as a single undoable edit.
    @discardableResult
    public func applyVideoEffectPreset(
        _ params: StudioVideoEffectParameters,
        lutReference: String?
    ) -> Bool {
        guard params.isValid else { return false }
        let selected = seleccionados()
        var targetIDs: Set<UUID> = []
        if !selected.isEmpty {
            for id in selected {
                if let trackID = montaje.pistaDe(clip: id), montaje.pista(trackID)?.tipo == .video {
                    targetIDs.insert(id)
                }
            }
        }
        if targetIDs.isEmpty {
            for track in montaje.pistasDeVideo {
                for clip in track.clips {
                    targetIDs.insert(clip.id)
                }
            }
        }
        guard !targetIDs.isEmpty else {
            status = "请先在时间轴添加至少一段视频或照片，再应用剪辑特效预设。"
            return false
        }

        performEdit(keepPosition: true) {
            for trackIdx in montaje.pistas.indices where montaje.pistas[trackIdx].tipo == .video {
                for clipIdx in montaje.pistas[trackIdx].clips.indices {
                    let clipID = montaje.pistas[trackIdx].clips[clipIdx].id
                    guard targetIDs.contains(clipID) else { continue }
                    var clip = montaje.pistas[trackIdx].clips[clipIdx]
                    clip.color.exposicion = params.exposure
                    clip.color.contraste = params.contrast
                    clip.color.saturacion = params.saturation
                    clip.color.vignette = min(1.0, max(0.0, params.vignette / 100.0))
                    clip.color.desenfoque = min(1.0, max(0.0, params.blur / 100.0))
                    if let lutReference, !lutReference.isEmpty {
                        clip.lutDeColor = lutReference
                        clip.intensidadDeLUT = params.lutIntensity
                    }
                    montaje.pistas[trackIdx].clips[clipIdx] = clip
                }
            }
        }

        if let kindRaw = params.transitionKind,
           let kind = TipoDeTransicion(rawValue: kindRaw),
           let seconds = params.transitionSeconds,
           seconds > 0 {
            applyTransitionToAll(kind, seconds: seconds)
        }
        status = "已将剪辑特效预设应用到 \(targetIDs.count) 个视频片段。"
        return true
    }

    /// Applies only a LUT color reference (preserving existing exposure/contrast/saturation adjustments)
    /// to selected video clips, or to all video clips if none is selected.
    @discardableResult
    public func applyLUTReference(_ lutReference: String, intensity: Double = 1.0) -> Bool {
        let cleaned = lutReference.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return false }
        let clampedIntensity = min(1.0, max(0.0, intensity))
        let selected = seleccionados()
        var targetIDs: Set<UUID> = []
        if !selected.isEmpty {
            for id in selected {
                if let trackID = montaje.pistaDe(clip: id), montaje.pista(trackID)?.tipo == .video {
                    targetIDs.insert(id)
                }
            }
        }
        if targetIDs.isEmpty {
            for track in montaje.pistasDeVideo {
                for clip in track.clips {
                    targetIDs.insert(clip.id)
                }
            }
        }
        guard !targetIDs.isEmpty else {
            status = "请先在时间轴添加至少一段视频或照片，再应用 LUT 滤镜。"
            return false
        }
        performEdit(keepPosition: true) {
            for trackIdx in montaje.pistas.indices where montaje.pistas[trackIdx].tipo == .video {
                for clipIdx in montaje.pistas[trackIdx].clips.indices {
                    let clipID = montaje.pistas[trackIdx].clips[clipIdx].id
                    guard targetIDs.contains(clipID) else { continue }
                    var clip = montaje.pistas[trackIdx].clips[clipIdx]
                    clip.lutDeColor = cleaned
                    clip.intensidadDeLUT = clampedIntensity
                    montaje.pistas[trackIdx].clips[clipIdx] = clip
                }
            }
        }
        status = "已将 LUT 滤镜应用到 \(targetIDs.count) 个视频片段。"
        return true
    }

    /// Applies a reusable `StudioVideoTemplateDefinition` to the active timeline:
    /// sets framing, fill mode, clip LUT/color/speed pacing, inter-clip transitions, and optional bundled music.
    @discardableResult
    public func applyVideoTemplate(
        _ template: StudioVideoTemplateDefinition,
        lutReference: String?
    ) -> Bool {
        guard (try? template.validated()) != nil else {
            status = "剪辑模板数据无效，未能应用。"
            return false
        }
        let framing = EncuadreDeProyecto(rawValue: template.framing) ?? .horizontal
        let fill = RellenoDeEncuadre(rawValue: template.fillMode) ?? .desenfoque

        performEdit(keepPosition: true) {
            montaje.encuadre = framing
            montaje.relleno = fill
            var slotCursor = 0
            for trackIdx in montaje.pistas.indices where montaje.pistas[trackIdx].tipo == .video {
                for clipIdx in montaje.pistas[trackIdx].clips.indices {
                    var clip = montaje.pistas[trackIdx].clips[clipIdx]
                    let slot = template.slots.isEmpty ? nil : template.slots[slotCursor % template.slots.count]
                    slotCursor += 1

                    let effectiveColor = slot?.color ?? template.defaultColor
                    if let color = effectiveColor {
                        clip.color.exposicion = color.exposure
                        clip.color.contraste = color.contrast
                        clip.color.saturacion = color.saturation
                        clip.color.vignette = min(1.0, max(0.0, color.vignette / 100.0))
                        clip.color.desenfoque = min(1.0, max(0.0, color.blur / 100.0))
                    }
                    if let lutReference, !lutReference.isEmpty {
                        clip.lutDeColor = lutReference
                        clip.intensidadDeLUT = slot?.lutIntensity ?? template.defaultLUTIntensity
                    }
                    if let slot, abs(slot.speed - 1.0) > 0.01 {
                        clip.velocidad = min(4.0, max(0.25, slot.speed))
                    }
                    montaje.pistas[trackIdx].clips[clipIdx] = clip
                }
            }
        }

        if let kindRaw = template.defaultTransitionKind,
           let kind = TipoDeTransicion(rawValue: kindRaw),
           template.defaultTransitionSeconds > 0 {
            applyTransitionToAll(kind, seconds: template.defaultTransitionSeconds)
        }
        if let musicID = template.musicAssetID, !musicID.isEmpty,
           Bundle.main.url(forResource: musicID, withExtension: "m4a", subdirectory: "Music") != nil {
            addMusic(musicID)
        }
        let videoClipCount = montaje.pistasDeVideo.reduce(0) { $0 + $1.clips.count }
        if videoClipCount == 0 {
            status = "已套用剪辑模板「\(template.name)」（\(framing.nombre) · \(template.slots.count) 处占位节拍），导入视频后可再次一键套用。"
        } else {
            status = "已套用剪辑模板「\(template.name)」到当前时间轴（\(videoClipCount) 段画面，\(framing.nombre)）。"
        }
        return true
    }

    /// Captures the active timeline's structure, framing, pacing, transitions, color grading, and captions
    /// into a privacy-safe `StudioVideoTemplateDefinition` with placeholder clip slots (zero personal media paths).
    public func captureVideoTemplate(
        name: String,
        subtitle: String = "从当前剪辑工程保存",
        lutIDResolver: (String?) -> String? = { raw in
            guard let raw, !raw.isEmpty else { return nil }
            let last = (raw as NSString).lastPathComponent
            return (last as NSString).deletingPathExtension
        }
    ) -> StudioVideoTemplateDefinition {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let effectiveName = cleanName.isEmpty ? "我的剪辑模板" : cleanName
        let framing = (montaje.encuadre ?? .horizontal).rawValue
        let fill = (montaje.relleno ?? .desenfoque).rawValue
        let fps = max(1, min(120, timebase.fpsNominal))

        let videoClips = montaje.pistasDeVideo.flatMap(\.clips).sorted { $0.inicio < $1.inicio }
        let subtitles = montaje.subtitulos ?? []

        var detectedTransitionKind: String? = "disolucion"
        var detectedTransitionSeconds = 0.5
        if let trans = videoClips.compactMap(\.transicionEntrada).first ?? videoClips.compactMap(\.transicionSalida).first {
            detectedTransitionKind = trans.tipo.rawValue
            detectedTransitionSeconds = min(5.0, max(0.05, timebase.segundos(trans.duracion)))
        }

        let firstClip = videoClips.first
        let defaultLUTID = lutIDResolver(firstClip?.lutDeColor)
        let defaultLUTIntensity = min(1.0, max(0.0, firstClip?.intensidadDeLUT ?? 1.0))
        let defaultColor: StudioVideoEffectParameters? = firstClip.map { clip in
            StudioVideoEffectParameters(
                exposure: min(100, max(-100, clip.color.exposicion)),
                contrast: min(100, max(-100, clip.color.contraste)),
                saturation: min(100, max(-100, clip.color.saturacion)),
                vignette: min(100, max(0, clip.color.vignette * 100.0)),
                blur: min(100, max(0, clip.color.desenfoque * 100.0)),
                lutID: lutIDResolver(clip.lutDeColor),
                lutIntensity: min(1.0, max(0.0, clip.intensidadDeLUT ?? 1.0))
            )
        }

        let slots: [StudioVideoTemplateSlot] = videoClips.isEmpty
            ? [
                StudioVideoTemplateSlot(label: "开场片段（占位）", durationSeconds: 3.0, speed: 1.0, lutID: defaultLUTID, lutIntensity: defaultLUTIntensity),
                StudioVideoTemplateSlot(label: "主线片段（占位）", durationSeconds: 4.0, speed: 1.0, lutID: defaultLUTID, lutIntensity: defaultLUTIntensity),
            ]
            : videoClips.enumerated().map { idx, clip in
                let sec = min(600.0, max(0.2, timebase.segundos(clip.duracion)))
                let caption = subtitles.first(where: { $0.inicio >= clip.inicio && $0.inicio < clip.fin })?.texto
                let clipColor = StudioVideoEffectParameters(
                    exposure: min(100, max(-100, clip.color.exposicion)),
                    contrast: min(100, max(-100, clip.color.contraste)),
                    saturation: min(100, max(-100, clip.color.saturacion)),
                    vignette: min(100, max(0, clip.color.vignette * 100.0)),
                    blur: min(100, max(0, clip.color.desenfoque * 100.0)),
                    lutID: lutIDResolver(clip.lutDeColor),
                    lutIntensity: min(1.0, max(0.0, clip.intensidadDeLUT ?? 1.0))
                )
                return StudioVideoTemplateSlot(
                    label: "片段 \(idx + 1)（占位）",
                    durationSeconds: sec,
                    speed: min(4.0, max(0.25, abs(clip.velocidad) < 0.05 ? 1.0 : abs(clip.velocidad))),
                    lutID: lutIDResolver(clip.lutDeColor),
                    lutIntensity: min(1.0, max(0.0, clip.intensidadDeLUT ?? 1.0)),
                    color: clipColor,
                    captionText: caption
                )
            }

        return StudioVideoTemplateDefinition(
            id: "user-video-tpl-\(UUID().uuidString.prefix(8).lowercased())",
            name: effectiveName,
            subtitle: subtitle,
            sourceID: StudioAssetSourceID.userImported.rawValue,
            license: "用户自备",
            framing: framing,
            fillMode: fill,
            fps: fps,
            defaultTransitionKind: detectedTransitionKind,
            defaultTransitionSeconds: detectedTransitionSeconds,
            defaultLUTID: defaultLUTID,
            defaultLUTIntensity: defaultLUTIntensity,
            defaultColor: defaultColor,
            musicAssetID: nil,
            subtitlePresetName: nil,
            slots: slots,
            usesPlaceholderMedia: true,
            createdAt: Date()
        )
    }
}
