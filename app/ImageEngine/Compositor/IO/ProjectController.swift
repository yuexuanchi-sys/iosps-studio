import AppKit
import UniformTypeIdentifiers
import SwiftUI

@MainActor
final class ProjectController {
    let session: EditorSession
    let persistence = CompositorProjectPersistence()
    var clock: () -> Date = Date.init
    var onSubstantiveProjectSaved: (@MainActor (PhotoProjectSavedEvent) -> Void)?
    weak var window: NSWindow?
    weak var workspace: ProjectWorkspace?
    private static var pendingDestinations: Set<URL> = []
    private(set) var conflictingDraftSource: URL? {
        get { session.conflictingProjectURL }
        set { session.conflictingProjectURL = newValue }
    }
    private(set) var draftSourceDigest: ProjectDigest?
    private var saveGeneration = 0
    /// Keeps the document in step with its package when something else writes it. See ProjectController+ExternalChanges.
    let externalChanges = ExternalChangeState()
    var canStart: Bool {
        session.canStartProjectOperation && workspace?.isManaging != true
    }
    init(session: EditorSession) {
        self.session = session
        session.exportsLayers = { [weak self] in await self?.exportLayers() }
        session.history.onInitialDocumentCommitted = { [weak self] in
            if let self, let snapshot = self.session.projectSnapshot() {
                self.draftSourceDigest = nil
                self.stopWatchingProject()
                self.persistence.begin(snapshot, alreadySaved: false)
            }
        }
    }

    private func begin() -> Bool {
        guard session.canStartProjectOperation else { return false }
        session.cancelCrop()
        session.commitTransform()
        session.isProjectBusy = true
        return true
    }

    @discardableResult
    func save(asNew: Bool = false) async -> Bool {
        do { return try await saveProject(to: nil, asNew: asNew) }
        catch {
            await showError(String(localized: "无法保存工程"), error: error)
            return false
        }
    }

    /// Saves a captured project to an already-selected destination.
    @discardableResult
    func save(to destination: URL, asNew: Bool = false) async throws -> Bool {
        try await saveProject(to: destination, asNew: asNew)
    }

    private func saveProject(to destination: URL?, asNew: Bool) async throws -> Bool {
        guard session.document != nil else { return false }
        await finishWriting()
        guard begin() else { return false }
        let savesCopy = asNew || conflictingDraftSource != nil
        let prepared = await prepareSave(asNew: savesCopy, to: destination)
        // Editing can continue once the destination and captured revision are known.
        session.isProjectBusy = false
        guard let prepared else { return false }
        try await write(prepared.snapshot, to: prepared.destination, revision: prepared.revision, asNew: savesCopy)
        return true
    }

    /// The save still writing, if any. Close, quit and replacement wait for its owner to report the result.
    private var writing: Task<Void, Error>?
    func finishWriting() async { if let writing { _ = await writing.result } }

    /// Writes the canvas at its current pixel dimensions using the original export encoder.
    func exportGiftPhoto(_ format: ExportFormat) async {
        guard (format == .png || format == .jpeg), session.document != nil, begin() else { return }
        defer { session.isProjectBusy = false }
        guard let snapshot = session.projectSnapshot(), let url = await savePanel(for: format, editedCopy: true) else { return }
        if url.resolvingSymlinksInPath().standardizedFileURL == session.sourceImageURL?.resolvingSymlinksInPath().standardizedFileURL {
            await showError(String(localized: "请为导出照片另选文件名"), error: CocoaError(.fileWriteFileExists))
            return
        }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let data: Data
            if format == .png {
                data = try await ImageExporter.shared.pngData(snapshot)
            } else {
                let raster = try await ImageExporter.shared.render(snapshot)
                let encoded = try await ImageExporter.shared.jpeg(raster, options: JPEGOptions())
                data = encoded.data
            }
            try await ImageExporter.shared.writeNew(data, to: url)
            await showExportReceipt([url])
        } catch {
            await showExportFailure(error)
        }
    }

    /// File › Export PNG…: the flattened canvas, lossless, straight to a save panel.
    func exportPNG() async {
        guard session.document != nil, begin() else { return }
        defer { session.isProjectBusy = false }
        guard let snapshot = session.projectSnapshot() else { return }
        guard let url = await savePanel(for: .png) else { return }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try await ImageExporter.shared.pngData(snapshot)
            try await ImageExporter.shared.writeNew(data, to: url)
            // Export As then starts on PNG too.
            exportedFormat = .png
            Self.lastExportFormat = .png
            await showExportReceipt([url])
        } catch { await showExportFailure(error) }
    }

    /// The layer list's Export Layers as PNGs…: each selected layer on its own, trimmed to its pixels and named after it.
    /// One layer goes to a save panel; several to a folder, replacing files of the same names there once asked.
    func exportLayers() async {
        guard session.document != nil, begin() else { return }
        defer { session.isProjectBusy = false }
        guard let snapshot = session.projectSnapshot() else { return }
        let selected = session.selectedLayerIDs.isEmpty ? Set(session.activeLayerID.map { [$0] } ?? []) : session.selectedLayerIDs
        // Top first, as the panel lists them, so the upper of two layers of the same name keeps it.
        let layers = snapshot.manifest.layers.reversed().filter { selected.contains($0.id) }
        guard !layers.isEmpty else { return }
        var used: Set<String> = []
        let names = layers.map { layer in
            let base = Self.fileName(layer.name)
            var name = base, number = 2
            while !used.insert(name.lowercased()).inserted { name = "\(base) \(number)"; number += 1 }
            return name + ".png"
        }
        let urls: [URL]
        let folder: URL
        if layers.count == 1 {
            let panel = NSSavePanel()
            panel.allowedContentTypes = [.png]
            panel.canCreateDirectories = true
            panel.isExtensionHidden = false
            panel.title = "将所选图层导出为 PNG"
            panel.nameFieldStringValue = names[0]
            guard await run(panel), let url = panel.url else { return }
            urls = [url]
            folder = url
        } else {
            let panel = NSOpenPanel()
            panel.canChooseDirectories = true
            panel.canChooseFiles = false
            panel.canCreateDirectories = true
            panel.title = "将 \(layers.count) 个图层导出为 PNG"
            panel.message = "选择保存图层 PNG 的文件夹。"
            panel.prompt = "导出"
            guard await run(panel), let url = panel.url else { return }
            urls = names.map { url.appendingPathComponent($0) }
            folder = url
            if urls.contains(where: { FileManager.default.fileExists(atPath: $0.path) }) {
                await showExportFailure(CocoaError(.fileWriteFileExists))
                return
            }
        }
        let scoped = folder.startAccessingSecurityScopedResource()
        defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
        var empty: [String] = []
        var published: [URL] = []
        do {
            for (layer, url) in zip(layers, urls) {
                guard let data = try await ImageExporter.shared.layerPNGData(snapshot, layer: layer.id) else {
                    empty.append(layer.name); continue
                }
                try await ImageExporter.shared.writeNew(data, to: url)
                published.append(url)
            }
        } catch { await showExportFailure(error) }
        if !empty.isEmpty {
            let alert = NSAlert()
            alert.messageText = empty.count == 1 ? "「\(empty[0])」没有可导出的像素" : "\(empty.count) 个图层没有可导出的像素"
            alert.informativeText = "没有可见像素的图层（例如调整图层）无法保存为单独的 PNG。"
            alert.addButton(withTitle: "好")
            _ = await show(alert)
        }
        if !published.isEmpty { await showExportReceipt(published) }
    }

    /// A layer's name as a file's: without the characters Finder can't take, and never empty.
    static func fileName(_ name: String) -> String {
        let cleaned = name.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty || cleaned.hasPrefix(".") ? "图层" + cleaned : cleaned
    }

    private func run(_ panel: NSSavePanel) async -> Bool {
        if let window { return await panel.beginSheetModal(for: window) == .OK }
        return await panel.begin() == .OK
    }

    /// File › Export As…: still images or animation timelines, sized and previewed first, on the format last used.
    func exportAs() async {
        guard let window, session.document != nil, begin() else { return }
        defer { session.isProjectBusy = false }
        guard let snapshot = session.projectSnapshot() else { return }
        do {
            let space = (snapshot.manifest.outputColor ?? .sRGB).rgbSpace
            let raster = try await ImageExporter.shared.render(snapshot, rgbSpace: space)
            let deepRaster = snapshot.images.values.contains { $0.deep != nil }
                ? try await ImageExporter.shared.render(snapshot, sixteenBit: true, rgbSpace: space) : nil
            // With an HDR layer in it, it can go out as an EXR, light brighter than white kept.
            let hdrRaster = snapshot.images.values.contains { $0.isHDR }
                ? try await ImageExporter.shared.render(snapshot, sixteenBit: true, hdr: true) : nil
            let chosen: (data: Data, format: ExportFormat)? = await withCheckedContinuation { continuation in
                let sheet = NSWindow()
                sheet.styleMask = [.titled, .fullSizeContentView]
                sheet.title = "导出为"
                sheet.contentViewController = NSHostingController(rootView: ExportAsSheet(
                    raster: raster, deepRaster: deepRaster, hdrRaster: hdrRaster, snapshot: snapshot, session: session,
                    format: exportedFormat ?? Self.startingFormat(source: session.sourceImageURL, projectURL: session.projectURL)) { chosen in
                    window.endSheet(sheet)
                    sheet.orderOut(nil)
                    // Release the hosted view and its closure after dismissal.
                    sheet.contentViewController = nil
                    continuation.resume(returning: chosen)
                })
                window.beginSheet(sheet)
            }
            guard let chosen else { return }
            guard let url = await savePanel(for: chosen.format) else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            try await ImageExporter.shared.writeNew(chosen.data, to: url)
            exportedFormat = chosen.format
            Self.lastExportFormat = chosen.format
            await showExportReceipt([url])
        } catch { await showExportFailure(error) }
    }

    private func showExportFailure(_ error: Error) async {
        let alert = NSAlert()
        alert.messageText = "无法导出文件"
        if (error as NSError).domain == NSCocoaErrorDomain && (error as NSError).code == CocoaError.fileWriteFileExists.rawValue {
            alert.informativeText = "目标位置已有同名文件。请选择其他名称或文件夹。"
        } else if let failure = error as? ExportError {
            alert.informativeText = failure.localizedDescription
        } else {
            alert.informativeText = "请检查目标文件夹的写入权限和可用空间，再重试。"
        }
        alert.addButton(withTitle: "好")
        _ = await show(alert)
    }

    private func showExportReceipt(_ files: [URL]) async {
        let alert = NSAlert()
        alert.messageText = files.count == 1 ? "已导出「\(files[0].lastPathComponent)」" : "已导出 \(files.count) 个文件"
        let done = alert.addButton(withTitle: "完成")
        done.setAccessibilityIdentifier("export-receipt-done")
        let reveal = alert.addButton(withTitle: "在访达中显示")
        reveal.setAccessibilityIdentifier("export-receipt-reveal")
        let target = ExportShareTarget(files: files)
        let share = NSButton(title: "分享…", target: target, action: #selector(ExportShareTarget.showPicker(_:)))
        share.setAccessibilityIdentifier("export-receipt-share")
        share.bezelStyle = .rounded
        share.sizeToFit()
        alert.accessoryView = share
        let choice = await show(alert)
        withExtendedLifetime(target) {}
        if choice == .alertSecondButtonReturn {
            NSWorkspace.shared.activateFileViewerSelecting(files)
        }
    }

    /// The format this document was last exported in, offered first next time.
    private var exportedFormat: ExportFormat?
    /// The format Export As last used in any document, remembered between launches.
    private static var lastExportFormat: ExportFormat {
        get { UserDefaults.standard.string(forKey: "lastExportFormat").flatMap(ExportFormat.init(rawValue:)) ?? .png }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "lastExportFormat") }
    }

    /// What Export As starts on for a document not yet exported: the format of the image it began as, so a PNG goes
    /// back out as a PNG, otherwise the format last used.
    static func startingFormat(source: URL?, projectURL: URL?) -> ExportFormat {
        guard projectURL == nil, let source, let type = UTType(filenameExtension: source.pathExtension) else { return lastExportFormat }
        return [ExportFormat.png, .jpeg, .tiff, .gif, .exr, .psd].first { type.conforms(to: $0.type) } ?? lastExportFormat
    }

    /// The name an export starts with: the project's, or the image the document began as, or Untitled.
    static func exportName(projectURL: URL?, source: URL?, format: ExportFormat) -> String {
        ((projectURL ?? source)?.deletingPathExtension().lastPathComponent ?? "未命名")
            + "." + (format.type.preferredFilenameExtension ?? format.rawValue.lowercased())
    }

    /// Where an export goes: named after the project or the image it began as, and for an image, in its folder.
    private func savePanel(for format: ExportFormat, editedCopy: Bool = false) async -> URL? {
        let panel = NSSavePanel()
        panel.prompt = String(localized: "保存")
        panel.allowedContentTypes = [format.type]
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.title = String(localized: "导出 \(format.displayName)")
        let name = Self.exportName(projectURL: session.projectURL, source: session.sourceImageURL, format: format)
        let file = URL(fileURLWithPath: name)
        panel.nameFieldStringValue = editedCopy
            ? file.deletingPathExtension().lastPathComponent + "-edited." + file.pathExtension
            : name
        if session.projectURL == nil, let source = session.sourceImageURL {
            panel.directoryURL = source.deletingLastPathComponent()
        }
        let response: NSApplication.ModalResponse
        if let window { response = await panel.beginSheetModal(for: window) }
        else { response = await panel.begin() }
        return response == .OK ? panel.url : nil
    }
    func canvasSize() async {
        guard let window, let document = session.document, begin() else { return }
        defer { session.isProjectBusy = false }
        let options: CanvasSizeOptions? = await withCheckedContinuation { continuation in
            let sheet = NSWindow()
            sheet.styleMask = [.titled, .fullSizeContentView]
            sheet.title = "Canvas Size"
            sheet.contentViewController = NSHostingController(rootView: CanvasSizeSheet(document: document, session: session) { options in
                window.endSheet(sheet)
                sheet.orderOut(nil)
                sheet.contentViewController = nil
                continuation.resume(returning: options)
            })
            window.beginSheet(sheet)
        }
        guard let options, let snapshot = session.projectSnapshot() else { return }
        do {
            let resized = try await CanvasResizer.shared.resize(snapshot, to: options)
            session.applyDocumentSize(resized, actionName: "Canvas Size", keepingZoom: true)
        } catch { await showError("Couldn’t change canvas size", error: error) }
    }

    func imageSize() async {
        guard let window, let document = session.document, begin() else { return }
        defer { session.isProjectBusy = false }
        let options: ImageSizeOptions? = await withCheckedContinuation { continuation in
            let sheet = NSWindow()
            sheet.styleMask = [.titled, .fullSizeContentView]
            sheet.title = "Image Size"
            sheet.contentViewController = NSHostingController(rootView: ImageSizeSheet(document: document) { options in
                window.endSheet(sheet)
                sheet.orderOut(nil)
                sheet.contentViewController = nil
                continuation.resume(returning: options)
            })
            window.beginSheet(sheet)
        }
        guard let options, let snapshot = session.projectSnapshot() else { return }
        do {
            let resized = try await ImageResizer.shared.resize(snapshot, to: options)
            session.applyImageSize(resized)
        } catch { await showError("Couldn’t resize the image", error: error) }
    }

    func trim() async {
        guard let window, session.document != nil, begin() else { return }
        defer { session.isProjectBusy = false }
        let options: TrimOptions? = await withCheckedContinuation { continuation in
            let sheet = NSWindow()
            sheet.styleMask = [.titled, .fullSizeContentView]
            sheet.title = "Trim"
            sheet.contentViewController = NSHostingController(rootView: TrimSheet { options in
                window.endSheet(sheet)
                sheet.orderOut(nil)
                sheet.contentViewController = nil
                continuation.resume(returning: options)
            })
            window.beginSheet(sheet)
        }
        guard let options, let snapshot = session.projectSnapshot() else { return }
        do {
            guard let resized = try await ImageTrim.trim(snapshot, options: options) else {
                return
            }
            session.applyDocumentSize(resized, actionName: "Trim")
        } catch { await showError("Couldn’t trim image", error: error) }
    }

    /// View > Grid Settings…: changes only how the grid is drawn and snapped to, so nothing is saved or undone. The
    /// grid shows while the sheet is open, changing as it's edited, and goes back to how it was on Cancel.
    func gridSettings() async {
        guard let window, window.attachedSheet == nil else { return }
        let original = (grid: session.layoutGrid, appearance: session.gridAppearance, shown: session.showsGrid)
        session.showsGrid = true
        let settings: (LayoutGrid, GridAppearance)? = await withCheckedContinuation { continuation in
            let sheet = NSWindow()
            sheet.styleMask = [.titled, .fullSizeContentView]
            sheet.title = "Grid"
            sheet.contentViewController = NSHostingController(rootView: GridSettingsSheet(
                session: session, grid: original.grid, appearance: original.appearance,
                preview: { [session] grid, appearance in
                    session.layoutGrid = grid
                    session.gridAppearance = appearance
                }) { settings in
                    window.endSheet(sheet)
                    sheet.orderOut(nil)
                    sheet.contentViewController = nil
                    continuation.resume(returning: settings)
                })
            window.beginSheet(sheet)
        }
        session.showsGrid = original.shown
        session.layoutGrid = settings?.0 ?? original.grid
        session.gridAppearance = settings?.1 ?? original.appearance
    }

    private func saveCurrent(asNew: Bool = false) async -> Bool {
        guard session.document != nil else { return true }
        let savesCopy = asNew || conflictingDraftSource != nil
        guard let prepared = await prepareSave(asNew: savesCopy, to: nil) else { return false }
        do {
            try await write(prepared.snapshot, to: prepared.destination, revision: prepared.revision, asNew: savesCopy)
            return true
        } catch {
            await showError(String(localized: "无法保存工程"), error: error)
            return false
        }
    }

    /// The document as it is now, and where it goes: asks with the Save panel when it has no file yet (or Save As).
    private func prepareSave(asNew: Bool, to suppliedURL: URL?) async -> (snapshot: ProjectSnapshot, destination: URL, revision: UUID)? {
        let revision = session.history.currentRevision
        guard let snapshot = session.projectSnapshot() else { return nil }
        var destination = suppliedURL ?? (asNew ? nil : session.projectURL)
        if destination == nil {
            let panel = NSSavePanel()
            panel.prompt = String(localized: "保存")
            panel.allowedContentTypes = [.compositorProject]
            panel.canCreateDirectories = true
            panel.isExtensionHidden = false
            // A document that began as an image is saved, by default, beside it and under its name.
            let source = session.projectURL == nil ? session.sourceImageURL : nil
            panel.nameFieldStringValue = session.projectURL?.lastPathComponent
                ?? source.map { $0.deletingPathExtension().lastPathComponent + ".comp" } ?? "未命名.comp"
            if let source { panel.directoryURL = source.deletingLastPathComponent() }
            panel.title = asNew ? String(localized: "另存工程") : String(localized: "保存工程")
            let response: NSApplication.ModalResponse
            if let window { response = await panel.beginSheetModal(for: window) }
            else { response = await panel.begin() }
            guard response == .OK, let url = panel.url else { return nil }
            destination = url
        }
        guard let destination else { return nil }
        return (snapshot, destination, revision)
    }

    /// Writes a captured document in the background. Only that captured version counts as saved.
    private func write(_ snapshot: ProjectSnapshot, to destination: URL, revision: UUID, asNew: Bool) async throws {
        let canonical = destination.resolvingSymlinksInPath().standardizedFileURL
        let matchesDestination: (URL?) -> Bool = { url in
            url?.resolvingSymlinksInPath().standardizedFileURL == canonical
        }
        guard !(asNew && matchesDestination(session.projectURL)), !matchesDestination(session.sourceImageURL),
              !ProjectWorkspace.isOpen(canonical, excluding: self),
              Self.pendingDestinations.insert(canonical).inserted else {
            throw CocoaError(.fileWriteFileExists, userInfo: [
                NSLocalizedDescriptionKey: String(localized: "该路径属于原件或另一份打开的工程。请选择其他名称或位置。")
            ])
        }
        defer { Self.pendingDestinations.remove(canonical) }
        let captured = asNew ? snapshot.withDocumentID(UUID()) : snapshot
        let task = Task { @MainActor [self] in
            let scoped = destination.startAccessingSecurityScopedResource()
            defer { if scoped { destination.stopAccessingSecurityScopedResource() } }
            externalChanges.saving = true
            defer { externalChanges.saving = false }
            let quickLook = await ImageExporter.shared.quickLookImages(captured)
            let expected = !asNew && matchesDestination(session.projectURL) ? draftSourceDigest : nil
            do {
                let digest = try await ProjectStore.shared.save(
                    captured, to: destination, quickLook: quickLook, recordingDigest: true, ifUnchanged: expected
                )
                if let digest { recordDraftSourceBaseline(digest) }
            } catch ProjectError.destinationChanged {
                protectConflictingProject(at: destination)
                throw CocoaError(.fileWriteFileExists, userInfo: [
                    NSLocalizedDescriptionKey: ProjectError.destinationChanged.localizedDescription
                ])
            }
            let savedAt = clock()
            let notify = persistence.recordSave(captured, asNew: asNew)
            if asNew { session.adoptDocumentID(captured.manifest.documentID) }
            conflictingDraftSource = nil
            session.projectURL = destination
            session.history.markSaved(revision)
            saveGeneration += 1
            RecentProjects.shared.note(destination)
            watchProject(at: destination)
            if notify, let onSubstantiveProjectSaved {
                let event = await CompositorProjectPersistence.savedEvent(captured, to: destination, asNew: asNew, at: savedAt)
                onSubstantiveProjectSaved(event)
            }
        }
        writing = task
        defer { if writing == task { writing = nil } }
        try await task.value
    }

    @discardableResult
    func open(_ suppliedURL: URL? = nil) async -> Bool {
        if let workspace { return await workspace.open(suppliedURL) }
        guard begin() else { return false }
        defer { session.isProjectBusy = false }
        var source = suppliedURL
        if source == nil {
            let panel = NSOpenPanel()
            panel.allowedContentTypes = [.compositorProject]
            panel.allowsMultipleSelection = false
            panel.canChooseDirectories = false
            panel.treatsFilePackagesAsDirectories = false
            panel.title = "Open Project"
            let response: NSApplication.ModalResponse
            if let window { response = await panel.beginSheetModal(for: window) }
            else { response = await panel.begin() }
            guard response == .OK, let url = panel.url else { return false }
            source = url
        }
        guard let source else { return false }
        // A recent project deleted in Finder: name the project, not the manifest inside it the load would miss.
        guard FileManager.default.fileExists(atPath: source.path) else {
            RecentProjects.shared.refresh()
            await showError(String(localized: "无法打开工程"), error: CocoaError(.fileNoSuchFile, userInfo: [NSFilePathErrorKey: source.path]))
            return false
        }
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        do {
            // Validate first. A corrupt project never discards the live document.
            var stored = try await ProjectStore.shared.loadWithDigest(from: source)
            let previousSave = saveGeneration
            guard await confirmReplacement() else { return false }
            // Saving in the confirmation can replace the very file being opened.
            if saveGeneration != previousSave,
               session.projectURL?.resolvingSymlinksInPath() == source.resolvingSymlinksInPath() {
                stored = try await ProjectStore.shared.loadWithDigest(from: source)
            }
            session.installProject(stored.snapshot, from: source)
            conflictingDraftSource = nil
            recordOpenedBaseline()
            RecentProjects.shared.note(source)
            recordDraftSourceBaseline(stored.digest)
            watchProject(at: source)
            return true
        } catch {
            await showError(String(localized: "无法打开工程"), error: error)
            return false
        }
    }

    func newCanvas() async {
        if let workspace { workspace.newCanvas(); return }
        guard begin() else { return }
        let proceed = await confirmReplacement()
        session.isProjectBusy = false
        if proceed { session.clearProject(); stopWatchingProject() }
    }

    func close(_ window: NSWindow) async {
        if let workspace, let tab = workspace.tabs.first(where: { $0.controller === self }) {
            await workspace.close(tab.id); return
        }
        guard begin() else { return }
        let proceed = await confirmReplacement()
        session.isProjectBusy = false
        if proceed {
            session.clearProject()
            stopWatchingProject()
            window.close()
        }
    }

    func confirmQuit() async -> Bool {
        guard begin() else { return false }
        defer { session.isProjectBusy = false }
        return await confirmReplacement()
    }

    private func confirmReplacement() async -> Bool {
        // A save still writing finishes before the project can be closed or replaced, so its file is never cut short.
        await finishWriting()
        guard session.isModified, session.document != nil else { return true }
        let alert = NSAlert()
        let name = session.projectURL?.lastPathComponent ?? String(localized: "未命名工程")
        alert.messageText = String(localized: "保存对「\(name)」的修改？")
        alert.informativeText = String(localized: "保存后可以再次打开工程，继续编辑。")
        alert.addButton(withTitle: String(localized: "保存"))
        alert.addButton(withTitle: String(localized: "取消"))
        alert.addButton(withTitle: String(localized: "不保存"))
        let response = await show(alert)
        if response == .alertFirstButtonReturn { return await saveCurrent() }
        return response == .alertThirdButtonReturn
    }

    /// Uses the editor's canonical representation, including default values in older versions.
    func recordOpenedBaseline() {
        if let snapshot = session.projectSnapshot() {
            persistence.begin(snapshot, alreadySaved: true)
        }
    }

    /// Only loading or successfully writing the package advances the draft's on-disk baseline.
    func recordDraftSourceBaseline(_ digest: ProjectDigest) {
        draftSourceDigest = digest
        externalChanges.knownDigest = digest
    }

    func protectConflictingProject(at url: URL) {
        conflictingDraftSource = url
        session.history.markUnsaved()
        stopWatchingProject()
    }

    /// Recovers local edits and checks the saved package before allowing writes back to it.
    func restoreDraft(_ draft: RestoredPhotoDraft) async {
        let metadata = draft.metadata
        let projectURL = metadata.projectURLPath.map { URL(fileURLWithPath: $0, isDirectory: true) }
        session.installProject(draft.snapshot, from: projectURL)
        defer { session.sourceImageURL = metadata.sourceImageURLPath.map { URL(fileURLWithPath: $0) } }
        persistence.restore(metadata)
        draftSourceDigest = metadata.savedProjectDigest.map(ProjectDigest.init(value:))
        let wasEdited = metadata.isModified ?? (metadata.lastSavedFingerprintHex != PhotoContentFingerprint.compute(for: draft.snapshot).hex)
        if wasEdited || projectURL == nil { session.history.markUnsaved() }
        guard let projectURL else { return }

        let scoped = projectURL.startAccessingSecurityScopedResource()
        defer { if scoped { projectURL.stopAccessingSecurityScopedResource() } }
        guard let stored = try? await ProjectStore.shared.loadWithDigest(from: projectURL),
              stored.snapshot.manifest.documentID == draft.snapshot.manifest.documentID else {
            protectConflictingProject(at: projectURL)
            return
        }
        let sameVersion = metadata.savedProjectDigest.map { $0 == stored.digest.value }
            ?? (PhotoContentFingerprint.compute(for: stored.snapshot).hex == metadata.lastSavedFingerprintHex)
        if !wasEdited {
            session.reloadProject(stored.snapshot)
            if !sameVersion { recordOpenedBaseline() }
        } else if !sameVersion {
            protectConflictingProject(at: projectURL)
            return
        }
        recordDraftSourceBaseline(stored.digest)
        watchProject(at: projectURL)
    }

    private func showError(_ title: String, error: Error) async {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = error.localizedDescription
        alert.addButton(withTitle: String(localized: "好"))
        _ = await show(alert)
    }

    private func show(_ alert: NSAlert) async -> NSApplication.ModalResponse {
        if let window { return await alert.beginSheetModal(for: window) }
        return alert.runModal()
    }

    private struct Incoming {
        let files: [(URL, Bool)]
        let point: CGPoint?
        let completion: CheckedContinuation<Void, Never>
    }
    private var incoming: [Incoming] = []
    private var processing = false

    func receive(_ urls: [URL], at point: CGPoint? = nil) async {
        if let workspace, let tab = workspace.tabs.first(where: { $0.controller === self }) {
            await workspace.receive(urls, into: tab.id, at: point); return
        }
        guard !urls.isEmpty else { return }
        let files = urls.map { ($0, $0.startAccessingSecurityScopedResource()) }
        await withCheckedContinuation { completion in
            incoming.append(Incoming(files: files, point: point, completion: completion))
            if !processing {
                processing = true
                Task { await drainIncoming() }
            }
        }
    }

    private func drainIncoming() async {
        while !incoming.isEmpty {
            let request = incoming.removeFirst()
            await session.waitForFileRequest()
            let urls = request.files.map(\.0)
            let projects = urls.filter { $0.pathExtension.lowercased() == "comp" }
            if projects.count > 1 {
                await showError("Open one project at a time", error: ProjectError.invalid)
            } else {
                var proceed = true
                if let project = projects.first { proceed = await open(project) }
                if proceed {
                    await session.importImages(urls.filter { $0.pathExtension.lowercased() != "comp" },
                                               at: projects.isEmpty ? request.point : nil)
                }
            }
            for (url, scoped) in request.files where scoped { url.stopAccessingSecurityScopedResource() }
            request.completion.resume()
        }
        processing = false
    }
}

/// What File › Export As… writes.
enum ExportFormat: String, CaseIterable {
    var displayName: String { self == .channelPack ? "通道打包" : rawValue }
    var controlID: String { self == .channelPack ? "channel-pack" : rawValue.lowercased() }

    // In the order Export As lists them: GIF after PDF, as fewer need it.
    case png = "PNG", jpeg = "JPEG", tiff = "TIFF", pdf = "PDF", gif = "GIF", exr = "EXR"
    /// Layers packed into a PNG's red, green, blue and alpha, for game textures (see `ChannelPack`).
    case channelPack = "Channel Pack"
    /// The layers, for Photoshop and After Effects (see `PSDWriter`). Last, as an interchange format.
    case psd = "PSD"
    var type: UTType {
        switch self {
        case .png, .channelPack: .png
        case .jpeg: .jpeg
        case .gif: .gif
        case .tiff: .tiff
        case .pdf: .pdf
        case .exr: .openEXR
        case .psd: .photoshopImage
        }
    }
}

@MainActor
private final class ExportShareTarget: NSObject {
    private let files: [URL]

    init(files: [URL]) { self.files = files }

    @objc func showPicker(_ sender: NSButton) {
        let published = files.filter { FileManager.default.fileExists(atPath: $0.path) }
        guard !published.isEmpty else { return }
        let picker = NSSharingServicePicker(items: published)
        picker.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
    }
}
