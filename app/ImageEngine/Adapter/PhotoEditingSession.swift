import AppKit
import BirthdayCore
import CoreGraphics
import Foundation
import Observation
import TemplateKit
import UniformTypeIdentifiers

/// Main-actor adapter owning Compositor's photo editor session, auto-draft recovery, and substantive-save callbacks.
@MainActor
@Observable
final class PhotoEditingSession {
    /// Opaque project package content type exposed to the UI file panels without leaking upstream `.comp` types.
    static var projectContentType: UTType { .compositorProject }

    /// Supported source image types for photo editing entry points.
    static var supportedImageContentTypes: [UTType] { [.jpeg, .png, .heic] }

    let editor = EditorSession()
    private let draftStore: PhotoDraftRecoveryStore
    private let clock: @MainActor () -> Date

    /// Invoked strictly when a photo project with substantive edits is successfully saved (consumed by T-0302).
    var onSubstantiveProjectSaved: (@MainActor (PhotoProjectSavedEvent) -> Void)?

    private var initialSourceFingerprint: PhotoContentFingerprint?
    private var lastSavedFingerprint: PhotoContentFingerprint?
    private var hasSavedSubstantiveEdit = false
    private var draftTask: Task<Void, Never>?
    private var lastDraftRevision: UUID?
    private var attemptedInitialRestore = false

    private struct ActiveTextDraft {
        let previewLayerID: UUID
        let editingLayerID: UUID?
        let baselineLayers: [ImageLayer]
        let baselineActiveLayerID: UUID?
        var configuration: PhotoTextConfiguration
        var anchor: PhotoTextAnchor?
        var customOrigin: CGPoint?
    }

    private var activeTextDraft: ActiveTextDraft?

    private struct ActiveStickerDraft {
        let previewLayerID: UUID
        let editingLayerID: UUID?
        let baselineLayers: [ImageLayer]
        let baselineActiveLayerID: UUID?
        var configuration: PhotoStickerConfiguration
        var anchor: PhotoStickerAnchor?
        var customCenter: CGPoint?
    }

    private var activeStickerDraft: ActiveStickerDraft?

    private struct BackgroundDraft {
        let id = UUID()
        let documentID: UUID
        let baseline: [ImageLayer]
        let baseIndex: Int
        let backdropID: UUID
        var backdrop: ImageLayer?
        var mask: LayerMask? = nil
    }

    private var backgroundDraft: BackgroundDraft?
    private(set) var isAnalyzingBackground = false
    private(set) var isLoadingBackgroundPhoto = false

    private struct LayoutBaseline {
        let document: CanvasDocument
        let activeLayerID: UUID?
        let viewport: CanvasViewport

        func restore(to editor: EditorSession) {
            editor.document = document
            editor.activeLayerID = activeLayerID
            editor.viewport = viewport
        }
    }

    private struct PrintDraft {
        let baseline: LayoutBaseline
        let source: CGImage
        let templates: [BirthdayPrintTemplate]
        var template: BirthdayPrintTemplate
        var heading: String
        var message: String
        var includesSticker = true
        var photoID: UUID?
    }

    private var printDraft: PrintDraft?

    private struct CollageDraft {
        let baseline: LayoutBaseline
        var photos: [CollagePhotoItem]
        var selectedID: UUID
        var mode: PhotoCollageMode = .grid
        var gap = 18
        var previewLayerID: UUID?
    }

    private var collageDraft: CollageDraft?
    private(set) var isPainting = false
    private(set) var paintConfiguration = PhotoPaintConfiguration()

    private(set) var currentProjectReference: PhotoProjectReference?
    private(set) var documentTitle: String = String(localized: "未命名照片")
    private(set) var isBusy = false
    private(set) var statusMessage: String?
    private(set) var errorMessage: String?
    private(set) var restoredFromDraft = false
    private(set) var savedEvents: [PhotoProjectSavedEvent] = []
    private(set) var lastExportURL: URL?
    private(set) var lastExportReceipt: PhotoExportReceipt?

    var hasDocument: Bool { editor.document != nil }
    var canShareLastExport: Bool {
        guard !isBusy, let receipt = lastExportReceipt else { return false }
        return FileManager.default.fileExists(atPath: receipt.fileURL.path)
    }
    var pixelWidth: Int { editor.document?.width ?? 0 }
    var pixelHeight: Int { editor.document?.height ?? 0 }
    var zoomPercentage: Int { Int((Double(editor.viewport.zoom) * 100).rounded()) }
    private var hasCanvasLayoutPreview: Bool { isEditingPrintTemplate || isEditingCollage }
    var canUndo: Bool { !isBusy && !isEditingBackground && !hasCanvasLayoutPreview && editor.canUndo }
    var canRedo: Bool { !isBusy && !isEditingBackground && !hasCanvasLayoutPreview && editor.canRedo }
    var undoCount: Int { editor.history.undoCount }
    var redoCount: Int { editor.history.redoCount }
    var paintRevision: UUID? { isPainting ? editor.history.currentRevision : nil }
    var isCropping: Bool { editor.cropRect != nil }
    var activeCropChoice: String { editor.cropRatioChoice }
    var activeCropAspect: PhotoCropAspect? { PhotoCropAspect(rawValue: editor.cropRatioChoice) }
    var cropPixelWidth: Int { Int((editor.cropRect?.width ?? 0).rounded()) }
    var cropPixelHeight: Int { Int((editor.cropRect?.height ?? 0).rounded()) }
    var isAdjustingBasic: Bool { editor.filterEdit?.kind == .basicAdjustments }
    var isAdjustingFilter: Bool { editor.filterEdit?.kind == .lutFilter }
    var isAdjustingExposure: Bool { editor.filterEdit?.kind == .exposure }
    var isAdjustingSaturation: Bool { editor.hueSaturation != nil }
    var isAdjustingBeauty: Bool { editor.filterEdit?.kind == .portraitBeauty }
    var isAdjustingColor: Bool { isAdjustingBasic || isAdjustingFilter || isAdjustingExposure || isAdjustingSaturation || isAdjustingBeauty }
    var beautySettings: PhotoBeautySettings { editor.filterEdit?.settings.portraitBeauty ?? PhotoBeautySettings() }
    var basicAdjustments: PhotoBasicAdjustments {
        guard let edit = editor.filterEdit, edit.kind == .basicAdjustments else { return PhotoBasicAdjustments() }
        return edit.settings.basicAdjustments
    }
    var lutFilterSettings: PhotoLUTFilterSettings {
        guard let edit = editor.filterEdit, edit.kind == .lutFilter else { return PhotoLUTFilterSettings() }
        return edit.settings.lutFilter
    }
    var isComparingOriginal: Bool {
        guard let edit = editor.filterEdit, edit.kind == .basicAdjustments || edit.kind == .lutFilter || edit.kind == .portraitBeauty else { return false }
        return !edit.preview
    }
    var isEditingText: Bool { activeTextDraft != nil }
    var isEditingExistingText: Bool { activeTextDraft?.editingLayerID != nil }
    var textConfiguration: PhotoTextConfiguration { activeTextDraft?.configuration ?? PhotoTextConfiguration() }
    var textLayers: [PhotoTextLayerSummary] {
        guard let layers = editor.document?.layers else { return [] }
        return layers.reversed().compactMap { layer in
            guard let live = layer.liveText else { return nil }
            let preview = EditorSession.layerName(for: live.style.content)
            return PhotoTextLayerSummary(id: layer.id, content: preview)
        }
    }
    var isEditingSticker: Bool { activeStickerDraft != nil }
    var isEditingExistingSticker: Bool { activeStickerDraft?.editingLayerID != nil }
    var stickerConfiguration: PhotoStickerConfiguration { activeStickerDraft?.configuration ?? PhotoStickerConfiguration() }
    var stickerLayers: [PhotoStickerLayerSummary] {
        guard let layers = editor.document?.layers else { return [] }
        return layers.reversed().compactMap { layer in
            guard layer.liveText == nil, PhotoSticker.isStickerLayerName(layer.name) else { return nil }
            return PhotoStickerLayerSummary(id: layer.id, name: layer.name, sticker: PhotoSticker.matching(layerName: layer.name))
        }
    }
    var isEditingBackground: Bool { backgroundDraft != nil }
    var backgroundChoice: PhotoBackgroundChoice {
        backgroundDraft?.backdrop.flatMap(PhotoBackground.choice(for:)) ?? .transparent
    }
    var canApplyBackground: Bool { !isBusy && backgroundDraft?.mask != nil && !isLoadingBackgroundPhoto }
    var canStartBackground: Bool { canStartPaint && !isAnalyzingBackground }
    var canStartBeauty: Bool { canStartPaint }
    var isEditingPrintTemplate: Bool { printDraft != nil }
    var canStartPrintTemplate: Bool { canStartPaint }
    var canApplyPrintTemplate: Bool { !isBusy && printDraft?.photoID != nil }
    var printTemplates: [BirthdayPrintTemplate] { printDraft?.templates ?? [] }
    var selectedPrintTemplateID: String? { printDraft?.template.id }
    var printHeading: String { printDraft?.heading ?? "" }
    var printMessage: String { printDraft?.message ?? "" }
    var printIncludesSticker: Bool { printDraft?.includesSticker ?? false }
    var isEditingCollage: Bool { collageDraft != nil }
    var canStartCollage: Bool { canStartPaint }
    var canApplyCollage: Bool { !isBusy && collageDraft?.previewLayerID != nil }
    var collagePhotos: [CollagePhotoItem] { collageDraft?.photos ?? [] }
    var selectedCollagePhoto: CollagePhotoItem? { collageSelectedIndex.map { collagePhotos[$0] } }
    var collageMode: PhotoCollageMode { collageDraft?.mode ?? .grid }
    var collageGap: Int { collageDraft?.gap ?? 18 }
    var canAddCollagePhotos: Bool { !isBusy && isEditingCollage && collagePhotos.count < PhotoCollageLayout.photoCount.upperBound }
    var canMoveCollagePhotoEarlier: Bool { (collageSelectedIndex ?? 0) > 0 }
    var canMoveCollagePhotoLater: Bool { (collageSelectedIndex ?? collagePhotos.count) < collagePhotos.count - 1 }
    private var collageSelectedIndex: Int? {
        guard let draft = collageDraft else { return nil }
        return draft.photos.firstIndex { $0.id == draft.selectedID }
    }
    private var hasLayerPreview: Bool { isEditingText || isEditingSticker || isEditingBackground || hasCanvasLayoutPreview }
    var canEdit: Bool { !isBusy && editor.document != nil && editor.canEditLayers && !hasLayerPreview && !isPainting }
    var canCrop: Bool { !isBusy && editor.document != nil && editor.canStartProjectOperation && !isAdjustingColor && !hasLayerPreview && !isPainting }
    var canAdjustColors: Bool { !isBusy && editor.document != nil && editor.canStartProjectOperation && editor.canAdjustColors && editor.cropRect == nil && !hasLayerPreview && !isPainting }
    var canStartText: Bool { canEdit && editor.cropRect == nil && !isAdjustingColor }
    var canStartSticker: Bool { canStartText }
    var canStartPaint: Bool { canStartText }
    var canSave: Bool { !isBusy && editor.document != nil && editor.canStartProjectOperation && editor.cropRect == nil && !isAdjustingColor && !hasLayerPreview && !isPainting }
    var needsDraftFlush: Bool { !isEditingText && !isEditingSticker && editor.document != nil && (draftTask != nil || lastDraftRevision != editor.history.currentRevision) }

    var exposureValue: Double {
        editor.filterEdit?.settings.exposure.exposure ?? 0
    }

    var saturationValue: Double {
        editor.hueSaturation?.settings.saturation ?? 0
    }

    var suggestedProjectFilename: String {
        if let existing = currentProjectReference?.fileURL.lastPathComponent {
            return existing
        }
        let base = editor.sourceImageURL?.deletingPathExtension().lastPathComponent ?? documentTitle
        return "\(base).comp"
    }

    var suggestedProjectDirectory: URL? {
        currentProjectReference?.fileURL.deletingLastPathComponent()
            ?? editor.sourceImageURL?.deletingLastPathComponent()
    }

    func suggestedExportFilename(for format: PhotoExportFormat) -> String {
        let base = currentProjectReference?.fileURL.deletingPathExtension().lastPathComponent
            ?? editor.sourceImageURL?.deletingPathExtension().lastPathComponent
            ?? documentTitle
        return "\(base)-edited.\(format.fileExtension)"
    }

    init(draftStore: PhotoDraftRecoveryStore, clock: @escaping @MainActor () -> Date = { Date() }) {
        self.draftStore = draftStore
        self.clock = clock
        editor.skipsInitialClipboardCanvasSize = true
    }

    /// Imports a local photo file read-only as a fresh editing document without emitting a memory save callback.
    @discardableResult
    func importPhoto(from url: URL) async -> Bool {
        guard !isBusy else { return false }
        isBusy = true
        defer { isBusy = false }
        errorMessage = nil
        statusMessage = nil

        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            guard url.isFileURL else { throw ImageImportError.unsupported }
            let asset = try await ImageImporter.shared.decode(url)
            cancelCollage()
            cancelPrintTemplate()
            cancelBackgroundTool()
            finishPaintTool()
            cancelTextTool()
            cancelStickerTool()
            editor.cancelFilter()
            editor.cancelHueSaturation()
            editor.clearProject()
            editor.insert(asset)
            editor.sourceImageURL = url
            editor.history.reset()
            editor.selectTool(.hand)

            documentTitle = url.deletingPathExtension().lastPathComponent
            currentProjectReference = nil
            lastExportReceipt = nil
            restoredFromDraft = false
            hasSavedSubstantiveEdit = false
            lastSavedFingerprint = nil
            initialSourceFingerprint = editor.projectSnapshot().map(PhotoContentFingerprint.compute(for:))
            lastDraftRevision = nil
            statusMessage = String(localized: "已打开照片。")
            scheduleDraftSave()
            return true
        } catch {
            errorMessage = String(localized: "无法打开所选照片。请确认文件未损坏且可读后重试。")
            return false
        }
    }

    /// Handles dropped Finder files: opens a saved project package or imports the first supported photo.
    @discardableResult
    func openDroppedURLs(_ urls: [URL]) async -> Bool {
        guard let first = urls.first else { return false }
        if first.pathExtension.lowercased() == "comp" {
            return await openProject(at: first)
        }
        return await importPhoto(from: first)
    }

    // MARK: - Editing Operations

    func beginCrop(_ aspect: PhotoCropAspect) {
        beginCrop(aspectChoice: aspect.compositorChoice)
    }

    func beginCrop(aspectChoice: String) {
        guard canCrop, let document = editor.document else { return }
        errorMessage = nil
        editor.selectTool(.crop)
        editor.cropRatioChoice = aspectChoice
        let ratio = PhotoCropAspect.resolvedRatio(for: aspectChoice, canvasSize: document.size)
        editor.cropRect = PhotoCropAspect.centeredCropRect(in: document.size, ratio: ratio)
    }

    /// Validates a user-entered `W:H` crop ratio string and updates the centered crop frame when valid.
    @discardableResult
    func applyCustomCropRatio(_ raw: String) -> Bool {
        guard canCrop, editor.document != nil else { return false }
        guard let parsed = PhotoCropAspect.normalizedCustomRatio(raw) else {
            errorMessage = String(localized: "请输入有效的宽高比（如 4:5 或 3:2）。")
            return false
        }
        beginCrop(aspectChoice: parsed.choice)
        return true
    }

    /// Updates the active crop rectangle directly (clamped to integer pixels inside the canvas).
    func setCropRect(_ rect: CGRect) {
        guard canCrop, let document = editor.document else { return }
        let clamped = PhotoCropAspect.clampedToCanvas(CropGeometry.snapped(rect), canvasSize: document.size)
        guard CropGeometry.valid(clamped) else { return }
        errorMessage = nil
        editor.selectTool(.crop)
        editor.cropRect = clamped
    }

    /// Resets the active crop frame to full-canvas free mode without exiting crop mode.
    func resetCropRect() {
        guard isCropping, let document = editor.document else { return }
        errorMessage = nil
        editor.cropRatioChoice = PhotoCropAspect.free.compositorChoice
        editor.cropRect = PhotoCropAspect.centeredCropRect(in: document.size, ratio: nil)
    }

    func commitCrop() async {
        guard !isBusy, editor.cropRect != nil else { return }
        errorMessage = nil
        await editor.commitCrop()
        if let cropError = editor.cropError {
            errorMessage = cropError
            editor.cropError = nil
            return
        }
        if editor.cropRect == nil {
            editor.selectTool(.hand)
            restoredFromDraft = false
            statusMessage = String(localized: "已应用裁剪。")
            scheduleDraftSave()
        }
    }

    func cancelCrop() {
        errorMessage = nil
        editor.cancelCrop()
        editor.selectTool(.hand)
    }

    func rotateClockwise() {
        guard canEdit else { return }
        errorMessage = nil
        editor.rotateCanvas(clockwise: true)
        restoredFromDraft = false
        statusMessage = nil
        scheduleDraftSave()
    }

    func rotateCounterclockwise() {
        guard canEdit else { return }
        errorMessage = nil
        editor.rotateCanvas(clockwise: false)
        restoredFromDraft = false
        statusMessage = nil
        scheduleDraftSave()
    }

    func flipHorizontal() {
        guard canEdit else { return }
        errorMessage = nil
        editor.flipCanvas(horizontally: true)
        restoredFromDraft = false
        statusMessage = nil
        scheduleDraftSave()
    }

    func flipVertical() {
        guard canEdit else { return }
        errorMessage = nil
        editor.flipCanvas(horizontally: false)
        restoredFromDraft = false
        statusMessage = nil
        scheduleDraftSave()
    }

    func beginBasicAdjustments() {
        guard canAdjustColors else { return }
        errorMessage = nil
        statusMessage = nil
        editor.beginFilter(.basicAdjustments)
    }

    func updateBasicAdjustments(_ change: (inout PhotoBasicAdjustments) -> Void) {
        guard let edit = editor.filterEdit, edit.kind == .basicAdjustments else { return }
        var settings = edit.settings
        change(&settings.basicAdjustments)
        settings.basicAdjustments = settings.basicAdjustments.normalized
        editor.updateFilter(settings, preview: edit.preview)
    }

    func setComparingOriginal(_ comparing: Bool) {
        guard let edit = editor.filterEdit, edit.kind == .basicAdjustments || edit.kind == .lutFilter || edit.kind == .portraitBeauty else { return }
        editor.updateFilter(edit.settings, preview: !comparing)
    }

    func beginFilterPresets() {
        guard canAdjustColors else { return }
        errorMessage = nil
        statusMessage = nil
        editor.beginFilter(.lutFilter)
    }

    func selectFilterPreset(_ preset: PhotoFilterPreset?) {
        guard let edit = editor.filterEdit, edit.kind == .lutFilter else { return }
        var settings = edit.settings
        settings.lutFilter.preset = preset
        if preset != nil && settings.lutFilter.intensity <= 0 {
            settings.lutFilter.intensity = 1.0
        }
        settings.lutFilter = settings.lutFilter.normalized
        editor.updateFilter(settings, preview: edit.preview)
    }

    func updateFilterIntensity(_ value: Double) {
        guard let edit = editor.filterEdit, edit.kind == .lutFilter else { return }
        var settings = edit.settings
        settings.lutFilter.intensity = value
        settings.lutFilter = settings.lutFilter.normalized
        editor.updateFilter(settings, preview: edit.preview)
    }

    func resetBasicAdjustment(_ keyPath: WritableKeyPath<PhotoBasicAdjustments, Double>) {
        updateBasicAdjustments { $0[keyPath: keyPath] = 0 }
    }

    func resetAllBasicAdjustments() {
        guard let edit = editor.filterEdit, edit.kind == .basicAdjustments else { return }
        var settings = edit.settings
        settings.basicAdjustments = PhotoBasicAdjustments()
        editor.updateFilter(settings, preview: edit.preview)
    }

    func beginExposureAdjustment() {
        guard canAdjustColors else { return }
        errorMessage = nil
        editor.beginFilter(.exposure)
    }

    func updateExposure(_ value: Double) {
        guard let edit = editor.filterEdit, edit.kind == .exposure else { return }
        var settings = edit.settings
        settings.exposure.exposure = min(2, max(-2, value))
        editor.updateFilter(settings, preview: true)
    }

    func beginSaturationAdjustment() {
        guard canAdjustColors else { return }
        errorMessage = nil
        editor.beginHueSaturation()
    }

    func updateSaturation(_ value: Double) {
        guard let edit = editor.hueSaturation else { return }
        var settings = edit.settings
        settings.saturation = min(100, max(-100, value))
        editor.updateHueSaturation(settings, preview: true)
    }

    func beginBeautyTool() async {
        guard canStartBeauty, selectBasePhotoLayer(), let source = editor.activeLayer?.asset else { return }
        isBusy = true
        defer { isBusy = false }
        errorMessage = nil
        statusMessage = String(localized: "正在识别人脸。")
        defer { statusMessage = nil }
        do {
            let faces = try await Task.detached(priority: .userInitiated) {
                try PhotoBeautySettings.detectFaces(in: source.image)
            }.value
            guard !faces.isEmpty else {
                errorMessage = String(localized: "未发现可用人脸，请选取面部清晰的照片。")
                return
            }
            var settings = editor.filterSettings
            settings.portraitBeauty = PhotoBeautySettings(faces: faces)
            editor.beginFilter(.portraitBeauty, initialSettings: settings)
        } catch {
            errorMessage = String(localized: "无法识别人脸，请重试或选取另一张照片。")
        }
    }

    func updateBeautySettings(_ change: (inout PhotoBeautySettings) -> Void) {
        guard let edit = editor.filterEdit, edit.kind == .portraitBeauty else { return }
        var settings = edit.settings
        change(&settings.portraitBeauty)
        editor.updateFilter(settings, preview: edit.preview)
    }

    func commitActiveAdjustment() async {
        guard !isBusy else { return }
        errorMessage = nil
        let previousRevision = editor.history.currentRevision
        let wasFilter = isAdjustingFilter
        let wasBeauty = isAdjustingBeauty
        if editor.hueSaturation != nil {
            await editor.commitHueSaturation()
        } else if editor.filterEdit != nil {
            await editor.commitFilter()
        } else {
            return
        }
        if let brushError = editor.brushError {
            errorMessage = brushError
            editor.brushError = nil
            return
        }
        if editor.history.currentRevision != previousRevision {
            restoredFromDraft = false
            if wasBeauty { statusMessage = String(localized: "已应用人像美颜。") }
            else { statusMessage = wasFilter ? String(localized: "已应用滤镜。") : String(localized: "已应用调色。") }
            scheduleDraftSave()
        }
    }

    func cancelActiveAdjustment() {
        editor.cancelFilter()
        editor.cancelHueSaturation()
    }

    // MARK: - Non-Destructive Text Tool (F-10)

    func beginNewTextLayer() {
        guard canStartText, let document = editor.document else { return }
        errorMessage = nil
        statusMessage = nil
        var config = PhotoTextConfiguration()
        config.fontSize = PhotoTextConfiguration.defaultFontSize(for: document.size)
        let draft = ActiveTextDraft(
            previewLayerID: UUID(),
            editingLayerID: nil,
            baselineLayers: document.layers,
            baselineActiveLayerID: editor.activeLayerID,
            configuration: config,
            anchor: .center,
            customOrigin: nil
        )
        activeTextDraft = draft
        refreshLiveTextPreview()
    }

    func beginEditingTextLayer(id: UUID) {
        guard canStartText, let document = editor.document,
              let layer = document.layers.first(where: { $0.id == id }),
              let liveText = layer.liveText else { return }
        errorMessage = nil
        statusMessage = nil
        let config = PhotoTextConfiguration.from(style: liveText.style, effects: layer.effects)
        let draft = ActiveTextDraft(
            previewLayerID: layer.id,
            editingLayerID: layer.id,
            baselineLayers: document.layers,
            baselineActiveLayerID: editor.activeLayerID,
            configuration: config,
            anchor: nil,
            customOrigin: layer.origin
        )
        activeTextDraft = draft
        refreshLiveTextPreview()
    }

    func updateTextConfiguration(_ change: (inout PhotoTextConfiguration) -> Void) {
        guard var draft = activeTextDraft else { return }
        change(&draft.configuration)
        draft.configuration = draft.configuration.normalized
        activeTextDraft = draft
        refreshLiveTextPreview()
    }

    func placeActiveText(at anchor: PhotoTextAnchor) {
        guard var draft = activeTextDraft else { return }
        draft.anchor = anchor
        draft.customOrigin = nil
        activeTextDraft = draft
        refreshLiveTextPreview()
    }

    func nudgeActiveText(dx: CGFloat, dy: CGFloat) {
        guard var draft = activeTextDraft, let document = editor.document else { return }
        let currentOrigin: CGPoint
        if let existing = document.layers.first(where: { $0.id == draft.previewLayerID }) {
            currentOrigin = existing.origin
        } else {
            currentOrigin = draft.customOrigin ?? .zero
        }
        draft.anchor = nil
        draft.customOrigin = CGPoint(x: (currentOrigin.x + dx).rounded(), y: (currentOrigin.y + dy).rounded())
        activeTextDraft = draft
        refreshLiveTextPreview()
    }

    func commitTextTool() {
        guard let draft = activeTextDraft, let document = editor.document else { return }
        errorMessage = nil
        let baselineLayers = draft.baselineLayers
        let baselineActiveID = draft.baselineActiveLayerID
        activeTextDraft = nil

        // Restore pre-edit state cleanly before opening a single atomic undo transaction.
        editor.document?.layers = baselineLayers
        editor.activeLayerID = baselineActiveID

        guard draft.configuration.hasVisibleContent else {
            if let existingID = draft.editingLayerID {
                deleteTextLayer(id: existingID)
            }
            return
        }
        do {
            let finalLayer = try buildTextLayer(for: draft, canvasSize: document.size)
            if let existingID = draft.editingLayerID,
               let index = baselineLayers.firstIndex(where: { $0.id == existingID }) {
                let previous = baselineLayers[index]
                if previous.liveText?.style == finalLayer.liveText?.style
                    && previous.effects == finalLayer.effects
                    && previous.transform == finalLayer.transform {
                    return
                }
                editor.beginEdit("编辑文字")
                editor.document?.layers[index] = finalLayer
                editor.activeLayerID = finalLayer.id
                editor.endEdit()
            } else {
                editor.beginEdit("添加文字")
                editor.document?.layers.append(finalLayer)
                editor.activeLayerID = finalLayer.id
                editor.endEdit()
            }
            restoredFromDraft = false
            statusMessage = String(localized: "已应用文字。")
            scheduleDraftSave()
        } catch {
            errorMessage = String(localized: "无法生成文字图层。请检查字号或内容后重试。")
        }
    }

    func cancelTextTool() {
        guard let draft = activeTextDraft else { return }
        activeTextDraft = nil
        editor.document?.layers = draft.baselineLayers
        editor.activeLayerID = draft.baselineActiveLayerID
    }

    func deleteTextLayer(id: UUID) {
        guard !isBusy, !isEditingText, editor.document?.layers.contains(where: { $0.id == id && $0.liveText != nil }) == true else { return }
        errorMessage = nil
        editor.deleteLayer(id)
        restoredFromDraft = false
        statusMessage = String(localized: "已删除文字图层。")
        scheduleDraftSave()
    }

    private func refreshLiveTextPreview() {
        guard let draft = activeTextDraft, let document = editor.document else { return }
        var previewLayers = draft.baselineLayers
        if !draft.configuration.hasVisibleContent {
            if let existingID = draft.editingLayerID {
                previewLayers.removeAll { $0.id == existingID }
            }
            editor.document?.layers = previewLayers
            return
        }
        do {
            let previewLayer = try buildTextLayer(for: draft, canvasSize: document.size)
            if let existingID = draft.editingLayerID,
               let index = previewLayers.firstIndex(where: { $0.id == existingID }) {
                previewLayers[index] = previewLayer
            } else {
                previewLayers.append(previewLayer)
            }
            editor.document?.layers = previewLayers
            editor.activeLayerID = previewLayer.id
        } catch {
            errorMessage = String(localized: "无法预览文字图层。")
        }
    }

    private func buildTextLayer(for draft: ActiveTextDraft, canvasSize: CGSize) throws -> ImageLayer {
        var style = draft.configuration.makeLayerTextStyle()
        if let editingID = draft.editingLayerID {
            style.boxSize = draft.baselineLayers.first(where: { $0.id == editingID })?.liveText?.style.boxSize
        }
        let image = try EditorSession.textImage(style)
        let thumbnail = try PixelAdjust.thumbnail(of: image)
        let imageSize = CGSize(width: image.width, height: image.height)
        let origin: CGPoint
        if let anchor = draft.anchor {
            origin = anchor.origin(for: imageSize, in: canvasSize)
        } else if let customOrigin = draft.customOrigin {
            origin = customOrigin
        } else {
            origin = PhotoTextAnchor.center.origin(for: imageSize, in: canvasSize)
        }
        let name = EditorSession.layerName(for: style.content)
        let asset = ImportedImage(image: image, thumbnail: thumbnail, name: name)
        let effects = draft.configuration.makeLayerEffects()
        let text = LayerText(style: style, image: image)

        if let existingID = draft.editingLayerID,
           var existing = draft.baselineLayers.first(where: { $0.id == existingID }) {
            existing.name = name
            existing.asset = asset
            existing.text = text
            existing.effects = effects.isEmpty ? nil : effects
            existing.transform.origin = origin
            existing.transform.size = imageSize
            return existing
        }

        return ImageLayer(
            id: draft.previewLayerID,
            asset: asset,
            name: name,
            isVisible: true,
            transform: LayerTransform(origin: origin, size: imageSize),
            effects: effects.isEmpty ? nil : effects,
            text: text
        )
    }

    // MARK: - Birthday Sticker Pack Tool (F-11)

    func beginNewStickerLayer(_ initialSticker: PhotoSticker = .birthdayCake) {
        guard canStartSticker, let document = editor.document else { return }
        errorMessage = nil
        statusMessage = nil
        let config = PhotoStickerConfiguration(sticker: initialSticker)
        let draft = ActiveStickerDraft(
            previewLayerID: UUID(),
            editingLayerID: nil,
            baselineLayers: document.layers,
            baselineActiveLayerID: editor.activeLayerID,
            configuration: config,
            anchor: .topRight,
            customCenter: nil
        )
        activeStickerDraft = draft
        refreshLiveStickerPreview()
    }

    func beginEditingStickerLayer(id: UUID) {
        guard canStartSticker, let document = editor.document,
              let layer = document.layers.first(where: { $0.id == id && $0.liveText == nil && PhotoSticker.isStickerLayerName($0.name) }) else { return }
        errorMessage = nil
        statusMessage = nil
        let config = PhotoStickerConfiguration.from(
            layerName: layer.name,
            transform: layer.transform,
            opacity: layer.opacity,
            canvasSize: document.size
        )
        let draft = ActiveStickerDraft(
            previewLayerID: layer.id,
            editingLayerID: layer.id,
            baselineLayers: document.layers,
            baselineActiveLayerID: editor.activeLayerID,
            configuration: config,
            anchor: nil,
            customCenter: layer.transform.center
        )
        activeStickerDraft = draft
        refreshLiveStickerPreview()
    }

    func updateStickerConfiguration(_ change: (inout PhotoStickerConfiguration) -> Void) {
        guard var draft = activeStickerDraft else { return }
        change(&draft.configuration)
        draft.configuration = draft.configuration.normalized
        activeStickerDraft = draft
        refreshLiveStickerPreview()
    }

    func placeActiveSticker(at anchor: PhotoStickerAnchor) {
        guard var draft = activeStickerDraft else { return }
        draft.anchor = anchor
        draft.customCenter = nil
        activeStickerDraft = draft
        refreshLiveStickerPreview()
    }

    func commitStickerTool() {
        guard let draft = activeStickerDraft, let document = editor.document else { return }
        errorMessage = nil
        let baselineLayers = draft.baselineLayers
        let baselineActiveID = draft.baselineActiveLayerID
        activeStickerDraft = nil

        editor.document?.layers = baselineLayers
        editor.activeLayerID = baselineActiveID

        do {
            let finalLayer = try buildStickerLayer(for: draft, canvasSize: document.size)
            if let existingID = draft.editingLayerID,
               let index = baselineLayers.firstIndex(where: { $0.id == existingID }) {
                let previous = baselineLayers[index]
                if previous.name == finalLayer.name
                    && previous.transform == finalLayer.transform
                    && abs(previous.opacity - finalLayer.opacity) < 1e-6 {
                    return
                }
                editor.beginEdit("调整贴纸")
                editor.document?.layers[index] = finalLayer
                editor.activeLayerID = finalLayer.id
                editor.endEdit()
            } else {
                editor.beginEdit("添加贴纸")
                editor.document?.layers.append(finalLayer)
                editor.activeLayerID = finalLayer.id
                editor.endEdit()
            }
            restoredFromDraft = false
            statusMessage = String(localized: "已应用贴纸。")
            scheduleDraftSave()
        } catch {
            errorMessage = String(localized: "无法添加贴纸，请确认贴纸素材完整后重试。")
        }
    }

    func cancelStickerTool() {
        guard let draft = activeStickerDraft else { return }
        activeStickerDraft = nil
        editor.document?.layers = draft.baselineLayers
        editor.activeLayerID = draft.baselineActiveLayerID
    }

    func deleteStickerLayer(id: UUID) {
        guard !isBusy, !isEditingText, !isEditingSticker,
              editor.document?.layers.contains(where: { $0.id == id && $0.liveText == nil && PhotoSticker.isStickerLayerName($0.name) }) == true else { return }
        errorMessage = nil
        editor.deleteLayer(id)
        restoredFromDraft = false
        statusMessage = String(localized: "已删除贴纸。")
        scheduleDraftSave()
    }

    private func refreshLiveStickerPreview() {
        guard let draft = activeStickerDraft, let document = editor.document else { return }
        var previewLayers = draft.baselineLayers
        do {
            let previewLayer = try buildStickerLayer(for: draft, canvasSize: document.size)
            if let existingID = draft.editingLayerID,
               let index = previewLayers.firstIndex(where: { $0.id == existingID }) {
                previewLayers[index] = previewLayer
            } else {
                previewLayers.append(previewLayer)
            }
            editor.document?.layers = previewLayers
            editor.activeLayerID = previewLayer.id
        } catch {
            errorMessage = String(localized: "无法预览贴纸。")
        }
    }

    private func buildStickerLayer(for draft: ActiveStickerDraft, canvasSize: CGSize) throws -> ImageLayer {
        let config = draft.configuration.normalized
        let image = try PhotoStickerCache.image(for: config.sticker)
        let thumbnail = try PixelAdjust.thumbnail(of: image)
        let targetSize = config.resolvedSize(for: canvasSize)
        let origin: CGPoint
        if let anchor = draft.anchor {
            origin = anchor.origin(for: targetSize, in: canvasSize)
        } else if let center = draft.customCenter {
            origin = CGPoint(
                x: (center.x - targetSize.width / 2.0).rounded(),
                y: (center.y - targetSize.height / 2.0).rounded()
            )
        } else {
            origin = PhotoStickerAnchor.center.origin(for: targetSize, in: canvasSize)
        }
        var transform = LayerTransform(origin: origin, size: targetSize)
        transform.rotation = CGFloat(config.rotationDegrees)
        let name = config.sticker.layerName
        let asset = ImportedImage(image: image, thumbnail: thumbnail, name: name)

        if let existingID = draft.editingLayerID,
           var existing = draft.baselineLayers.first(where: { $0.id == existingID }) {
            existing.name = name
            existing.asset = asset
            existing.transform = transform
            existing.opacity = config.opacity
            return existing
        }

        return ImageLayer(
            id: draft.previewLayerID,
            asset: asset,
            name: name,
            isVisible: true,
            transform: transform,
            opacity: config.opacity
        )
    }

    // MARK: - Doodle Brush & Mosaic Brush Tool (F-12)

    func beginPaintTool(mode: PhotoPaintMode) {
        guard canStartPaint, selectBasePhotoLayer() else { return }
        errorMessage = nil
        statusMessage = nil
        paintConfiguration.mode = mode
        isPainting = true
        syncPaintSettingsToEditor()
        editor.canvasFocusRequest += 1
    }

    @discardableResult
    private func selectBasePhotoLayer() -> Bool {
        guard let layers = editor.document?.layers, let index = PhotoBackground.baseIndex(in: layers) else { return false }
        editor.selectLayer(layers[index].id)
        editor.isMaskSelected = false
        return true
    }

    func setPaintMode(_ mode: PhotoPaintMode) {
        guard isPainting else { return }
        paintConfiguration.mode = mode
        syncPaintSettingsToEditor()
    }

    func updatePaintConfiguration(_ change: (inout PhotoPaintConfiguration) -> Void) {
        guard isPainting else { return }
        change(&paintConfiguration)
        paintConfiguration = paintConfiguration.normalized
        syncPaintSettingsToEditor()
    }

    func finishPaintTool() {
        guard isPainting else { return }
        _ = editor.finishBrushImmediately()
        isPainting = false
        var reset = editor.brushSettings
        reset.mosaicBlockSize = 0
        editor.brushSettings = reset
        editor.selectTool(.hand)
        scheduleDraftSave()
    }

    func noteCanvasStrokeCommitted() {
        guard isPainting else { return }
        restoredFromDraft = false
        if paintConfiguration.mode == .mosaic {
            statusMessage = String(localized: "已涂抹马赛克。")
        } else {
            statusMessage = paintConfiguration.erasesPixels ? String(localized: "已擦除照片像素。") : String(localized: "已绘制涂鸦。")
        }
        scheduleDraftSave()
    }

    /// Drives the exact same Compositor brush pipeline as a canvas mouse drag across document coordinates.
    func applyPaintStroke(points: [CGPoint]) {
        guard isPainting, let first = points.first else { return }
        syncPaintSettingsToEditor()
        let before = editor.history.currentRevision
        editor.beginBrush(at: first)
        for point in points.dropFirst() {
            editor.continueBrush(at: point)
        }
        _ = editor.finishBrushImmediately()
        if let brushError = editor.brushError {
            errorMessage = brushError
            editor.brushError = nil
            return
        }
        if editor.history.currentRevision != before {
            noteCanvasStrokeCommitted()
        }
    }

    private func syncPaintSettingsToEditor() {
        let config = paintConfiguration.normalized
        paintConfiguration = config
        // Call `selectTool` BEFORE assigning `brushSettings` because `selectTool` restores parked brush tips.
        switch config.mode {
        case .doodle:
            editor.selectTool(.brush)
            editor.brushMode = config.erasesPixels ? .erase : .paint
        case .mosaic:
            editor.selectTool(.blur)
            editor.blurMode = .mosaic
        }
        editor.brushSettings = config.makeBrushSettings()
    }

    func undo() {
        guard canUndo else { return }
        errorMessage = nil
        editor.undo()
        if isPainting { selectBasePhotoLayer() }
        restoredFromDraft = false
        statusMessage = nil
        scheduleDraftSave()
    }

    func redo() {
        guard canRedo else { return }
        errorMessage = nil
        editor.redo()
        if isPainting { selectBasePhotoLayer() }
        restoredFromDraft = false
        statusMessage = nil
        scheduleDraftSave()
    }

    func zoomIn() {
        editor.zoomKeyboard(by: 1)
    }

    func zoomOut() {
        editor.zoomKeyboard(by: -1)
    }

    func fitToWindow() {
        editor.fit()
    }

    func selectHandTool() {
        if isPainting {
            finishPaintTool()
            return
        }
        editor.selectTool(.hand)
        editor.canvasFocusRequest += 1
    }

    // MARK: - Subject and Background

    func beginBackgroundTool() async {
        guard canStartBackground, let document = editor.document,
              let index = PhotoBackground.baseIndex(in: document.layers),
              let source = document.layers[index].asset else { return }
        let base = document.layers[index]
        let previousBackdrop = document.layers.first { PhotoBackground.choice(for: $0) != nil }
        let draft = BackgroundDraft(documentID: document.id, baseline: document.layers, baseIndex: index,
                                    backdropID: previousBackdrop?.id ?? UUID(), backdrop: previousBackdrop)
        backgroundDraft = draft
        errorMessage = nil
        statusMessage = nil
        editor.selectTool(.hand)

        if let mask = base.mask, mask.isEnabled, mask.placement == nil,
           mask.asset.image.width == source.image.width, mask.asset.image.height == source.image.height {
            backgroundDraft?.mask = mask
            refreshBackgroundPreview()
            return
        }

        isAnalyzingBackground = true
        defer { isAnalyzingBackground = false }
        let previousMask = base.mask
        let transform = base.transform
        do {
            let mask = try await Task.detached(priority: .userInitiated) {
                let image = try source.raster?.makeImage() ?? source.image
                let existing = previousMask?.clipImage(placement: previousMask?.placement, over: transform,
                                                       width: image.width, height: image.height)
                let result = try SubjectRemoval.subjectMask(image, under: existing, settings: FilterSettings())
                return LayerMask(asset: try LayerMask.asset(from: result))
            }.value
            guard backgroundDraft?.id == draft.id, editor.document?.id == draft.documentID else { return }
            backgroundDraft?.mask = mask
            refreshBackgroundPreview()
        } catch {
            guard backgroundDraft?.id == draft.id else { return }
            errorMessage = String(localized: "无法分离主体。请尝试主体清晰的照片。")
        }
    }

    func previewBackground(_ choice: PhotoBackgroundChoice) {
        guard canApplyBackground, let draft = backgroundDraft, let size = editor.document?.size,
              choice != .photo, choice != backgroundChoice else { return }
        do {
            backgroundDraft?.backdrop = try choice == .transparent ? nil
                : PhotoBackground.solidLayer(for: choice, canvas: size, id: draft.backdropID)
            errorMessage = nil
            refreshBackgroundPreview()
        } catch {
            errorMessage = String(localized: "无法预览所选背景。请重试。")
        }
    }

    @discardableResult
    func previewBackgroundPhoto(from url: URL) async -> Bool {
        guard canApplyBackground, let draft = backgroundDraft else { return false }
        isLoadingBackgroundPhoto = true
        defer { isLoadingBackgroundPhoto = false }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            guard url.isFileURL else { throw ImageImportError.unsupported }
            let asset = try await ImageImporter.shared.decode(url)
            guard backgroundDraft?.id == draft.id, let document = editor.document, document.id == draft.documentID else { return false }
            backgroundDraft?.backdrop = try PhotoBackground.photoLayer(asset: asset, canvas: document.size, id: draft.backdropID)
            errorMessage = nil
            refreshBackgroundPreview()
            return true
        } catch {
            if backgroundDraft?.id == draft.id {
                errorMessage = String(localized: "无法读取背景照片。请选择可读的 JPEG、PNG 或 HEIC 文件。")
            }
            return false
        }
    }

    func cancelBackgroundTool() {
        guard let draft = backgroundDraft else { return }
        backgroundDraft = nil
        if editor.document?.id == draft.documentID { editor.document?.layers = draft.baseline }
        errorMessage = nil
        scheduleDraftSave()
    }

    func commitBackgroundTool() {
        guard canApplyBackground, let draft = backgroundDraft, let document = editor.document,
              document.id == draft.documentID else { return }
        let preview = document.layers
        backgroundDraft = nil
        editor.document?.layers = draft.baseline
        guard preview != draft.baseline else { return }
        editor.beginEdit("Replace Background")
        editor.document?.layers = preview
        editor.isMaskSelected = false
        editor.endEdit()
        restoredFromDraft = false
        statusMessage = String(localized: "已应用背景。")
        scheduleDraftSave()
    }

    private func refreshBackgroundPreview() {
        guard let draft = backgroundDraft, let mask = draft.mask, editor.document?.id == draft.documentID else { return }
        var layers = draft.baseline
        layers[draft.baseIndex].mask = mask
        layers.removeAll { PhotoBackground.choice(for: $0) != nil }
        if let backdrop = draft.backdrop { layers.insert(backdrop, at: 0) }
        editor.document?.layers = layers
    }

    // MARK: - Birthday Print Templates

    func beginPrintTemplate() async {
        guard canStartPrintTemplate, let document = editor.document, let snapshot = editor.projectSnapshot() else { return }
        let baseline = LayoutBaseline(document: document, activeLayerID: editor.activeLayerID, viewport: editor.viewport)
        isBusy = true
        defer { isBusy = false }
        errorMessage = nil
        statusMessage = String(localized: "正在准备模板预览。")
        defer { statusMessage = nil }
        do {
            let templates = try PhotoPrintTemplate.load()
            guard let first = templates.first else { throw ProjectError.invalid }
            let source = try await ImageExporter.shared.render(snapshot).image
            printDraft = PrintDraft(baseline: baseline, source: source, templates: templates, template: first,
                                    heading: String(localized: "生日快乐"), message: String(localized: "愿每一天都值得珍藏"))
            editor.selectTool(.hand)
            refreshPrintPreview()
        } catch {
            errorMessage = String(localized: "无法准备生日模板。请重新打开照片后重试。")
        }
    }

    func selectPrintTemplate(_ id: String) {
        guard let template = printDraft?.templates.first(where: { $0.id == id }), id != selectedPrintTemplateID else { return }
        printDraft?.template = template
        refreshPrintPreview()
    }

    func updatePrintHeading(_ heading: String) {
        printDraft?.heading = String(heading.prefix(28))
        refreshPrintPreview()
    }

    func updatePrintMessage(_ message: String) {
        printDraft?.message = String(message.prefix(60))
        refreshPrintPreview()
    }

    func setPrintIncludesSticker(_ includesSticker: Bool) {
        printDraft?.includesSticker = includesSticker
        refreshPrintPreview()
    }

    func cancelPrintTemplate() {
        guard let draft = printDraft else { return }
        restorePrintBaseline(draft)
        errorMessage = nil
        scheduleDraftSave()
    }

    func commitPrintTemplate() {
        guard canApplyPrintTemplate, let draft = printDraft, let preview = editor.document else { return }
        restorePrintBaseline(draft)
        editor.beginEdit("Apply Birthday Template")
        editor.document = preview
        editor.activeLayerID = draft.photoID
        editor.endEdit()
        editor.fit()
        restoredFromDraft = false
        statusMessage = String(localized: "已应用生日模板。")
        scheduleDraftSave()
    }

    private func restorePrintBaseline(_ draft: PrintDraft) {
        printDraft = nil
        draft.baseline.restore(to: editor)
    }

    private func refreshPrintPreview() {
        guard let draft = printDraft else { return }
        do {
            let preview = try PhotoPrintTemplate.assemble(draft.template, source: draft.source, documentID: draft.baseline.document.id,
                                                           heading: draft.heading, message: draft.message, includesSticker: draft.includesSticker)
            let changedSize = editor.document?.size != preview.document.size
            editor.document = preview.document
            editor.activeLayerID = preview.photoID
            printDraft?.photoID = preview.photoID
            if changedSize { editor.fit() }
            errorMessage = nil
        } catch {
            printDraft?.photoID = nil
            errorMessage = String(localized: "无法预览生日模板。请更换模板后重试。")
        }
    }

    // MARK: - Photo Collage

    func beginCollage() async {
        guard canStartCollage, let document = editor.document, let snapshot = editor.projectSnapshot() else { return }
        let baseline = LayoutBaseline(document: document, activeLayerID: editor.activeLayerID, viewport: editor.viewport)
        let title = documentTitle
        isBusy = true
        defer { isBusy = false }
        errorMessage = nil
        statusMessage = nil
        do {
            let source = try await ImageExporter.shared.render(snapshot).image
            let first = CollagePhotoItem(name: title, image: source)
            collageDraft = CollageDraft(baseline: baseline, photos: [first], selectedID: first.id)
            editor.selectTool(.hand)
        } catch {
            errorMessage = String(localized: "无法准备拼图。请重新打开照片后重试。")
        }
    }

    func addCollagePhotos(from urls: [URL]) async {
        guard canAddCollagePhotos, var draft = collageDraft, !urls.isEmpty else { return }
        isBusy = true
        defer { isBusy = false }
        var failed = 0
        let available = PhotoCollageLayout.photoCount.upperBound - draft.photos.count
        let usedPixels = draft.photos.reduce(0) { $0 + $1.image.width * $1.image.height }
        var remainingPixels = DocumentLimits.documentPixelBudget - usedPixels
        for url in urls.prefix(available) {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            do {
                guard url.isFileURL else { throw ImageImportError.unsupported }
                let asset = try await ImageImporter.shared.decode(url, remainingPixels: min(remainingPixels, DocumentLimits.maxSurfacePixels))
                draft.photos.append(CollagePhotoItem(name: asset.name, image: asset.image))
                remainingPixels -= asset.image.width * asset.image.height
            } catch {
                failed += 1
            }
        }
        collageDraft = draft
        refreshCollagePreview()
        if failed > 0 || urls.count > available {
            errorMessage = String(localized: "部分照片未加入。请检查文件并保留最多 9 张。")
        }
    }

    func selectCollagePhoto(_ id: UUID) {
        guard collagePhotos.contains(where: { $0.id == id }) else { return }
        collageDraft?.selectedID = id
    }

    func moveCollagePhoto(by offset: Int) {
        guard var draft = collageDraft, let index = collageSelectedIndex, draft.photos.indices.contains(index + offset) else { return }
        draft.photos.swapAt(index, index + offset)
        collageDraft = draft
        refreshCollagePreview()
    }

    func removeCollagePhoto() {
        guard var draft = collageDraft, draft.photos.count > 1, let index = collageSelectedIndex else { return }
        draft.photos.remove(at: index)
        draft.selectedID = draft.photos[min(index, draft.photos.count - 1)].id
        collageDraft = draft
        refreshCollagePreview()
    }

    func setCollageMode(_ mode: PhotoCollageMode) {
        guard collageMode != mode else { return }
        collageDraft?.mode = mode
        refreshCollagePreview()
    }

    func setCollageGap(_ value: Int) {
        collageDraft?.gap = min(PhotoCollageLayout.gapRange.upperBound, max(PhotoCollageLayout.gapRange.lowerBound, value))
        refreshCollagePreview()
    }

    func moveCollagePhoto(horizontal: Double, vertical: Double) {
        guard let index = collageSelectedIndex else { return }
        collageDraft?.photos[index].horizontal = horizontal
        collageDraft?.photos[index].vertical = vertical
        refreshCollagePreview()
    }

    func cancelCollage() {
        guard let draft = collageDraft else { return }
        collageDraft = nil
        draft.baseline.restore(to: editor)
        errorMessage = nil
        scheduleDraftSave()
    }

    func commitCollage() {
        guard canApplyCollage, let draft = collageDraft, let preview = editor.document else { return }
        collageDraft = nil
        draft.baseline.restore(to: editor)
        editor.beginEdit("Apply Collage")
        editor.document = preview
        editor.activeLayerID = draft.previewLayerID
        editor.endEdit()
        editor.fit()
        errorMessage = nil
        restoredFromDraft = false
        statusMessage = String(localized: "已应用拼图。")
        scheduleDraftSave()
    }

    private func refreshCollagePreview() {
        guard let draft = collageDraft else { return }
        guard PhotoCollageLayout.photoCount.contains(draft.photos.count) else {
            draft.baseline.restore(to: editor)
            collageDraft?.previewLayerID = nil
            return
        }
        do {
            let preview = try PhotoCollage.assemble(draft.photos, mode: draft.mode, gap: draft.gap,
                                                    documentID: draft.baseline.document.id)
            let changedSize = editor.document?.size != preview.document.size
            editor.document = preview.document
            editor.activeLayerID = preview.selectedLayerID
            collageDraft?.previewLayerID = preview.selectedLayerID
            if changedSize { editor.fit() }
            errorMessage = nil
        } catch {
            collageDraft?.previewLayerID = nil
            errorMessage = String(localized: "无法预览拼图。请减少照片或切换布局。")
        }
    }

    // MARK: - Project Save / Reopen & Standalone Export

    /// Atomically saves the photo project. Notifies `onSubstantiveProjectSaved` only on substantive changes.
    @discardableResult
    func saveProject(to destination: URL? = nil, asNew: Bool = false) async -> Bool {
        guard canSave, let snapshot = editor.projectSnapshot() else { return false }
        guard let targetURL = destination ?? (asNew ? nil : currentProjectReference?.fileURL) else {
            return false
        }
        isBusy = true
        defer { isBusy = false }
        errorMessage = nil

        let revision = editor.history.currentRevision
        let currentFingerprint = PhotoContentFingerprint.compute(for: snapshot)
        let savedID: ProjectID
        let targetSnapshot: ProjectSnapshot
        if asNew {
            let newUUID = UUID()
            savedID = ProjectID(rawValue: newUUID)
            let manifest = snapshot.manifest
            let rewrittenManifest = ProjectManifest(
                format: manifest.format,
                version: manifest.version,
                colorSpace: manifest.colorSpace,
                resolution: manifest.resolution,
                documentID: newUUID,
                width: manifest.width,
                height: manifest.height,
                activeLayerID: manifest.activeLayerID,
                layers: manifest.layers,
                guides: manifest.guides
            )
            targetSnapshot = ProjectSnapshot(
                manifest: rewrittenManifest,
                images: snapshot.images,
                masks: snapshot.masks,
                animations: snapshot.animations
            )
        } else {
            savedID = ProjectID(rawValue: snapshot.manifest.documentID)
            targetSnapshot = snapshot
        }

        let shouldNotify: Bool
        if asNew {
            shouldNotify = (currentFingerprint != initialSourceFingerprint) || hasSavedSubstantiveEdit
        } else if let lastSaved = lastSavedFingerprint {
            shouldNotify = currentFingerprint != lastSaved
        } else {
            shouldNotify = currentFingerprint != initialSourceFingerprint
        }

        let scoped = targetURL.startAccessingSecurityScopedResource()
        defer { if scoped { targetURL.stopAccessingSecurityScopedResource() } }
        do {
            let quickLook = await ImageExporter.shared.quickLookImages(targetSnapshot)
            try await ProjectStore.shared.save(targetSnapshot, to: targetURL, quickLook: quickLook)
        } catch {
            errorMessage = String(localized: "无法保存工程。原有工程未受影响，请检查保存位置权限后重试。")
            return false
        }

        if asNew {
            editor.adoptDocumentID(savedID.rawValue)
        }
        editor.projectURL = targetURL
        editor.history.markSaved(revision)

        let reference = PhotoProjectReference(projectID: savedID, fileURL: targetURL)
        currentProjectReference = reference
        documentTitle = targetURL.deletingPathExtension().lastPathComponent
        lastSavedFingerprint = currentFingerprint
        restoredFromDraft = false

        if shouldNotify {
            hasSavedSubstantiveEdit = true
            let previewData = (try? await ImageExporter.shared.pngData(targetSnapshot)) ?? Data()
            let event = PhotoProjectSavedEvent(
                reference: reference,
                title: documentTitle,
                savedAt: clock(),
                pixelWidth: targetSnapshot.manifest.width,
                pixelHeight: targetSnapshot.manifest.height,
                previewPNGData: previewData,
                isSavedAsNew: asNew
            )
            savedEvents.append(event)
            onSubstantiveProjectSaved?(event)
        }

        statusMessage = asNew ? String(localized: "工程已另存。") : String(localized: "工程已保存。")
        _ = await saveDraftNow()
        return true
    }

    /// Reopens a saved photo project package without triggering a memory registration notification.
    @discardableResult
    func openProject(at url: URL) async -> Bool {
        guard !isBusy else { return false }
        isBusy = true
        defer { isBusy = false }
        errorMessage = nil

        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let snapshot = try await ProjectStore.shared.load(from: url)
            cancelCollage()
            cancelPrintTemplate()
            cancelBackgroundTool()
            finishPaintTool()
            cancelTextTool()
            cancelStickerTool()
            editor.cancelFilter()
            editor.cancelHueSaturation()
            editor.installProject(snapshot, from: url)
            editor.selectTool(.hand)

            let fingerprint = PhotoContentFingerprint.compute(for: snapshot)
            initialSourceFingerprint = fingerprint
            lastSavedFingerprint = fingerprint
            hasSavedSubstantiveEdit = false
            currentProjectReference = PhotoProjectReference(
                projectID: ProjectID(rawValue: snapshot.manifest.documentID),
                fileURL: url
            )
            documentTitle = url.deletingPathExtension().lastPathComponent
            lastExportReceipt = nil
            restoredFromDraft = false
            lastDraftRevision = nil
            statusMessage = String(localized: "工程已打开。")
            _ = await saveDraftNow()
            return true
        } catch {
            errorMessage = String(localized: "无法打开照片工程。请确认工程完整可读，当前编辑内容未受影响。")
            return false
        }
    }

    /// Reopens a project previously reported via `PhotoProjectReference`.
    @discardableResult
    func openProject(reference: PhotoProjectReference) async -> Bool {
        await openProject(at: reference.fileURL)
    }

    /// Exports the flattened photo at exact full canvas resolution without overwriting the source original
    /// and without notifying the memories timeline. Failed writes keep any pre-existing file and prior receipt intact.
    @discardableResult
    func exportImage(format: PhotoExportFormat, quality: Double = 0.9, to destination: URL) async -> Bool {
        guard canSave, let snapshot = editor.projectSnapshot() else { return false }
        if let source = editor.sourceImageURL,
           destination.resolvingSymlinksInPath().standardizedFileURL == source.resolvingSymlinksInPath().standardizedFileURL {
            errorMessage = String(localized: "请为导出照片另选文件名，原图保持只读。")
            return false
        }
        isBusy = true
        defer { isBusy = false }
        errorMessage = nil

        let clampedQuality = quality.isFinite ? min(1.0, max(0.1, quality)) : 0.9
        let scoped = destination.startAccessingSecurityScopedResource()
        defer { if scoped { destination.stopAccessingSecurityScopedResource() } }
        do {
            let raster = try await ImageExporter.shared.render(snapshot)
            let encodedData: Data
            switch format {
            case .png:
                encodedData = try await ImageExporter.shared.pngData(raster)
            case .jpeg:
                let encoded = try await ImageExporter.shared.jpeg(raster, options: JPEGOptions(quality: clampedQuality))
                encodedData = encoded.data
            }

            let fm = FileManager.default
            let directory = destination.deletingLastPathComponent()
            let staging = directory.appendingPathComponent(".\(destination.lastPathComponent).\(UUID().uuidString).staging")
            defer { try? fm.removeItem(at: staging) }
            try encodedData.write(to: staging, options: [])
            if fm.fileExists(atPath: destination.path) {
                _ = try fm.replaceItemAt(destination, withItemAt: staging, backupItemName: nil, options: [])
            } else {
                try fm.moveItem(at: staging, to: destination)
            }

            lastExportURL = destination
            lastExportReceipt = PhotoExportReceipt(
                fileURL: destination,
                format: format,
                pixelWidth: raster.image.width,
                pixelHeight: raster.image.height,
                fileByteCount: encodedData.count,
                exportedAt: clock()
            )
            statusMessage = format == .png ? String(localized: "PNG 照片已导出。") : String(localized: "JPEG 照片已导出。")
            return true
        } catch {
            errorMessage = String(localized: "无法导出照片。原有文件与当前草稿未受影响，请检查保存位置权限或更改位置后重试。")
            return false
        }
    }

    func dismissExportReceipt() {
        lastExportReceipt = nil
    }

    func revealLastExportInFinder() {
        guard let url = lastExportReceipt?.fileURL, FileManager.default.fileExists(atPath: url.path) else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    // MARK: - Auto-Draft Persistence & Recovery

    /// Writes the current document to the internal auto-draft store without triggering memory registration.
    @discardableResult
    func saveDraftNow() async -> Bool {
        draftTask?.cancel()
        draftTask = nil
        guard !hasLayerPreview, let snapshot = editor.projectSnapshot() else { return false }
        let revision = editor.history.currentRevision
        let metadata = PhotoDraftMetadata(
            schemaVersion: PhotoDraftMetadata.currentSchemaVersion,
            projectID: ProjectID(rawValue: snapshot.manifest.documentID),
            projectURLPath: currentProjectReference?.fileURL.path,
            sourceImageURLPath: editor.sourceImageURL?.path,
            displayName: documentTitle,
            initialFingerprintHex: initialSourceFingerprint?.hex,
            lastSavedFingerprintHex: lastSavedFingerprint?.hex,
            hasSavedSubstantiveEdit: hasSavedSubstantiveEdit,
            updatedAt: clock()
        )
        do {
            try await draftStore.save(snapshot: snapshot, metadata: metadata)
            lastDraftRevision = revision
            return true
        } catch {
            return false
        }
    }

    /// Flushes any pending auto-draft before app termination.
    func flushDraftBeforeQuit() async {
        cancelCollage()
        cancelPrintTemplate()
        cancelBackgroundTool()
        guard needsDraftFlush else { return }
        _ = await saveDraftNow()
    }

    /// Restores the latest valid auto-saved draft once after launch without notifying memories.
    @discardableResult
    func restoreLatestValidDraftIfNeeded() async -> Bool {
        guard !attemptedInitialRestore else { return false }
        attemptedInitialRestore = true
        guard !hasDocument else { return false }
        return await restoreLatestValidDraft()
    }

    /// Restores the latest valid auto-saved draft from disk without notifying memories.
    @discardableResult
    func restoreLatestValidDraft() async -> Bool {
        guard !isBusy else { return false }
        isBusy = true
        defer { isBusy = false }
        guard let draft = await draftStore.loadLatestValid() else { return false }
        let linkedURL = draft.metadata.projectURLPath.map { URL(fileURLWithPath: $0, isDirectory: true) }
        cancelCollage()
        cancelPrintTemplate()
        cancelBackgroundTool()
        finishPaintTool()
        cancelTextTool()
        cancelStickerTool()
        editor.cancelFilter()
        editor.cancelHueSaturation()
        if let linkedURL {
            editor.installProject(draft.snapshot, from: linkedURL)
            currentProjectReference = PhotoProjectReference(projectID: draft.metadata.projectID, fileURL: linkedURL)
        } else {
            editor.clearProject()
            let manifest = draft.snapshot.manifest
            editor.document = CanvasDocument(
                id: manifest.documentID,
                width: manifest.width,
                height: manifest.height,
                layers: draft.snapshot.documentLayers,
                resolution: manifest.resolution ?? 72,
                guides: manifest.guides ?? []
            )
            editor.activeLayerID = manifest.activeLayerID
            editor.history.reset()
            if let document = editor.document {
                editor.viewport.fit(documentSize: document.size)
            }
            currentProjectReference = nil
        }
        editor.sourceImageURL = draft.metadata.sourceImageURLPath.map { URL(fileURLWithPath: $0) }
        editor.selectTool(.hand)

        documentTitle = draft.metadata.displayName
        initialSourceFingerprint = draft.metadata.initialFingerprintHex.map(PhotoContentFingerprint.init(hex:))
        lastSavedFingerprint = draft.metadata.lastSavedFingerprintHex.map(PhotoContentFingerprint.init(hex:))
        hasSavedSubstantiveEdit = draft.metadata.hasSavedSubstantiveEdit
        lastDraftRevision = editor.history.currentRevision
        restoredFromDraft = true
        statusMessage = String(localized: "已恢复上次有效草稿。")
        return true
    }

    private func scheduleDraftSave() {
        draftTask?.cancel()
        draftTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            guard let self, !Task.isCancelled else { return }
            _ = await self.saveDraftNow()
        }
    }
}
