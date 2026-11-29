import AppKit
import CoreGraphics
import Foundation
import SwiftUI
import TemplateKit
import UniformTypeIdentifiers

struct PhotoEditorView: View {
    let session: PhotoEditingSession
    @State private var dropTargeted = false
    @State private var customRatioInput = "4:5"
    @State private var showsExportSheet = false
    @State private var exportOptions = PhotoExportOptions()
    @State private var pendingExportOptions: PhotoExportOptions?

    private let aspectGridColumns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 3)
    private let orientationGridColumns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 2)

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            if session.hasDocument {
                HStack(spacing: 0) {
                    PhotoCanvasView(session: session)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .allowsHitTesting(!session.isEditingBackground && !session.isEditingPrintTemplate && !session.isEditingCollage)
                        .accessibilityLabel("照片画布")
                        .accessibilityIdentifier("photo-editor-canvas")
                    Divider()
                    VStack(spacing: 0) {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("修图工具")
                                    .font(.headline)
                                    .accessibilityAddTraits(.isHeader)
                                if session.isAdjustingBeauty {
                                    beautyPanel
                                } else if session.isAdjustingColor {
                                    adjustmentPanel
                                } else if session.isEditingText {
                                    textPanel
                                } else if session.isEditingSticker {
                                    stickerPanel
                                } else if session.isPainting {
                                    paintPanel
                                } else if session.isEditingBackground {
                                    backgroundPanel
                                } else if session.isEditingPrintTemplate {
                                    printTemplatePanel
                                } else if session.isEditingCollage {
                                    collagePanel
                                } else {
                                    toolPanel
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                        }
                        if !session.isAdjustingColor && !session.isEditingText && !session.isEditingSticker && !session.isEditingBackground
                            && !session.isEditingPrintTemplate && !session.isEditingCollage && !session.isCropping {
                            Divider()
                            historyBar
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                        }
                    }
                    .frame(width: 248)
                    .background(.background)
                    .disabled(session.isBusy)
                }
                Divider()
                if let receipt = session.lastExportReceipt {
                    exportResultBar(for: receipt)
                    Divider()
                }
                footer
            } else if session.isBusy {
                ProgressView("正在打开照片…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                emptyState
            }
        }
        .frame(minWidth: 740, minHeight: 480)
        .sheet(isPresented: $showsExportSheet, onDismiss: {
            if let chosen = pendingExportOptions {
                pendingExportOptions = nil
                exportPhoto(chosen)
            }
        }) {
            PhotoExportSheet(
                pixelWidth: session.pixelWidth,
                pixelHeight: session.pixelHeight,
                options: $exportOptions,
                onCancel: {
                    pendingExportOptions = nil
                    showsExportSheet = false
                },
                onConfirm: { chosen in
                    pendingExportOptions = chosen
                    showsExportSheet = false
                }
            )
        }
        .onChange(of: session.paintRevision) { previous, current in
            if previous != nil && current != nil {
                session.noteCanvasStrokeCommitted()
            }
        }
        .onDisappear {
            Task { _ = await session.saveDraftNow() }
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text("修图")
                .font(.title2.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("photo-editor-title")
            if session.hasDocument {
                Text(verbatim: session.documentTitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .accessibilityIdentifier("photo-editor-document-title")
            }
            if session.restoredFromDraft {
                Text("已恢复草稿")
                    .font(.caption)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.accentColor.opacity(0.16), in: Capsule())
                    .accessibilityIdentifier("photo-editor-draft-badge")
            }
            Spacer(minLength: 8)
            Button("选取照片…", action: choosePhoto)
                .disabled(session.isBusy)
                .accessibilityIdentifier("photo-editor-select")
            Button("打开工程…", action: chooseProjectToOpen)
                .disabled(session.isBusy)
                .accessibilityIdentifier("photo-editor-open")
            Button("保存工程", action: saveProject)
                .buttonStyle(.borderedProminent)
                .disabled(!session.canSave)
                .accessibilityIdentifier("photo-editor-save")
            Button("另存工程…", action: saveProjectAs)
                .disabled(!session.canSave)
                .accessibilityIdentifier("photo-editor-save-as")
            Button("导出照片…") {
                showsExportSheet = true
            }
            .disabled(!session.canSave)
            .accessibilityIdentifier("photo-editor-export")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private var emptyState: some View {
        ZStack {
            ContentUnavailableView {
                Label("选一张照片开始修图", systemImage: "photo.badge.plus")
            } description: {
                Text("支持 JPEG、PNG 和 HEIC，也可打开已保存的照片工程继续编辑。")
            } actions: {
                HStack(spacing: 10) {
                    Button("选取照片…", action: choosePhoto)
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("photo-editor-empty-select")
                    Button("打开工程…", action: chooseProjectToOpen)
                        .accessibilityIdentifier("photo-editor-empty-open")
                }
            }
            .overlay {
                if dropTargeted {
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                        .padding(16)
                        .allowsHitTesting(false)
                }
            }
            .overlay {
                FinderDropTarget(acceptsDrops: !session.isBusy, isTargeted: $dropTargeted) { urls in
                    Task { _ = await session.openDroppedURLs(urls) }
                    return true
                }
                .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var toolPanel: some View {
        Group {
            Text("裁剪与方向")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            LazyVGrid(columns: aspectGridColumns, spacing: 6) {
                ForEach(PhotoCropAspect.allCases) { aspect in
                    let isSelected = session.isCropping && session.activeCropAspect == aspect
                    Button {
                        session.beginCrop(aspect)
                    } label: {
                        Text(verbatim: aspect.displayTitle)
                            .font(.caption.weight(isSelected ? .semibold : .regular))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                            .background(
                                isSelected ? Color.accentColor.opacity(0.2) : Color(nsColor: .controlBackgroundColor),
                                in: RoundedRectangle(cornerRadius: 6)
                            )
                            .overlay {
                                RoundedRectangle(cornerRadius: 6)
                                    .strokeBorder(isSelected ? Color.accentColor : Color.secondary.opacity(0.25), lineWidth: 1)
                            }
                    }
                    .buttonStyle(.plain)
                    .disabled(!session.canCrop)
                    .accessibilityLabel(Text(verbatim: aspect.accessibilityTitle))
                    .accessibilityIdentifier(aspect.accessibilityID)
                }
            }
            if session.isCropping {
                Text("裁剪区域 \(session.cropPixelWidth) × \(session.cropPixelHeight) 像素")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("photo-editor-crop-size")
                HStack(spacing: 6) {
                    TextField("如 4:5", text: $customRatioInput)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit { _ = session.applyCustomCropRatio(customRatioInput) }
                        .accessibilityLabel("自定义裁剪比例")
                        .accessibilityIdentifier("photo-editor-crop-custom-input")
                    Button("设为比例") {
                        _ = session.applyCustomCropRatio(customRatioInput)
                    }
                    .disabled(!session.canCrop)
                    .accessibilityIdentifier("photo-editor-crop-custom-apply")
                }
                Text("拖动裁剪框调整范围，确认后生效。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    Button("重置", action: session.resetCropRect)
                        .accessibilityIdentifier("photo-editor-crop-reset")
                    Button("取消裁剪", action: session.cancelCrop)
                        .keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("photo-editor-cancel-crop")
                }
                Button("应用裁剪") { Task { await session.commitCrop() } }
                    .buttonStyle(.borderedProminent)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("photo-editor-apply-crop")
            } else {
                LazyVGrid(columns: orientationGridColumns, spacing: 5) {
                    Button {
                        session.rotateCounterclockwise()
                    } label: {
                        Label("左旋 90°", systemImage: "rotate.left")
                            .frame(maxWidth: .infinity)
                    }
                    .controlSize(.small)
                    .keyboardShortcut("[", modifiers: .command)
                    .disabled(!session.canEdit)
                    .accessibilityLabel("向左旋转 90°")
                    .accessibilityIdentifier("photo-editor-rotate-left")

                    Button {
                        session.rotateClockwise()
                    } label: {
                        Label("右旋 90°", systemImage: "rotate.right")
                            .frame(maxWidth: .infinity)
                    }
                    .controlSize(.small)
                    .keyboardShortcut("]", modifiers: .command)
                    .disabled(!session.canEdit)
                    .accessibilityLabel("向右旋转 90°")
                    .accessibilityIdentifier("photo-editor-rotate")

                    Button {
                        session.flipHorizontal()
                    } label: {
                        Label("水平翻转", systemImage: "arrow.left.and.right.righttriangle.left.righttriangle.right")
                            .frame(maxWidth: .infinity)
                    }
                    .controlSize(.small)
                    .disabled(!session.canEdit)
                    .accessibilityIdentifier("photo-editor-flip-h")

                    Button {
                        session.flipVertical()
                    } label: {
                        Label("垂直翻转", systemImage: "arrow.up.and.down.righttriangle.up.righttriangle.down")
                            .frame(maxWidth: .infinity)
                    }
                    .controlSize(.small)
                    .disabled(!session.canEdit)
                    .accessibilityIdentifier("photo-editor-flip-v")
                }
                Divider()
                Text("基础调色与滤镜")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: orientationGridColumns, spacing: 5) {
                    Button {
                        session.beginBasicAdjustments()
                    } label: {
                        Label("基础调色…", systemImage: "slider.horizontal.3")
                            .frame(maxWidth: .infinity)
                    }
                    .controlSize(.small)
                    .disabled(!session.canAdjustColors)
                    .accessibilityLabel("基础调色（8 项）")
                    .accessibilityIdentifier("photo-editor-basic-adjust")

                    Button {
                        session.beginFilterPresets()
                    } label: {
                        Label("滤镜预设…", systemImage: "camera.filters")
                            .frame(maxWidth: .infinity)
                    }
                    .controlSize(.small)
                    .disabled(!session.canAdjustColors)
                    .accessibilityLabel("滤镜预设（12 套）")
                    .accessibilityIdentifier("photo-editor-filter-presets")

                    Button("曝光…", action: session.beginExposureAdjustment)
                        .controlSize(.small)
                        .frame(maxWidth: .infinity)
                        .disabled(!session.canAdjustColors)
                        .accessibilityIdentifier("photo-editor-exposure")

                    Button("饱和度…", action: session.beginSaturationAdjustment)
                        .controlSize(.small)
                        .frame(maxWidth: .infinity)
                        .disabled(!session.canAdjustColors)
                        .accessibilityIdentifier("photo-editor-saturation")
                }
                LazyVGrid(columns: orientationGridColumns, spacing: 5) {
                    Button {
                        Task { await session.beginBackgroundTool() }
                    } label: {
                        Label("抠图换背景…", systemImage: "person.crop.rectangle")
                            .frame(maxWidth: .infinity)
                    }
                    .disabled(!session.canStartBackground)
                    .accessibilityIdentifier("photo-editor-background-tool")
                    Button {
                        Task { await session.beginBeautyTool() }
                    } label: {
                        Label("人像美颜…", systemImage: "face.smiling")
                            .frame(maxWidth: .infinity)
                    }
                    .disabled(!session.canStartBeauty)
                    .accessibilityIdentifier("photo-editor-beauty-tool")
                }
                .controlSize(.small)
                Divider()
                Text("文字与装饰")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: orientationGridColumns, spacing: 5) {
                    Button {
                        session.beginNewTextLayer()
                    } label: {
                        Label("添加文字…", systemImage: "textformat")
                            .frame(maxWidth: .infinity)
                    }
                    .controlSize(.small)
                    .disabled(!session.canStartText)
                    .accessibilityIdentifier("photo-editor-text-tool")

                    Button {
                        session.beginNewStickerLayer()
                    } label: {
                        Label("贴纸包…", systemImage: "sparkles")
                            .frame(maxWidth: .infinity)
                    }
                    .controlSize(.small)
                    .disabled(!session.canStartSticker)
                    .accessibilityLabel("生日贴纸包")
                    .accessibilityIdentifier("photo-editor-sticker-tool")

                    Button {
                        session.beginPaintTool(mode: .doodle)
                    } label: {
                        Label("涂鸦画笔…", systemImage: "paintbrush.pointed")
                            .frame(maxWidth: .infinity)
                    }
                    .controlSize(.small)
                    .disabled(!session.canStartPaint)
                    .accessibilityIdentifier("photo-editor-doodle-tool")

                    Button {
                        session.beginPaintTool(mode: .mosaic)
                    } label: {
                        Label("马赛克…", systemImage: "checkerboard.rectangle")
                            .frame(maxWidth: .infinity)
                    }
                    .controlSize(.small)
                    .disabled(!session.canStartPaint)
                    .accessibilityIdentifier("photo-editor-mosaic-tool")
                }
                LazyVGrid(columns: orientationGridColumns, spacing: 5) {
                    Button {
                        Task { await session.beginPrintTemplate() }
                    } label: {
                        Label("海报与贺卡…", systemImage: "rectangle.on.rectangle.angled")
                            .frame(maxWidth: .infinity)
                    }
                    .disabled(!session.canStartPrintTemplate)
                    .accessibilityIdentifier("photo-editor-print-tool")
                    Button {
                        Task { await session.beginCollage() }
                    } label: {
                        Label("照片拼图…", systemImage: "square.grid.2x2")
                            .frame(maxWidth: .infinity)
                    }
                    .disabled(!session.canStartCollage)
                    .accessibilityIdentifier("photo-editor-collage-tool")
                }
                .controlSize(.small)
                if !session.textLayers.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(session.textLayers.enumerated()), id: \.element.id) { index, item in
                            HStack(spacing: 6) {
                                Text(verbatim: item.content)
                                    .font(.caption)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                Spacer(minLength: 4)
                                Button("编辑") {
                                    session.beginEditingTextLayer(id: item.id)
                                }
                                .controlSize(.small)
                                .disabled(!session.canStartText)
                                .accessibilityIdentifier("photo-editor-edit-text-\(index)")
                                Button {
                                    session.deleteTextLayer(id: item.id)
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .controlSize(.small)
                                .buttonStyle(.borderless)
                                .disabled(!session.canStartText)
                                .accessibilityLabel("删除文字图层")
                                .accessibilityIdentifier("photo-editor-delete-text-\(index)")
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                        }
                    }
                }
                if !session.stickerLayers.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(session.stickerLayers.enumerated()), id: \.element.id) { index, item in
                            HStack(spacing: 6) {
                                Text(verbatim: item.name)
                                    .font(.caption)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                Spacer(minLength: 4)
                                Button("调整") {
                                    session.beginEditingStickerLayer(id: item.id)
                                }
                                .controlSize(.small)
                                .disabled(!session.canStartSticker)
                                .accessibilityIdentifier("photo-editor-edit-sticker-\(index)")
                                Button {
                                    session.deleteStickerLayer(id: item.id)
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .controlSize(.small)
                                .buttonStyle(.borderless)
                                .disabled(!session.canStartSticker)
                                .accessibilityLabel("删除贴纸图层")
                                .accessibilityIdentifier("photo-editor-delete-sticker-\(index)")
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                        }
                    }
                }
            }
        }
    }

    private var historyBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("编辑历史")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            HStack(spacing: 8) {
                Button("撤销", systemImage: "arrow.uturn.backward", action: session.undo)
                    .disabled(!session.canUndo)
                    .accessibilityIdentifier("photo-editor-undo")
                Button("重做", systemImage: "arrow.uturn.forward", action: session.redo)
                    .disabled(!session.canRedo)
                    .accessibilityIdentifier("photo-editor-redo")
            }
            Text("可撤销 \(session.undoCount) 步 · 可重做 \(session.redoCount) 步")
                .font(.caption)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .accessibilityIdentifier("photo-editor-history-count")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var adjustmentPanel: some View {
        VStack(alignment: .leading, spacing: 7) {
            if session.isAdjustingBasic {
                HStack(spacing: 6) {
                    Toggle("对比原图", isOn: Binding(
                        get: { session.isComparingOriginal },
                        set: { session.setComparingOriginal($0) }
                    ))
                    .toggleStyle(.button)
                    .accessibilityIdentifier("photo-editor-compare-original")
                    Spacer(minLength: 4)
                    Button("全部重置", action: session.resetAllBasicAdjustments)
                        .disabled(session.basicAdjustments.isIdentity)
                        .accessibilityIdentifier("photo-editor-reset-all-adjustments")
                }
                basicAdjustmentSlider(title: "亮度", id: "brightness", keyPath: \.brightness, range: -100...100, step: 1, decimals: 0)
                basicAdjustmentSlider(title: "对比度", id: "contrast", keyPath: \.contrast, range: -100...100, step: 1, decimals: 0)
                basicAdjustmentSlider(title: "饱和度", id: "saturation", keyPath: \.saturation, range: -100...100, step: 1, decimals: 0)
                basicAdjustmentSlider(title: "曝光", id: "exposure", keyPath: \.exposure, range: -2...2, step: 0.1, decimals: 1)
                basicAdjustmentSlider(title: "色温", id: "temperature", keyPath: \.temperature, range: -100...100, step: 1, decimals: 0)
                basicAdjustmentSlider(title: "高光", id: "highlights", keyPath: \.highlights, range: -100...100, step: 1, decimals: 0)
                basicAdjustmentSlider(title: "阴影", id: "shadows", keyPath: \.shadows, range: -100...100, step: 1, decimals: 0)
                basicAdjustmentSlider(title: "锐化", id: "sharpen", keyPath: \.sharpen, range: 0...100, step: 1, decimals: 0)
                basicAdjustmentSlider(title: "暗角", id: "vignette", keyPath: \.vignette, range: 0...100, step: 1, decimals: 0)
            } else if session.isAdjustingFilter {
                filterPresetPanel
            } else if session.isAdjustingExposure {
                Slider(
                    value: Binding(get: { session.exposureValue }, set: { session.updateExposure($0) }),
                    in: -2...2,
                    step: 0.1
                ) {
                    Text("曝光")
                }
                .accessibilityIdentifier("photo-editor-exposure-slider")
                Text("曝光 \(session.exposureValue.formatted(.number.precision(.fractionLength(1))))")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            } else if session.isAdjustingSaturation {
                Slider(
                    value: Binding(get: { session.saturationValue }, set: { session.updateSaturation($0) }),
                    in: -100...100,
                    step: 1
                ) {
                    Text("饱和度")
                }
                .accessibilityIdentifier("photo-editor-saturation-slider")
                Text("饱和度 \(session.saturationValue.formatted(.number.precision(.fractionLength(0))))")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            Divider()
            HStack(spacing: 8) {
                Button("取消", action: session.cancelActiveAdjustment)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("photo-editor-cancel-adjustment")
                Button(session.isAdjustingFilter ? "应用滤镜" : "应用调色") { Task { await session.commitActiveAdjustment() } }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("photo-editor-apply-adjustment")
            }
        }
    }

    private var filterPresetPanel: some View {
        let current = session.lutFilterSettings
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Toggle("对比原图", isOn: Binding(
                    get: { session.isComparingOriginal },
                    set: { session.setComparingOriginal($0) }
                ))
                .toggleStyle(.button)
                .disabled(current.isIdentity)
                .accessibilityIdentifier("photo-editor-compare-original")
                Spacer(minLength: 4)
                Button("原图") {
                    session.selectFilterPreset(nil)
                }
                .disabled(current.preset == nil)
                .accessibilityIdentifier("photo-editor-filter-original")
            }

            LazyVGrid(columns: orientationGridColumns, spacing: 6) {
                ForEach(PhotoFilterPreset.allCases) { preset in
                    let isSelected = current.preset == preset
                    let rgb = preset.swatchRGB
                    Button {
                        session.selectFilterPreset(preset)
                    } label: {
                        HStack(spacing: 5) {
                            Circle()
                                .fill(Color(.sRGB, red: rgb.red, green: rgb.green, blue: rgb.blue))
                                .frame(width: 9, height: 9)
                                .overlay {
                                    Circle().strokeBorder(.primary.opacity(0.2), lineWidth: 0.5)
                                }
                            Text(verbatim: preset.displayName)
                                .font(.caption.weight(isSelected ? .semibold : .regular))
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            isSelected ? Color.accentColor.opacity(0.2) : Color(nsColor: .controlBackgroundColor),
                            in: RoundedRectangle(cornerRadius: 6)
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: 6)
                                .strokeBorder(isSelected ? Color.accentColor : Color.secondary.opacity(0.25), lineWidth: 1)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: preset.displayName))
                    .accessibilityIdentifier(preset.accessibilityID)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("滤镜强度")
                        .font(.caption.weight(.medium))
                    Spacer()
                    Text("\(current.intensityPercentage)%")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("photo-editor-filter-intensity-value")
                }
                Slider(
                    value: Binding(
                        get: { session.lutFilterSettings.intensity },
                        set: { session.updateFilterIntensity($0) }
                    ),
                    in: 0...1,
                    step: 0.05
                ) {
                    Text("滤镜强度")
                }
                .labelsHidden()
                .controlSize(.small)
                .disabled(current.preset == nil)
                .accessibilityLabel("滤镜强度")
                .accessibilityIdentifier("photo-editor-filter-intensity")
            }
        }
    }

    private var textPanel: some View {
        let config = session.textConfiguration
        return VStack(alignment: .leading, spacing: 7) {
            Text(session.isEditingExistingText ? "编辑文字图层" : "添加中文文字")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            TextField(
                "输入文字内容",
                text: Binding(
                    get: { session.textConfiguration.content },
                    set: { value in session.updateTextConfiguration { $0.content = value } }
                )
            )
            .textFieldStyle(.roundedBorder)
            .accessibilityLabel("文字内容")
            .accessibilityIdentifier("photo-editor-text-input")

            LazyVGrid(columns: aspectGridColumns, spacing: 5) {
                ForEach(PhotoTextFont.allCases) { font in
                    let isSelected = config.font == font
                    Button {
                        session.updateTextConfiguration { $0.font = font }
                    } label: {
                        Text(verbatim: font.displayName)
                            .font(.caption.weight(isSelected ? .semibold : .regular))
                            .lineLimit(1)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                            .background(
                                isSelected ? Color.accentColor.opacity(0.2) : Color(nsColor: .controlBackgroundColor),
                                in: RoundedRectangle(cornerRadius: 6)
                            )
                            .overlay {
                                RoundedRectangle(cornerRadius: 6)
                                    .strokeBorder(isSelected ? Color.accentColor : Color.secondary.opacity(0.25), lineWidth: 1)
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: font.displayName))
                    .accessibilityIdentifier(font.accessibilityID)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("字号")
                        .font(.caption.weight(.medium))
                    Spacer()
                    Text("\(Int(config.fontSize.rounded())) pt")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("photo-editor-text-size-value")
                }
                Slider(
                    value: Binding(
                        get: { session.textConfiguration.fontSize },
                        set: { value in session.updateTextConfiguration { $0.fontSize = value } }
                    ),
                    in: PhotoTextConfiguration.fontSizeRange,
                    step: 2
                ) {
                    Text("字号")
                }
                .labelsHidden()
                .controlSize(.small)
                .accessibilityLabel("字号")
                .accessibilityIdentifier("photo-editor-text-size")
            }

            HStack(spacing: 5) {
                ForEach(PhotoTextSwatch.palette) { swatch in
                    let selected = swatch.matches(red: config.red, green: config.green, blue: config.blue)
                    Button {
                        session.updateTextConfiguration {
                            $0.red = swatch.red
                            $0.green = swatch.green
                            $0.blue = swatch.blue
                        }
                    } label: {
                        Circle()
                            .fill(Color(.sRGB, red: swatch.red, green: swatch.green, blue: swatch.blue))
                            .frame(width: 21, height: 21)
                            .overlay {
                                Circle()
                                    .strokeBorder(selected ? Color.accentColor : Color.secondary.opacity(0.45), lineWidth: selected ? 2.5 : 1)
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: swatch.displayName))
                    .accessibilityIdentifier("photo-editor-text-color-\(swatch.id)")
                }
            }

            HStack(spacing: 6) {
                Text("对齐")
                    .font(.caption.weight(.medium))
                Spacer(minLength: 4)
                ForEach(PhotoTextAlignment.allCases) { align in
                    let selected = config.alignment == align
                    Button {
                        session.updateTextConfiguration { $0.alignment = align }
                    } label: {
                        Text(verbatim: align.shortTitle)
                            .font(.caption.weight(selected ? .semibold : .regular))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3)
                            .background(
                                selected ? Color.accentColor.opacity(0.2) : Color(nsColor: .controlBackgroundColor),
                                in: RoundedRectangle(cornerRadius: 5)
                            )
                            .overlay {
                                RoundedRectangle(cornerRadius: 5)
                                    .strokeBorder(selected ? Color.accentColor : Color.secondary.opacity(0.25), lineWidth: 1)
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: align.accessibilityTitle))
                    .accessibilityIdentifier(align.accessibilityID)
                }
            }

            HStack(spacing: 6) {
                Text("位置")
                    .font(.caption.weight(.medium))
                Spacer(minLength: 4)
                ForEach(PhotoTextAnchor.allCases) { anchor in
                    Button(anchor.displayName) {
                        session.placeActiveText(at: anchor)
                    }
                    .controlSize(.small)
                    .accessibilityIdentifier(anchor.accessibilityID)
                }
            }

            Toggle(
                "文字描边",
                isOn: Binding(
                    get: { session.textConfiguration.strokeEnabled },
                    set: { enabled in session.updateTextConfiguration { $0.strokeEnabled = enabled } }
                )
            )
            .font(.caption.weight(.medium))
            .accessibilityIdentifier("photo-editor-text-stroke-toggle")

            if config.strokeEnabled {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("描边粗细")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(Int(config.strokeWidth.rounded())) px")
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("photo-editor-text-stroke-width-value")
                    }
                    Slider(
                        value: Binding(
                            get: { session.textConfiguration.strokeWidth },
                            set: { value in session.updateTextConfiguration { $0.strokeWidth = value } }
                        ),
                        in: PhotoTextConfiguration.strokeWidthRange,
                        step: 1
                    ) {
                        Text("描边粗细")
                    }
                    .labelsHidden()
                    .controlSize(.small)
                    .accessibilityLabel("描边粗细")
                    .accessibilityIdentifier("photo-editor-text-stroke-width")

                    HStack(spacing: 8) {
                        ForEach(PhotoTextSwatch.strokePalette) { swatch in
                            let selected = swatch.matches(red: config.strokeRed, green: config.strokeGreen, blue: config.strokeBlue)
                            Button {
                                session.updateTextConfiguration {
                                    $0.strokeRed = swatch.red
                                    $0.strokeGreen = swatch.green
                                    $0.strokeBlue = swatch.blue
                                }
                            } label: {
                                Circle()
                                    .fill(Color(.sRGB, red: swatch.red, green: swatch.green, blue: swatch.blue))
                                    .frame(width: 18, height: 18)
                                    .overlay {
                                        Circle()
                                            .strokeBorder(selected ? Color.accentColor : Color.secondary.opacity(0.45), lineWidth: selected ? 2 : 1)
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text("描边\(swatch.displayName)"))
                            .accessibilityIdentifier("photo-editor-text-stroke-color-\(swatch.id)")
                        }
                    }
                }
            }

            Toggle(
                "文字阴影",
                isOn: Binding(
                    get: { session.textConfiguration.shadowEnabled },
                    set: { enabled in session.updateTextConfiguration { $0.shadowEnabled = enabled } }
                )
            )
            .font(.caption.weight(.medium))
            .accessibilityIdentifier("photo-editor-text-shadow-toggle")

            if config.shadowEnabled {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("阴影模糊")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(Int(config.shadowBlur.rounded())) px")
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    Slider(
                        value: Binding(
                            get: { session.textConfiguration.shadowBlur },
                            set: { value in session.updateTextConfiguration { $0.shadowBlur = value } }
                        ),
                        in: PhotoTextConfiguration.shadowBlurRange,
                        step: 1
                    ) {
                        Text("阴影模糊")
                    }
                    .labelsHidden()
                    .controlSize(.small)
                    .accessibilityLabel("阴影模糊")
                    .accessibilityIdentifier("photo-editor-text-shadow-blur")

                    HStack {
                        Text("阴影偏移")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(Int(config.shadowDistance.rounded())) px")
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    Slider(
                        value: Binding(
                            get: { session.textConfiguration.shadowDistance },
                            set: { value in session.updateTextConfiguration { $0.shadowDistance = value } }
                        ),
                        in: PhotoTextConfiguration.shadowDistanceRange,
                        step: 1
                    ) {
                        Text("阴影偏移")
                    }
                    .labelsHidden()
                    .controlSize(.small)
                    .accessibilityLabel("阴影偏移")
                    .accessibilityIdentifier("photo-editor-text-shadow-distance")
                }
            }

            Divider()
            HStack(spacing: 8) {
                Button("取消", action: session.cancelTextTool)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("photo-editor-text-cancel")
                Button("应用文字", action: session.commitTextTool)
                    .buttonStyle(.borderedProminent)
                    .disabled(!config.hasVisibleContent && !session.isEditingExistingText)
                    .accessibilityIdentifier("photo-editor-text-apply")
            }
        }
    }

    private var stickerPanel: some View {
        let config = session.stickerConfiguration
        let stickerGridColumns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 4)
        return VStack(alignment: .leading, spacing: 8) {
            Text(session.isEditingExistingSticker ? "调整生日贴纸" : "生日贴纸包（12 枚）")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            LazyVGrid(columns: stickerGridColumns, spacing: 5) {
                ForEach(PhotoSticker.allCases) { sticker in
                    let isSelected = config.sticker == sticker
                    Button {
                        session.updateStickerConfiguration { $0.sticker = sticker }
                    } label: {
                        VStack(spacing: 2) {
                            if let cg = try? PhotoStickerCache.image(for: sticker) {
                                Image(decorative: cg, scale: 2.0)
                                    .resizable()
                                    .interpolation(.high)
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: 30, height: 30)
                            } else {
                                Image(systemName: "sparkles")
                                    .frame(width: 30, height: 30)
                            }
                            Text(verbatim: sticker.displayName)
                                .font(.system(size: 9))
                                .lineLimit(1)
                        }
                        .padding(.vertical, 4)
                        .frame(maxWidth: .infinity)
                        .background(
                            isSelected ? Color.accentColor.opacity(0.2) : Color(nsColor: .controlBackgroundColor),
                            in: RoundedRectangle(cornerRadius: 6)
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: 6)
                                .strokeBorder(isSelected ? Color.accentColor : Color.secondary.opacity(0.25), lineWidth: 1)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: sticker.displayName))
                    .accessibilityIdentifier(sticker.accessibilityID)
                }
            }

            HStack(spacing: 4) {
                ForEach(PhotoStickerAnchor.allCases) { anchor in
                    Button(anchor.displayName) {
                        session.placeActiveSticker(at: anchor)
                    }
                    .controlSize(.mini)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier(anchor.accessibilityID)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("贴纸大小")
                        .font(.caption.weight(.medium))
                    Spacer()
                    Text("\(config.scalePercentage)%")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("photo-editor-sticker-scale-value")
                }
                Slider(
                    value: Binding(
                        get: { session.stickerConfiguration.scale },
                        set: { value in session.updateStickerConfiguration { $0.scale = value } }
                    ),
                    in: PhotoStickerConfiguration.scaleRange,
                    step: 0.05
                ) {
                    Text("贴纸大小")
                }
                .labelsHidden()
                .controlSize(.small)
                .accessibilityLabel("贴纸大小")
                .accessibilityIdentifier("photo-editor-sticker-scale")
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("旋转角度")
                        .font(.caption.weight(.medium))
                    Spacer()
                    Text("\(config.rotationWholeDegrees)°")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("photo-editor-sticker-rotation-value")
                }
                Slider(
                    value: Binding(
                        get: { session.stickerConfiguration.rotationDegrees },
                        set: { value in session.updateStickerConfiguration { $0.rotationDegrees = value } }
                    ),
                    in: PhotoStickerConfiguration.rotationRange,
                    step: 5
                ) {
                    Text("旋转角度")
                }
                .labelsHidden()
                .controlSize(.small)
                .accessibilityLabel("旋转角度")
                .accessibilityIdentifier("photo-editor-sticker-rotation")
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("不透明度")
                        .font(.caption.weight(.medium))
                    Spacer()
                    Text("\(config.opacityPercentage)%")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("photo-editor-sticker-opacity-value")
                }
                Slider(
                    value: Binding(
                        get: { session.stickerConfiguration.opacity },
                        set: { value in session.updateStickerConfiguration { $0.opacity = value } }
                    ),
                    in: PhotoStickerConfiguration.opacityRange,
                    step: 0.05
                ) {
                    Text("不透明度")
                }
                .labelsHidden()
                .controlSize(.small)
                .accessibilityLabel("不透明度")
                .accessibilityIdentifier("photo-editor-sticker-opacity")
            }

            Divider()
            HStack(spacing: 8) {
                Button("取消", action: session.cancelStickerTool)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("photo-editor-sticker-cancel")
                Button("应用贴纸", action: session.commitStickerTool)
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("photo-editor-sticker-apply")
            }
        }
    }

    private var paintPanel: some View {
        let config = session.paintConfiguration
        return VStack(alignment: .leading, spacing: 10) {
            Text("涂鸦与马赛克")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            LazyVGrid(columns: orientationGridColumns, spacing: 6) {
                ForEach(PhotoPaintMode.allCases) { mode in
                    let isSelected = config.mode == mode
                    Button {
                        session.setPaintMode(mode)
                    } label: {
                        Text(verbatim: mode.displayName)
                            .font(.caption.weight(isSelected ? .semibold : .regular))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(
                                isSelected ? Color.accentColor.opacity(0.2) : Color(nsColor: .controlBackgroundColor),
                                in: RoundedRectangle(cornerRadius: 6)
                            )
                            .overlay {
                                RoundedRectangle(cornerRadius: 6)
                                    .strokeBorder(isSelected ? Color.accentColor : Color.secondary.opacity(0.25), lineWidth: 1)
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: mode.displayName))
                    .accessibilityIdentifier(mode.accessibilityID)
                }
            }

            Text("在左侧照片画布上按住拖动涂抹，每笔独立支持撤销。")
                .font(.caption)
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("笔刷粗细")
                        .font(.caption.weight(.medium))
                    Spacer()
                    Text("\(config.brushSizePixels) px")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("photo-editor-paint-size-value")
                }
                Slider(
                    value: Binding(
                        get: { session.paintConfiguration.brushSize },
                        set: { value in session.updatePaintConfiguration { $0.brushSize = value } }
                    ),
                    in: PhotoPaintConfiguration.brushSizeRange,
                    step: 2
                ) {
                    Text("笔刷粗细")
                }
                .labelsHidden()
                .controlSize(.small)
                .accessibilityLabel("笔刷粗细")
                .accessibilityIdentifier("photo-editor-paint-size")
            }

            if config.mode == .doodle {
                Text("画笔颜色")
                    .font(.caption.weight(.medium))
                HStack(spacing: 5) {
                    ForEach(PhotoTextSwatch.palette) { swatch in
                        let selected = swatch.matches(red: config.red, green: config.green, blue: config.blue)
                        Button {
                            session.updatePaintConfiguration {
                                $0.red = swatch.red
                                $0.green = swatch.green
                                $0.blue = swatch.blue
                                $0.erasesPixels = false
                            }
                        } label: {
                            Circle()
                                .fill(Color(.sRGB, red: swatch.red, green: swatch.green, blue: swatch.blue))
                                .frame(width: 21, height: 21)
                                .overlay {
                                    Circle()
                                        .strokeBorder(selected ? Color.accentColor : Color.secondary.opacity(0.45), lineWidth: selected ? 2.5 : 1)
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(verbatim: swatch.displayName))
                        .accessibilityIdentifier("photo-editor-paint-color-\(swatch.id)")
                    }
                }

                Toggle("橡皮擦（擦除照片像素）", isOn: Binding(
                    get: { session.paintConfiguration.erasesPixels },
                    set: { value in session.updatePaintConfiguration { $0.erasesPixels = value } }
                ))
                .toggleStyle(.checkbox)
                .font(.caption)
                .accessibilityIdentifier("photo-editor-paint-eraser")

                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text("不透明度")
                            .font(.caption.weight(.medium))
                        Spacer()
                        Text("\(config.opacityPercentage)%")
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("photo-editor-paint-opacity-value")
                    }
                    Slider(
                        value: Binding(
                            get: { session.paintConfiguration.opacity },
                            set: { value in session.updatePaintConfiguration { $0.opacity = value } }
                        ),
                        in: PhotoPaintConfiguration.opacityRange,
                        step: 0.05
                    ) {
                        Text("不透明度")
                    }
                    .labelsHidden()
                    .controlSize(.small)
                    .accessibilityLabel("不透明度")
                    .accessibilityIdentifier("photo-editor-paint-opacity")
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text("笔刷硬度")
                            .font(.caption.weight(.medium))
                        Spacer()
                        Text("\(config.hardnessPercentage)%")
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("photo-editor-paint-hardness-value")
                    }
                    Slider(
                        value: Binding(
                            get: { session.paintConfiguration.hardness },
                            set: { value in session.updatePaintConfiguration { $0.hardness = value } }
                        ),
                        in: PhotoPaintConfiguration.hardnessRange,
                        step: 0.05
                    ) {
                        Text("笔刷硬度")
                    }
                    .labelsHidden()
                    .controlSize(.small)
                    .accessibilityLabel("笔刷硬度")
                    .accessibilityIdentifier("photo-editor-paint-hardness")
                }
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text("马赛克块大小")
                            .font(.caption.weight(.medium))
                        Spacer()
                        Text("\(config.mosaicBlockPixels) px")
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("photo-editor-mosaic-block-value")
                    }
                    Slider(
                        value: Binding(
                            get: { session.paintConfiguration.mosaicBlockSize },
                            set: { value in session.updatePaintConfiguration { $0.mosaicBlockSize = value } }
                        ),
                        in: PhotoPaintConfiguration.mosaicBlockRange,
                        step: 2
                    ) {
                        Text("马赛克块大小")
                    }
                    .labelsHidden()
                    .controlSize(.small)
                    .accessibilityLabel("马赛克块大小")
                    .accessibilityIdentifier("photo-editor-mosaic-block")
                }
            }

            Divider()
            Button("完成涂抹", action: session.finishPaintTool)
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("photo-editor-paint-done")
        }
    }

    private var beautyPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("人像美颜")
                .font(.subheadline.weight(.semibold))
            beautySlider("磨皮", keyPath: \.smoothing, id: "smooth")
            beautySlider("提亮", keyPath: \.brightening, id: "brighten")
            Toggle("对比原图", isOn: Binding(
                get: { session.isComparingOriginal }, set: session.setComparingOriginal
            ))
            .toggleStyle(.checkbox)
            .accessibilityIdentifier("photo-editor-beauty-compare")
            Divider()
            HStack(spacing: 8) {
                Button("取消", action: session.cancelActiveAdjustment)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("photo-editor-beauty-cancel")
                Button("重置") {
                    session.updateBeautySettings {
                        $0.smoothing = 0
                        $0.brightening = 0
                    }
                }
                .accessibilityIdentifier("photo-editor-beauty-reset")
                Button("应用美颜") {
                    Task { await session.commitActiveAdjustment() }
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("photo-editor-beauty-apply")
            }
        }
    }

    private func beautySlider(_ title: LocalizedStringKey, keyPath: WritableKeyPath<PhotoBeautySettings, Double>, id: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                Spacer()
                Text(session.beautySettings[keyPath: keyPath].formatted(.percent.precision(.fractionLength(0))))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .font(.caption)
            Slider(value: Binding(
                get: { session.beautySettings[keyPath: keyPath] },
                set: { value in session.updateBeautySettings { $0[keyPath: keyPath] = value } }
            ), in: 0...1, step: 0.05) { Text(title) }
            .controlSize(.small)
            .labelsHidden()
            .accessibilityIdentifier("photo-editor-beauty-\(id)")
        }
    }

    private var backgroundPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("抠图与背景")
                .font(.subheadline.weight(.semibold))
            if session.isAnalyzingBackground {
                ProgressView("正在识别主体…")
                    .controlSize(.small)
            } else if session.canApplyBackground || session.isLoadingBackgroundPhoto {
                LazyVGrid(columns: orientationGridColumns, spacing: 6) {
                    ForEach(PhotoBackgroundChoice.allCases.filter { $0 != .photo }) { choice in
                        Button {
                            session.previewBackground(choice)
                        } label: {
                            HStack(spacing: 5) {
                                if let color = choice.color {
                                    Circle().fill(Color(cgColor: color)).frame(width: 10, height: 10)
                                        .overlay { Circle().strokeBorder(.secondary.opacity(0.4)) }
                                } else {
                                    Image(systemName: "checkerboard.rectangle")
                                }
                                Text(verbatim: choice.title)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .tint(session.backgroundChoice == choice ? .accentColor : nil)
                        .accessibilityAddTraits(session.backgroundChoice == choice ? .isSelected : [])
                        .accessibilityIdentifier("photo-editor-background-\(choice.id)")
                    }
                }
                .disabled(session.isLoadingBackgroundPhoto)
                Button("选取背景照片…", action: chooseBackgroundPhoto)
                    .disabled(session.isLoadingBackgroundPhoto)
                    .accessibilityIdentifier("photo-editor-background-photo")
                if session.isLoadingBackgroundPhoto {
                    ProgressView("正在读取背景照片…")
                        .controlSize(.small)
                } else if session.backgroundChoice == .photo {
                    Text("照片背景")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            if let message = session.errorMessage {
                Text(verbatim: message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("photo-editor-background-error")
            }
            Divider()
            HStack(spacing: 8) {
                Button("取消", action: session.cancelBackgroundTool)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("photo-editor-background-cancel")
                Button("应用背景", action: session.commitBackgroundTool)
                    .buttonStyle(.borderedProminent)
                    .disabled(!session.canApplyBackground)
                    .accessibilityIdentifier("photo-editor-background-apply")
            }
        }
    }

    private var printTemplatePanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("海报与贺卡")
                .font(.subheadline.weight(.semibold))
            LazyVGrid(columns: orientationGridColumns, spacing: 6) {
                ForEach(session.printTemplates) { template in
                    Button {
                        session.selectPrintTemplate(template.id)
                    } label: {
                        Text(verbatim: template.title).frame(maxWidth: .infinity)
                    }
                    .tint(session.selectedPrintTemplateID == template.id ? .accentColor : nil)
                    .accessibilityAddTraits(session.selectedPrintTemplateID == template.id ? .isSelected : [])
                    .accessibilityIdentifier("photo-editor-print-choice-\(template.id)")
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("标题").font(.caption)
                TextField("标题", text: Binding(get: { session.printHeading }, set: session.updatePrintHeading))
                    .accessibilityIdentifier("photo-editor-print-heading")
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("祝福语").font(.caption)
                TextField("祝福语", text: Binding(get: { session.printMessage }, set: session.updatePrintMessage))
                    .accessibilityIdentifier("photo-editor-print-message")
            }
            Toggle("包含生日贴纸", isOn: Binding(get: { session.printIncludesSticker }, set: session.setPrintIncludesSticker))
                .toggleStyle(.checkbox)
                .accessibilityIdentifier("photo-editor-print-sticker")
            Divider()
            HStack(spacing: 8) {
                Button("取消", action: session.cancelPrintTemplate)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("photo-editor-print-cancel")
                Button("应用模板", action: session.commitPrintTemplate)
                    .buttonStyle(.borderedProminent)
                    .disabled(!session.canApplyPrintTemplate)
                    .accessibilityIdentifier("photo-editor-print-apply")
            }
        }
    }

    private var collagePanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("照片拼图")
                .font(.subheadline.weight(.semibold))
            HStack(spacing: 6) {
                ForEach(PhotoCollageMode.allCases) { mode in
                    Button(collageModeTitle(mode)) { session.setCollageMode(mode) }
                        .tint(session.collageMode == mode ? .accentColor : nil)
                        .accessibilityAddTraits(session.collageMode == mode ? .isSelected : [])
                        .accessibilityIdentifier("photo-editor-collage-mode-\(mode.id)")
                }
            }
            Button("添加照片…", action: chooseCollagePhotos)
                .disabled(!session.canAddCollagePhotos)
                .accessibilityIdentifier("photo-editor-collage-add")
            if session.collagePhotos.count == 1 {
                Text("再添加至少一张照片以预览拼图。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Picker("照片", selection: Binding(
                get: { session.selectedCollagePhoto?.id },
                set: { if let id = $0 { session.selectCollagePhoto(id) } }
            )) {
                ForEach(Array(session.collagePhotos.enumerated()), id: \.element.id) { index, photo in
                    Text(verbatim: "\(index + 1). \(photo.name)").tag(Optional(photo.id))
                }
            }
            .accessibilityIdentifier("photo-editor-collage-photo")
            HStack(spacing: 6) {
                Button("前移") { session.moveCollagePhoto(by: -1) }.disabled(!session.canMoveCollagePhotoEarlier)
                Button("后移") { session.moveCollagePhoto(by: 1) }.disabled(!session.canMoveCollagePhotoLater)
                Button("移除", action: session.removeCollagePhoto).disabled(session.collagePhotos.count <= 1)
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("照片间距")
                    Spacer()
                    Text("\(session.collageGap) px").monospacedDigit()
                }
                .font(.caption)
                Slider(value: Binding(
                    get: { Double(session.collageGap) }, set: { session.setCollageGap(Int($0.rounded())) }
                ), in: 0...48, step: 1) { Text("照片间距") }
                    .labelsHidden()
                    .accessibilityIdentifier("photo-editor-collage-gap")
            }
            if session.collageMode == .free, session.collagePhotos.count > 1 {
                collagePositionSlider("水平位置", horizontal: true)
                collagePositionSlider("垂直位置", horizontal: false)
            }
            Divider()
            HStack(spacing: 8) {
                Button("取消", action: session.cancelCollage).keyboardShortcut(.cancelAction)
                Button("应用拼图", action: session.commitCollage)
                    .buttonStyle(.borderedProminent)
                    .disabled(!session.canApplyCollage)
                    .accessibilityIdentifier("photo-editor-collage-apply")
            }
        }
        .controlSize(.small)
    }

    private func collageModeTitle(_ mode: PhotoCollageMode) -> LocalizedStringKey {
        switch mode {
        case .grid: "九宫格"
        case .free: "自由布局"
        case .long: "长图"
        }
    }

    private func collagePositionSlider(_ label: LocalizedStringKey, horizontal: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption)
            Slider(value: Binding(
                get: {
                    guard let photo = session.selectedCollagePhoto else { return 0 }
                    return horizontal ? photo.horizontal : photo.vertical
                },
                set: { value in
                    guard let photo = session.selectedCollagePhoto else { return }
                    session.moveCollagePhoto(horizontal: horizontal ? value : photo.horizontal,
                                             vertical: horizontal ? photo.vertical : value)
                }
            ), in: -1...1, step: 0.05) { Text(label) }
                .labelsHidden()
        }
    }

    private func basicAdjustmentSlider(
        title: String,
        id: String,
        keyPath: WritableKeyPath<PhotoBasicAdjustments, Double>,
        range: ClosedRange<Double>,
        step: Double,
        decimals: Int
    ) -> some View {
        let value = session.basicAdjustments[keyPath: keyPath]
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Text(verbatim: title)
                    .font(.caption.weight(.medium))
                Spacer()
                Text(verbatim: value.formatted(.number.precision(.fractionLength(decimals))))
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("photo-editor-value-\(id)")
                if value != 0 {
                    Button {
                        session.resetBasicAdjustment(keyPath)
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.caption2)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(Text("重置\(title)"))
                    .accessibilityIdentifier("photo-editor-reset-\(id)")
                }
            }
            Slider(
                value: Binding(
                    get: { session.basicAdjustments[keyPath: keyPath] },
                    set: { next in session.updateBasicAdjustments { $0[keyPath: keyPath] = next } }
                ),
                in: range,
                step: step
            ) {
                Text(verbatim: title)
            }
            .labelsHidden()
            .controlSize(.small)
            .accessibilityLabel(Text(verbatim: title))
            .accessibilityIdentifier("photo-editor-slider-\(id)")
        }
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Text("\(session.pixelWidth) × \(session.pixelHeight) 像素")
                .monospacedDigit()
                .accessibilityIdentifier("photo-editor-pixel-size")
            if session.isBusy {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel("正在处理")
            }
            if let error = session.errorMessage {
                Text(verbatim: error)
                    .foregroundStyle(.red)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .accessibilityIdentifier("photo-editor-error")
            } else if let status = session.statusMessage {
                Text(verbatim: status)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .accessibilityIdentifier("photo-editor-status")
            }
            Spacer(minLength: 8)
            Button("缩小", systemImage: "minus.magnifyingglass", action: session.zoomOut)
                .labelStyle(.iconOnly)
                .accessibilityIdentifier("photo-editor-zoom-out")
            Text("\(session.zoomPercentage)%")
                .monospacedDigit()
                .accessibilityIdentifier("photo-editor-zoom-value")
            Button("放大", systemImage: "plus.magnifyingglass", action: session.zoomIn)
                .labelStyle(.iconOnly)
                .accessibilityIdentifier("photo-editor-zoom-in")
            Button("适合窗口", action: session.fitToWindow)
                .accessibilityIdentifier("photo-editor-fit")
            Button("平移", systemImage: "hand.raised", action: session.selectHandTool)
                .accessibilityIdentifier("photo-editor-hand")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    // MARK: - Native File Panels

    private func choosePhoto() {
        let panel = NSOpenPanel()
        panel.title = String(localized: "选取照片")
        panel.prompt = String(localized: "打开")
        panel.allowedContentTypes = PhotoEditingSession.supportedImageContentTypes
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        Task {
            guard let url = await presentSaveOrOpenPanel(panel) else { return }
            _ = await session.importPhoto(from: url)
        }
    }

    private func chooseProjectToOpen() {
        let panel = NSOpenPanel()
        panel.title = String(localized: "打开照片工程")
        panel.prompt = String(localized: "打开")
        panel.allowedContentTypes = [PhotoEditingSession.projectContentType]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.treatsFilePackagesAsDirectories = false
        Task {
            guard let url = await presentSaveOrOpenPanel(panel) else { return }
            _ = await session.openProject(at: url)
        }
    }

    private func chooseBackgroundPhoto() {
        guard session.canApplyBackground else { return }
        let panel = NSOpenPanel()
        panel.title = String(localized: "选取背景照片")
        panel.prompt = String(localized: "打开")
        panel.allowedContentTypes = PhotoEditingSession.supportedImageContentTypes
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        Task {
            guard let url = await presentSaveOrOpenPanel(panel) else { return }
            _ = await session.previewBackgroundPhoto(from: url)
        }
    }

    private func chooseCollagePhotos() {
        guard session.canAddCollagePhotos else { return }
        let panel = NSOpenPanel()
        panel.title = String(localized: "添加拼图照片")
        panel.prompt = String(localized: "添加")
        panel.allowedContentTypes = PhotoEditingSession.supportedImageContentTypes
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        Task {
            guard await presentSaveOrOpenPanel(panel) != nil else { return }
            await session.addCollagePhotos(from: panel.urls)
        }
    }

    private func saveProject() {
        if session.currentProjectReference != nil {
            Task { _ = await session.saveProject(asNew: false) }
            return
        }
        presentSaveProjectPanel(asNew: false)
    }

    private func saveProjectAs() {
        presentSaveProjectPanel(asNew: true)
    }

    private func presentSaveProjectPanel(asNew: Bool) {
        let panel = NSSavePanel()
        panel.title = asNew ? String(localized: "另存照片工程") : String(localized: "保存照片工程")
        panel.prompt = String(localized: "保存")
        panel.allowedContentTypes = [PhotoEditingSession.projectContentType]
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.nameFieldStringValue = session.suggestedProjectFilename
        if let directory = session.suggestedProjectDirectory {
            panel.directoryURL = directory
        }
        Task {
            guard let url = await presentSaveOrOpenPanel(panel) else { return }
            _ = await session.saveProject(to: url, asNew: asNew)
        }
    }

    private func exportResultBar(for receipt: PhotoExportReceipt) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .accessibilityHidden(true)
            Text("已导出 \(receipt.fileURL.lastPathComponent)（\(receipt.pixelWidth) × \(receipt.pixelHeight) 像素 · \(receipt.formattedFileSize)）")
                .font(.caption)
                .lineLimit(1)
                .truncationMode(.middle)
                .accessibilityIdentifier("photo-editor-export-receipt")
            Spacer(minLength: 8)
            Button("在 Finder 中显示", action: session.revealLastExportInFinder)
                .controlSize(.small)
                .disabled(!session.canShareLastExport)
                .accessibilityIdentifier("photo-editor-reveal-export")
            PhotoShareButton(url: receipt.fileURL, isEnabled: session.canShareLastExport)
                .fixedSize()
            Button {
                session.dismissExportReceipt()
            } label: {
                Image(systemName: "xmark")
                    .font(.caption)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("关闭导出提示")
            .accessibilityIdentifier("photo-editor-dismiss-export")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background(Color.green.opacity(0.08))
    }

    private func exportPhoto(_ options: PhotoExportOptions) {
        let normalized = options.normalized
        let panel = NSSavePanel()
        panel.title = normalized.format == .png ? String(localized: "导出 PNG 照片") : String(localized: "导出 JPEG 照片")
        panel.prompt = String(localized: "导出")
        panel.allowedContentTypes = [normalized.format.contentType]
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.nameFieldStringValue = session.suggestedExportFilename(for: normalized.format)
        if let directory = session.suggestedProjectDirectory {
            panel.directoryURL = directory
        }
        Task {
            guard let url = await presentSaveOrOpenPanel(panel) else { return }
            _ = await session.exportImage(format: normalized.format, quality: normalized.jpegQuality, to: url)
        }
    }

    private func presentSaveOrOpenPanel(_ panel: NSSavePanel) async -> URL? {
        let response: NSApplication.ModalResponse
        if let window = NSApp.keyWindow ?? NSApp.mainWindow {
            response = await panel.beginSheetModal(for: window)
        } else {
            response = await panel.begin()
        }
        return response == .OK ? panel.url : nil
    }
}

private struct PhotoExportSheet: View {
    let pixelWidth: Int
    let pixelHeight: Int
    @Binding var options: PhotoExportOptions
    let onCancel: () -> Void
    let onConfirm: (PhotoExportOptions) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("导出全分辨率照片")
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("photo-editor-export-sheet-title")

            Text("输出分辨率：\(pixelWidth) × \(pixelHeight) 像素（保持当前画布全像素）")
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("photo-editor-export-resolution")

            HStack(spacing: 12) {
                Text("导出格式")
                    .frame(width: 68, alignment: .leading)
                Picker("导出格式", selection: $options.format) {
                    Text("JPEG").tag(PhotoExportFormat.jpeg)
                    Text("PNG（无损）").tag(PhotoExportFormat.png)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .accessibilityIdentifier("photo-editor-export-format")
            }

            if options.format == .jpeg {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("JPEG 品质")
                        Spacer()
                        Text("\(options.qualityPercentage)%")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("photo-editor-export-quality-value")
                    }
                    Slider(value: $options.jpegQuality, in: 0.1...1.0, step: 0.05) {
                        Text("JPEG 品质")
                    }
                    .labelsHidden()
                    .accessibilityIdentifier("photo-editor-export-quality-slider")
                }
            } else {
                Text("PNG 以无损方式完整保存全部像素与透明度。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text("单独导出不会改动原图，也不会自动写入「回忆」列表。")
                .font(.caption)
                .foregroundStyle(.secondary)

            Divider()
            HStack {
                Spacer()
                Button("取消", action: onCancel)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("photo-editor-export-cancel")
                Button("选择保存位置并导出…") {
                    onConfirm(options.normalized)
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("photo-editor-export-confirm")
            }
        }
        .padding(20)
        .frame(width: 420)
    }
}

private struct PhotoShareButton: NSViewRepresentable {
    let url: URL
    let isEnabled: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(url: url)
    }

    func makeNSView(context: Context) -> NSButton {
        let button = NSButton(
            title: String(localized: "分享…"),
            target: context.coordinator,
            action: #selector(Coordinator.showPicker(_:))
        )
        button.bezelStyle = .rounded
        button.controlSize = .small
        button.image = NSImage(systemSymbolName: "square.and.arrow.up", accessibilityDescription: String(localized: "分享照片"))
        button.imagePosition = .imageLeading
        button.isEnabled = isEnabled
        button.setAccessibilityIdentifier("photo-editor-share-export")
        return button
    }

    func updateNSView(_ button: NSButton, context: Context) {
        context.coordinator.url = url
        button.isEnabled = isEnabled
    }

    @MainActor
    final class Coordinator: NSObject {
        var url: URL
        init(url: URL) { self.url = url }

        @objc func showPicker(_ sender: NSButton) {
            guard FileManager.default.fileExists(atPath: url.path) else { return }
            let picker = NSSharingServicePicker(items: [url])
            picker.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
        }
    }
}
