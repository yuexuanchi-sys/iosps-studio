import AppKit
import DesignSystem
import Foundation
import GiftKit
import MediaIO
import SwiftUI
import TemplateKit
import VideoEngine

enum MainNavigationPage: String, CaseIterable, Identifiable, Sendable {
    case birthday
    case memories
    case photo
    case movie
    case video

    var id: String { rawValue }

    var title: String {
        switch self {
        case .birthday: "生日主页"
        case .memories: "作品回忆"
        case .photo: "修图"
        case .movie: "回忆短片"
        case .video: "视频剪辑"
        }
    }

    var symbolName: String {
        switch self {
        case .birthday: "house"
        case .memories: "photo.on.rectangle.angled"
        case .photo: "slider.horizontal.3"
        case .movie: "film.stack"
        case .video: "scissors"
        }
    }

    var accessibilityIdentifier: String {
        switch self {
        case .birthday: "birthday-home-entry"
        case .memories: "memories-entry"
        case .photo: "photo-editor-entry"
        case .movie: "photo-movie-entry"
        case .video: "video-editor-entry"
        }
    }

    init(homeDestination: HomeDestination) {
        switch homeDestination {
        case .photo: self = .photo
        case .video: self = .video
        case .movie: self = .movie
        case .memories: self = .memories
        }
    }
}

@main
@MainActor
struct IOSPSApp: App {
    private static let applicationDirectory = URL.applicationSupportDirectory.appending(path: "org.iosps.birthday")
    @NSApplicationDelegateAdaptor(IOSPSAppDelegate.self) private var appDelegate
    @State private var photoMemories: PhotoMemorySession
    @State private var photoMovie: PhotoMovieSession
    @State private var editor: EditorState
    @State private var compositorRecovery: CompositorWorkspaceRecovery
    @State private var birthday: BirthdayHomeSession
    @State private var celebration = BirthdayCelebrationPanel()
    @State private var displaySettings: AppDisplaySettings
    @State private var assetLibrary: StudioAssetLibrary

    init() {
        let local = Self.localDataDirectory()
        let library = MediaLibrary(directory: local.appending(path: "Media", directoryHint: .isDirectory))
        let memoryStore = PhotoMemoryStore(
            directory: local.appending(path: "PhotoMemories", directoryHint: .isDirectory),
            library: library
        )
        let photoMemories = PhotoMemorySession(store: memoryStore)
        let assetLibrary = StudioAssetLibrary(directory: local.appending(path: "AssetLibrary", directoryHint: .isDirectory))
        let photoMovie = PhotoMovieSession(library: library)
        photoMovie.setExtraTemplates(assetLibrary.extraMovieDescriptors)
        photoMovie.setLUTResolver { id in
            StudioLUTRegistry.resolveURL(id: id, path: nil)
        }
        _photoMemories = State(wrappedValue: photoMemories)
        _photoMovie = State(wrappedValue: photoMovie)
        _editor = State(wrappedValue: EditorState(
            library: library, draftDirectory: local.appending(path: "NovaCutDrafts", directoryHint: .isDirectory)
        ))
        _compositorRecovery = State(wrappedValue: CompositorWorkspaceRecovery(
            directory: local.appending(path: "CompositorDrafts", directoryHint: .isDirectory),
            legacyDirectory: local.appending(path: "PhotoDrafts", directoryHint: .isDirectory)
        ))
        _birthday = State(wrappedValue: Self.makeBirthdaySession(localDataDirectory: local))
        _displaySettings = State(wrappedValue: Self.makeDisplaySettings())
        _assetLibrary = State(wrappedValue: assetLibrary)
    }

    var body: some Scene {
        WindowGroup("拾光簿", id: "iosps-main") {
            mainContent
        }
        .defaultSize(width: 960, height: 640)
        .commands {
            BirthdayCommands(reload: birthday.reload)
            AboutCommands()
            StudioWindowCommands()
            CompositorWorkspaceCommands()
        }
        Window("关于拾光簿", id: "about") {
            aboutContent
        }
        .defaultSize(width: 620, height: 480)
        .restorationBehavior(.disabled)
    }

    @ViewBuilder
    private var aboutContent: some View {
        let tone = displaySettings.resolvedTone()
        let scheme = resolvedPreferredColorScheme(at: .now)
        let motion = displaySettings.resolvedMotionLevel(systemReduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        AboutLicensesView()
            .preferredColorScheme(scheme)
            .environment(\.eyeCareTone, tone)
            .environment(\.iospsInterfaceScale, displaySettings.interfaceScale)
            .environment(\.shiguangbuMotionLevel, motion)
            .environment(\.shiguangbuSoundFeedbackEnabled, displaySettings.interactionSoundEnabled)
            .environment(\.dynamicTypeSize, AppInterfaceScale.dynamicTypeSize(for: displaySettings.interfaceScale))
    }

    @ViewBuilder
    private var mainContent: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let date = displaySettings.autoScheduleByLocalTime ? context.date : Date.now
            let tone = displaySettings.resolvedTone(at: date)
            let scheme = resolvedPreferredColorScheme(at: date)
            MainWindow(
                photoMemories: photoMemories,
                photoMovie: photoMovie,
                editor: editor,
                birthday: birthday,
                celebration: celebration,
                appDelegate: appDelegate,
                compositorRecovery: compositorRecovery,
                displaySettings: displaySettings,
                assetLibrary: assetLibrary,
                largeText: Self.prefersLargeText()
            )
            .preferredColorScheme(scheme)
            .environment(\.eyeCareTone, tone)
            .environment(\.iospsInterfaceScale, displaySettings.interfaceScale)
            .environment(\.shiguangbuSoundFeedbackEnabled, displaySettings.interactionSoundEnabled)
            .environment(\.dynamicTypeSize, AppInterfaceScale.dynamicTypeSize(for: displaySettings.interfaceScale))
        }
    }

    private func resolvedPreferredColorScheme(at date: Date) -> ColorScheme? {
        if let override = displaySettings.preferredColorScheme(at: date) {
            return override
        }
        #if DEBUG
        if let appearance = ProcessInfo.processInfo.environment["IOSPS_TEST_APPEARANCE"] {
            return appearance == "dark" ? .dark : .light
        }
        #endif
        return nil
    }

    private static func makeDisplaySettings() -> AppDisplaySettings {
        #if DEBUG
        if let suite = ProcessInfo.processInfo.environment["IOSPS_TEST_DISPLAY_DEFAULTS"],
           let defaults = UserDefaults(suiteName: suite) {
            return AppDisplaySettings(defaults: defaults)
        }
        #endif
        return AppDisplaySettings(defaults: .standard)
    }

    private static func prefersLargeText() -> Bool {
        #if DEBUG
        if ProcessInfo.processInfo.environment["IOSPS_TEST_LARGE_TEXT"] == "1" {
            return true
        }
        #endif
        return false
    }

    private static func localDataDirectory() -> URL {
        #if DEBUG
        if let directory = ProcessInfo.processInfo.environment["IOSPS_TEST_VIDEO_DIRECTORY"] {
            return URL(fileURLWithPath: directory, isDirectory: true)
        }
        #endif
        return applicationDirectory
    }

    private static func makeBirthdaySession(localDataDirectory: URL) -> BirthdayHomeSession {
        let wishNotesURL = localDataDirectory
            .appending(path: "WishNotes", directoryHint: .isDirectory)
            .appending(path: "wish-notes.json", directoryHint: .notDirectory)
        #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        if let directory = environment["IOSPS_TEST_GIFT_DIRECTORY"],
           let suite = environment["IOSPS_TEST_GIFT_DEFAULTS"],
           let defaults = UserDefaults(suiteName: suite) {
            let sibling = environment["IOSPS_TEST_GIFT_SIBLING_DIRECTORY"].map {
                URL(fileURLWithPath: $0, isDirectory: true)
            }
            return BirthdayHomeSession(
                directory: URL(fileURLWithPath: directory, isDirectory: true),
                defaults: defaults,
                fixedDay: environment["IOSPS_TEST_GIFT_DATE"].flatMap { try? LocalDay(isoDate: $0) },
                wishNotesURL: wishNotesURL,
                siblingImportDirectory: sibling
            )
        }
        #endif
        return BirthdayHomeSession(
            directory: applicationDirectory.appending(path: "content/private", directoryHint: .isDirectory),
            wishNotesURL: wishNotesURL,
            bundledDirectory: BirthdayHomeSession.defaultBundledGiftDirectory(),
            siblingImportDirectory: BirthdayHomeSession.defaultSiblingGiftDirectory()
        )
    }
}

@MainActor
final class IOSPSAppDelegate: NSObject, NSApplicationDelegate {
    private let compositorWorkspaces = NSHashTable<ProjectWorkspace>.weakObjects()
    private var observesCompositorMenus = false
    var compositorRecovery: CompositorWorkspaceRecovery?
    var hasPendingDraftFlush: (@MainActor () -> Bool)?
    var flushBeforeTermination: (@MainActor () async -> Bool)?

    func registerCompositorWorkspace(_ workspace: ProjectWorkspace) {
        if !observesCompositorMenus {
            observesCompositorMenus = true
            for name in [NSMenu.didAddItemNotification, NSMenu.didBeginTrackingNotification] {
                NotificationCenter.default.addObserver(self, selector: #selector(refreshCompositorMenuAccessibility(_:)),
                                                       name: name, object: nil)
            }
            CompositorMenuAccessibility.refresh()
        }
        compositorWorkspaces.add(workspace)
    }

    @objc private func refreshCompositorMenuAccessibility(_ notification: Notification) {
        CompositorMenuAccessibility.refresh()
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let workspaces = compositorWorkspaces.allObjects
        let flush = flushBeforeTermination
        guard !workspaces.isEmpty || (hasPendingDraftFlush?() == true && flush != nil) else {
            return .terminateNow
        }
        Task { @MainActor in
            if let compositorRecovery {
                for workspace in workspaces {
                    guard await workspace.prepareForDraftShutdown() else {
                        compositorRecovery.noteBusyWorkspace()
                        sender.reply(toApplicationShouldTerminate: false)
                        return
                    }
                }
                guard await compositorRecovery.flush() else {
                    sender.reply(toApplicationShouldTerminate: false)
                    return
                }
            }
            if let flush, await flush() == false {
                sender.reply(toApplicationShouldTerminate: false)
                return
            }
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}

private struct AboutCommands: Commands {
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("关于拾光簿") { openWindow(id: "about") }
        }
    }
}

private struct MainWindow: View {
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.eyeCareTone) private var eyeCareTone
    @Environment(\.openWindow) private var openWindow
    let photoMemories: PhotoMemorySession
    let photoMovie: PhotoMovieSession
    let editor: EditorState
    let birthday: BirthdayHomeSession
    let celebration: BirthdayCelebrationPanel
    let appDelegate: IOSPSAppDelegate
    let compositorRecovery: CompositorWorkspaceRecovery
    @Bindable var displaySettings: AppDisplaySettings
    let assetLibrary: StudioAssetLibrary
    let largeText: Bool
    @State private var compositorWorkspace: ProjectWorkspace?
    @State private var pageSelection = MainNavigationPage.birthday
    @State private var showsSettings = false
    @State private var showsAssetLibrary = false
    @State private var showsGlobalSearch = false
    @State private var open3DBoxRequest = 0
    @State private var assetLibraryCategory: StudioAssetCategory = .stickers
    @State private var quickSaveTemplateSource: MainNavigationPage?
    @State private var quickSaveTemplateName = ""
    @State private var pendingAssetLibraryAfterQuickSave = false
    @State private var showsEasterEggNotice = false
    @State private var selectedEggSlipIndex = 0
    @State private var eggFlipDegrees: Double = 0
    @State private var showsWishNotesSheet = false
    @State private var wishNoteDraft = ""
    @State private var eggTrigger = EasterEggTrigger()
    @State private var eggFocusRequest = 0
    @State private var titleFocusRequest = 0
    @State private var checkedFirstLaunch = false
    @Namespace private var navCapsuleNamespace

    private var systemPrefersReducedMotion: Bool {
        #if DEBUG
        if let fixture = ProcessInfo.processInfo.environment["IOSPS_TEST_GIFT_REDUCE_MOTION"] {
            return fixture == "1"
        }
        #endif
        return systemReduceMotion
    }

    private var effectiveMotionLevel: MotionLevel {
        displaySettings.resolvedMotionLevel(systemReduceMotion: systemPrefersReducedMotion)
    }

    private var prefersReducedMotion: Bool {
        effectiveMotionLevel == .staticEyeCare
    }

    var body: some View {
        ZStack {
            if showsSettings {
                AppSettingsView(
                    displaySettings: displaySettings,
                    birthday: birthday,
                    assetLibrary: assetLibrary,
                    systemReduceMotionActive: systemPrefersReducedMotion,
                    onOpenAssetLibrary: {
                        showsSettings = false
                        openAssetLibrary(for: pageSelection)
                    },
                    onOpenAbout: { openWindow(id: "about") },
                    onClose: { showsSettings = false }
                )
                .id("settings")
                .transition(prefersReducedMotion ? .identity : .opacity)
            } else {
                page
                    .id(pageSelection)
                    .transition(prefersReducedMotion ? .identity : .opacity)
            }
        }
        .animation(ShiguangbuMotion.moduleGlide(for: effectiveMotionLevel), value: pageSelection)
        .animation(ShiguangbuMotion.tactileSnap(for: effectiveMotionLevel), value: showsSettings)
        .environment(\.shiguangbuMotionLevel, effectiveMotionLevel)
        .background {
            if let compositorWorkspace {
                ProjectWindowBridge(workspace: compositorWorkspace, showsEditor: !showsSettings && pageSelection == .photo)
                    .frame(width: 0, height: 0)
            }
        }
        .onAppear {
            appDelegate.hasPendingDraftFlush = {
                photoMemories.hasInFlightPublication || editor.hasPendingDraft
            }
            appDelegate.flushBeforeTermination = {
                await photoMemories.waitForInFlightPublications()
                return !editor.hasPendingDraft || editor.flushDraft()
            }
        }
        .task {
            guard !checkedFirstLaunch else { return }
            checkedFirstLaunch = true
            let workspace = ProjectWorkspace()
            let memories = photoMemories
            workspace.onSubstantiveProjectSaved = { [weak memories] event in
                _ = memories?.handleProjectSaved(event)
            }
            compositorRecovery.register(workspace)
            appDelegate.compositorRecovery = compositorRecovery
            appDelegate.registerCompositorWorkspace(workspace)
            compositorWorkspace = workspace
            await compositorRecovery.restoreOnce(in: workspace)
            await photoMemories.reload()
            if let day = birthday.day(), birthday.shouldPresentAutomatically(on: day), presentCelebration() {
                birthday.recordAutomaticPresentation(on: day)
            }
        }
        .onChange(of: pageSelection) { oldPage, newPage in
            guard oldPage != newPage else { return }
            pauseInactiveModules(leaving: oldPage)
            if newPage == .birthday {
                titleFocusRequest += 1
            }
        }
        .onChange(of: compositorWorkspace?.draftRevisions) { _, _ in scheduleCompositorDraft() }
        .onChange(of: compositorWorkspace?.selectedID) { _, _ in scheduleCompositorDraft() }
        .onChange(of: compositorWorkspace?.canCaptureDrafts) { _, ready in
            if ready == true { scheduleCompositorDraft() }
        }
        .onDisappear {
            pauseInactiveModules(leaving: pageSelection)
            scheduleCompositorDraft()
        }
        .onChange(of: assetLibrary.revision) { _, _ in
            photoMovie.setExtraTemplates(assetLibrary.extraMovieDescriptors)
        }
        .focusedSceneValue(\.birthdayActions, BirthdayActions(
            openEgg: openEasterEgg,
            openWishNotes: openWishNotes,
            enterFullscreenCelebration: enterFullscreenCelebration,
            replay: replay,
            importGiftFolder: { Task { await pickAndImportGiftFolder() } },
            canReplay: !showsSettings && pageSelection == .birthday && birthday.day().map { birthday.metrics(on: $0).isBirthday } == true
        ))
        .focusedSceneValue(\.studioWindowActions, StudioWindowActions(
            openSettings: { showsSettings = true },
            openAssetLibrary: { openAssetLibrary(for: pageSelection) },
            openGlobalSearch: { showsGlobalSearch = true }
        ))
        .sheet(isPresented: $showsEasterEggNotice, onDismiss: { eggFocusRequest += 1 }) {
            eggSheet
                .environment(\.shiguangbuMotionLevel, effectiveMotionLevel)
        }
        .sheet(isPresented: $showsWishNotesSheet, onDismiss: { titleFocusRequest += 1 }) {
            wishNotesSheet
                .environment(\.shiguangbuMotionLevel, effectiveMotionLevel)
        }
        .sheet(isPresented: $showsAssetLibrary) {
            assetLibrarySheet
                .environment(\.shiguangbuMotionLevel, effectiveMotionLevel)
        }
        .sheet(isPresented: $showsGlobalSearch) {
            globalSearchSheet
                .environment(\.shiguangbuMotionLevel, effectiveMotionLevel)
        }
        .sheet(item: $quickSaveTemplateSource, onDismiss: {
            if pendingAssetLibraryAfterQuickSave {
                pendingAssetLibraryAfterQuickSave = false
                showsAssetLibrary = true
            }
        }) { sourcePage in
            quickSaveTemplateSheet(for: sourcePage)
        }
        .toolbar { navigationToolbar }
    }

    @ViewBuilder
    private var page: some View {
        switch pageSelection {
        case .memories:
            PhotoMemoryTimelineView(
                session: photoMemories,
                largeText: largeText,
                onGoToEditor: {
                    photoMemories.closeDetail()
                    navigate(to: .photo)
                },
                onContinueEditing: { reference in
                    photoMemories.closeDetail()
                    navigate(to: .photo)
                    Task {
                        if let compositorWorkspace {
                            _ = await compositorWorkspace.open(reference.fileURL)
                        }
                    }
                },
                onMakeMovie: { media, title in
                    photoMemories.closeDetail()
                    _ = photoMovie.addPreparedPhoto(media, name: title)
                    navigate(to: .movie)
                },
                onSendToEditor: { media, title in
                    photoMemories.closeDetail()
                    Task {
                        await editor.restoreDraft()
                        await editor.appendPhoto(media, name: title)
                        navigate(to: .video)
                    }
                },
                onMakeMovieBatch: { items in
                    photoMemories.closeDetail()
                    _ = photoMovie.addPreparedPhotos(items.map { ($0.media, $0.title) })
                    navigate(to: .movie)
                },
                onSendToEditorBatch: { items in
                    photoMemories.closeDetail()
                    Task {
                        await editor.restoreDraft()
                        await editor.appendPhotos(items.map { ($0.media.id, $0.media.sourceURL, $0.title) })
                        navigate(to: .video)
                    }
                }
            )
        case .photo:
            if let compositorWorkspace {
                ProjectWorkspaceView(
                    workspace: compositorWorkspace,
                    recovery: compositorRecovery,
                    onOpenAssetLibrary: { openAssetLibrary(for: .photo) },
                    onSaveAsTemplate: { openQuickSaveTemplate(for: .photo) }
                )
            } else {
                ProgressView("正在准备修图工作区…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(StudioPalette.surface(for: eyeCareTone))
                    .environment(\.colorScheme, .dark)
            }
        case .movie:
            PhotoMovieView(
                session: photoMovie,
                onSendToEditor: {
                    photoMovie.pausePreview()
                    Task {
                        await editor.restoreDraft()
                        await editor.appendPhotos(photoMovie.photos.map { ($0.id, $0.sourceURL, $0.name) })
                        navigate(to: .video)
                    }
                },
                onSendExportedMovieToEditor: { exportedURL in
                    photoMovie.pausePreview()
                    Task {
                        await editor.restoreDraft()
                        if let task = editor.importURLs([exportedURL]) {
                            await task.value
                        }
                        navigate(to: .video)
                    }
                },
                onOpenAssetLibrary: { openAssetLibrary(for: .movie) },
                onSaveAsTemplate: { openQuickSaveTemplate(for: .movie) }
            )
        case .video:
            NovaCutWorkspaceView(
                editor: editor,
                filters: assetLibrary.videoFilterChoices,
                appearance: .init(
                    surface: StudioPalette.surface(for: eyeCareTone),
                    panel: StudioPalette.panel(for: eyeCareTone),
                    canvas: StudioPalette.canvas,
                    accent: StudioPalette.accent,
                    action: StudioPalette.action,
                    reducedMotion: prefersReducedMotion
                ),
                interfaceScale: $displaySettings.interfaceScale,
                onOpenAssetLibrary: { openAssetLibrary(for: .video) },
                onSaveAsTemplate: { openQuickSaveTemplate(for: .video) }
            )
            .environment(\.colorScheme, .dark)
        case .birthday:
            TimelineView(.periodic(from: .now, by: 60)) { context in
                greeting(at: context.date)
            }
            .onAppear {
                if pageSelection == .birthday {
                    birthday.playHomeMusicIfEnabled()
                }
            }
        }
    }

    private func scheduleCompositorDraft() {
        if let compositorWorkspace {
            compositorRecovery.schedule(from: compositorWorkspace)
        }
    }

    private func pauseInactiveModules(leaving page: MainNavigationPage) {
        switch page {
        case .birthday:
            birthday.stopAudio()
        case .movie:
            photoMovie.pausePreview()
        case .video:
            editor.pause()
        case .memories, .photo:
            break
        }
    }

    private func greeting(at date: Date) -> BirthdayGreetingView {
        let today = birthday.day(at: date)
        let metrics = today.map { birthday.metrics(on: $0) }
        let audio = birthday.audioStatus
        return BirthdayGreetingView(
            wishes: birthday.wishes,
            birthday: birthday.birthday,
            metrics: metrics,
            configurationFailed: birthday.reloadFailed,
            onEasterEgg: countEggTap,
            openAccessibleEgg: openEasterEgg,
            replayCelebration: replay,
            onEnterFullscreenCelebration: enterFullscreenCelebration,
            onOpenWishNotes: openWishNotes,
            wishNoteCount: birthday.wishNotes.count,
            enableCandleInteraction: true,
            reduceMotionOverride: prefersReducedMotion,
            audio: audio,
            onToggleAudio: birthday.toggleAudio,
            onReplayAudio: birthday.replayAudio,
            homeMusicAutoplay: audio.isAvailable && !audio.isCustomAudio ? Binding(
                get: { birthday.homeMusicAutoplay },
                set: { birthday.setHomeMusicAutoplay($0) }
            ) : nil,
            onSelectDestination: { destination in
                navigate(to: MainNavigationPage(homeDestination: destination))
            },
            eggFocusRequest: eggFocusRequest,
            titleFocusRequest: titleFocusRequest,
            enableIntroCurtain: !prefersReducedMotion && !celebration.isPresented,
            open3DBoxRequest: open3DBoxRequest
        )
    }

    private var globalSearchSheet: some View {
        let catalog = GlobalSearchEngine.buildCatalog(
            memories: photoMemories.items,
            favoriteMemoryIDs: photoMemories.favoriteMemoryIDs,
            assetLibrary: assetLibrary
        )
        return GlobalSearchPaletteView(
            catalog: catalog,
            onSelect: handleGlobalSearchAction,
            onDismiss: { showsGlobalSearch = false }
        )
    }

    private func handleGlobalSearchAction(_ action: GlobalSearchResult.Action) {
        switch action {
        case .openPage(let target):
            navigate(to: target)
        case .open3DKeepsakeBox:
            navigate(to: .birthday)
            open3DBoxRequest += 1
        case .openFullscreenCelebration:
            enterFullscreenCelebration()
        case .openEasterEgg:
            openEasterEgg()
        case .openWishNotes:
            openWishNotes()
        case .openMemory(let id):
            navigate(to: .memories)
            photoMemories.openDetail(id: id)
        case .openAssetCategory(let category):
            assetLibraryCategory = category
            showsAssetLibrary = true
        case .openSettings:
            showsSettings = true
        case .setEyeCare(let mode):
            displaySettings.autoScheduleByLocalTime = false
            displaySettings.eyeCareMode = mode
        case .setMotionLevel(let level):
            displaySettings.motionLevel = level
        case .setScale(let scale):
            displaySettings.interfaceScale = scale
        case .openAbout:
            openWindow(id: "about")
        }
    }

    private var eggSheet: some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, eyeCareTone: eyeCareTone)
        let slips = birthday.easterEggSlips
        let currentIndex = min(max(0, selectedEggSlipIndex), max(0, slips.count - 1))
        let slip = slips[currentIndex]

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                HStack(spacing: 7) {
                    Image(systemName: "seal.fill")
                        .font(.subheadline)
                        .foregroundStyle(palette.goldLeaf)
                        .accessibilityHidden(true)
                    Text("生日彩蛋 · 悄悄话签")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(palette.ink)
                        .accessibilityAddTraits(.isHeader)
                }
                Spacer()
                KineticNumberText(
                    "第 \(currentIndex + 1) / \(slips.count) 签",
                    font: .caption.weight(.semibold),
                    color: palette.accent
                )
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(palette.surfaceTint, in: Capsule())
                .accessibilityIdentifier("birthday-egg-counter")
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(verbatim: slip.title)
                        .font(.headline)
                        .foregroundStyle(palette.accent)
                        .accessibilityIdentifier("birthday-egg-slip-title")
                    Spacer()
                    Text(String(format: "SLIP %02d", currentIndex + 1))
                        .font(.caption2.monospaced())
                        .foregroundStyle(palette.goldLeaf)
                }
                ScrollView {
                    Text(verbatim: slip.body)
                        .foregroundStyle(palette.ink)
                        .lineSpacing(5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier(slip.isCustom ? "birthday-easter-egg-message" : "birthday-egg-default-body")
                }
                .frame(idealHeight: 100, maxHeight: 204)
            }
            .padding(16)
            .background(palette.paper, in: RoundedRectangle(cornerRadius: 15))
            .overlay {
                RoundedRectangle(cornerRadius: 15)
                    .strokeBorder(palette.goldLeaf.opacity(0.42), lineWidth: 1.1)
                    .allowsHitTesting(false)
            }
            .shadow(color: palette.shadow, radius: 10, x: 0, y: 4)
            .rotation3DEffect(
                .degrees(prefersReducedMotion ? 0 : eggFlipDegrees),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.55
            )

            if !slip.isCustom {
                Text("当前展示通用悄悄话签；添加本地素材后，可从「生日」菜单重新加载专属彩蛋。")
                    .font(.caption)
                    .foregroundStyle(palette.secondaryInk)
                    .accessibilityIdentifier("birthday-easter-egg-notice")
            }

            HStack(spacing: 10) {
                if slips.count > 1 {
                    Button("上一签", systemImage: "chevron.left") {
                        flipEggSlip(to: (currentIndex - 1 + slips.count) % slips.count, direction: -1)
                    }
                    .accessibilityIdentifier("birthday-egg-prev")
                    Button("下一签", systemImage: "chevron.right") {
                        flipEggSlip(to: (currentIndex + 1) % slips.count, direction: 1)
                    }
                    .accessibilityIdentifier("birthday-egg-next")
                }
                Spacer()
                Button("好") { showsEasterEggNotice = false }
                    .buttonStyle(.borderedProminent)
                    .tint(palette.buttonTint)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("birthday-easter-egg-dismiss")
            }
        }
        .padding(22)
        .frame(width: 440)
        .background { ArchivalPaperBackdrop() }
    }

    private func flipEggSlip(to nextIndex: Int, direction: Double) {
        AtelierSoundFeedback.play(.chapterTick, enabled: displaySettings.interactionSoundEnabled, mutedByActivePlayback: birthday.audioStatus.isPlaying)
        guard !prefersReducedMotion else {
            selectedEggSlipIndex = nextIndex
            return
        }
        withAnimation(.easeIn(duration: 0.12)) {
            eggFlipDegrees = direction * 14
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(110))
            selectedEggSlipIndex = nextIndex
            eggFlipDegrees = -direction * 14
            withAnimation(ShiguangbuMotion.ceremonialUnfold(for: effectiveMotionLevel)) {
                eggFlipDegrees = 0
            }
        }
    }

    private var wishNotesSheet: some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, eyeCareTone: eyeCareTone)
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 7) {
                        Capsule()
                            .fill(LinearGradient(colors: [palette.goldLeaf, palette.copperGlow], startPoint: .leading, endPoint: .trailing))
                            .frame(width: 18, height: 3)
                            .accessibilityHidden(true)
                        Text("我的心愿便签")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(palette.ink)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("birthday-wish-title")
                    }
                    Text("所有心愿仅离线保存在这台 Mac 本地暖纸墙中，重启后自动保留。")
                        .font(.caption)
                        .foregroundStyle(palette.secondaryInk)
                }
                Spacer()
                Button("关闭") { showsWishNotesSheet = false }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("birthday-wish-close")
            }

            HStack(spacing: 8) {
                TextField("写下今年的小心愿或想记住的一句话…", text: $wishNoteDraft)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("birthday-wish-input")
                    .onSubmit(saveWishDraft)
                Button("保存心愿", action: saveWishDraft)
                    .buttonStyle(.borderedProminent)
                    .tint(palette.buttonTint)
                    .disabled(wishNoteDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("birthday-wish-save")
            }

            if let error = birthday.wishNoteError {
                Text(verbatim: error)
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            if birthday.wishNotes.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "note.text")
                        .font(.title2)
                        .foregroundStyle(palette.accent)
                        .accessibilityHidden(true)
                    Text("还没有心愿便签，写下第一条吧。")
                        .font(.subheadline)
                        .foregroundStyle(palette.secondaryInk)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
                .background(palette.paper, in: RoundedRectangle(cornerRadius: 14))
                .overlay {
                    RoundedRectangle(cornerRadius: 14)
                        .strokeBorder(palette.border, lineWidth: 1)
                }
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        ForEach(Array(birthday.wishNotes.enumerated()), id: \.element.id) { index, note in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Circle()
                                        .fill(palette.goldLeaf)
                                        .frame(width: 6, height: 6)
                                        .accessibilityHidden(true)
                                    Text(note.createdAt.formatted(date: .numeric, time: .shortened))
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(palette.secondaryInk)
                                    Spacer()
                                    Button("删除", role: .destructive) {
                                        AtelierSoundFeedback.play(.tap, enabled: displaySettings.interactionSoundEnabled)
                                        if let anim = ShiguangbuMotion.cardExtract(for: effectiveMotionLevel) {
                                            withAnimation(anim) { birthday.deleteWishNote(id: note.id) }
                                        } else {
                                            birthday.deleteWishNote(id: note.id)
                                        }
                                    }
                                    .buttonStyle(.borderless)
                                    .controlSize(.mini)
                                    .accessibilityIdentifier("birthday-wish-delete-\(index)")
                                }
                                Text(verbatim: note.text)
                                    .font(.subheadline)
                                    .foregroundStyle(palette.ink)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .accessibilityIdentifier("birthday-wish-row-\(index)")
                            }
                            .padding(11)
                            .background(palette.paper, in: RoundedRectangle(cornerRadius: 12))
                            .overlay {
                                RoundedRectangle(cornerRadius: 12)
                                    .strokeBorder(palette.border, lineWidth: 1)
                            }
                            .shadow(color: palette.shadow, radius: 5, x: 0, y: 2)
                            .transition(prefersReducedMotion ? .identity : .scale(scale: 0.92).combined(with: .opacity))
                        }
                    }
                    .animation(ShiguangbuMotion.cardExtract(for: effectiveMotionLevel), value: birthday.wishNotes.map(\.id))
                    .padding(.vertical, 2)
                }
                .frame(minHeight: 150, maxHeight: 260)
            }
        }
        .padding(22)
        .frame(width: 500)
        .background { ArchivalPaperBackdrop() }
    }

    private var assetLibrarySheet: some View {
        StudioAssetLibraryView(
            library: assetLibrary,
            initialCategory: assetLibraryCategory,
            activeModuleName: pageSelection.title,
            canSaveCurrentWork: canSaveCurrentModuleTemplate(for: pageSelection),
            onApplySticker: { sticker in
                applyStickerFromLibrary(sticker)
            },
            onApplyLUT: { lut in
                applyLUTFromLibrary(lut)
            },
            onApplyEffect: { preset in
                applyEffectFromLibrary(preset)
            },
            onApplyPhotoTemplate: { template in
                applyPhotoTemplateFromLibrary(template)
            },
            onApplyMovieTemplate: { template in
                applyMovieTemplateFromLibrary(template)
            },
            onApplyVideoTemplate: { template in
                applyVideoTemplateFromLibrary(template)
            },
            onSaveCurrentTemplate: { name in
                saveCurrentModuleTemplate(for: pageSelection, named: name)
            },
            onClose: { showsAssetLibrary = false }
        )
    }

    private func quickSaveTemplateSheet(for sourcePage: MainNavigationPage) -> some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, surface: .gallery, eyeCareTone: eyeCareTone)
        return VStack(alignment: .leading, spacing: 14) {
            Text("将当前「\(sourcePage.title)」存为可复用模板")
                .font(.title3.weight(.semibold))
                .foregroundStyle(palette.ink)
                .accessibilityAddTraits(.isHeader)
            Text("保存后重启应用仍可在「素材与模板库」中找到并套用到新工程；模板仅保留参数与素材占位，绝不包含原工程路径或个人媒体。")
                .font(.caption)
                .foregroundStyle(palette.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
            TextField("输入模板名称…", text: $quickSaveTemplateName)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("quick-save-template-name")
            HStack {
                Spacer()
                Button("取消") { quickSaveTemplateSource = nil }
                    .keyboardShortcut(.cancelAction)
                Button("保存模板") {
                    let message = saveCurrentModuleTemplate(for: sourcePage, named: quickSaveTemplateName)
                    if message != nil {
                        assetLibraryCategory = defaultTemplateCategory(for: sourcePage)
                        pendingAssetLibraryAfterQuickSave = true
                    }
                    quickSaveTemplateSource = nil
                }
                .buttonStyle(.borderedProminent)
                .tint(palette.buttonTint)
                .disabled(quickSaveTemplateName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityIdentifier("quick-save-template-confirm")
            }
        }
        .padding(20)
        .frame(width: 440)
        .background { WarmAlbumBackdrop(surface: .gallery) }
    }

    @ToolbarContentBuilder
    private var navigationToolbar: some ToolbarContent {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, eyeCareTone: eyeCareTone)
        ToolbarItem(placement: .principal) {
            HStack(spacing: 2) {
                ForEach(MainNavigationPage.allCases) { item in
                    let active = !showsSettings && pageSelection == item
                    Button {
                        navigate(to: item)
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: item.symbolName)
                                .font(.system(size: 11, weight: .semibold))
                                .frame(width: 13)
                                .foregroundStyle(active ? palette.navigationAccent : palette.secondaryInk)
                            Text(verbatim: item.title)
                                .font(.system(size: 12, weight: active ? .semibold : .medium))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 5)
                        .foregroundStyle(active ? palette.navigationInk : palette.ink)
                        .background {
                            if active {
                                Capsule()
                                    .fill(palette.navigationSelection)
                                    .overlay {
                                        Capsule()
                                            .strokeBorder(palette.copperGlow.opacity(0.45), lineWidth: 0.75)
                                    }
                                    .matchedGeometryEffect(id: "nav-active-capsule", in: navCapsuleNamespace)
                            }
                        }
                        .contentShape(Capsule())
                    }
                    .buttonStyle(TactilePressButtonStyle(motionLevel: effectiveMotionLevel))
                    .accessibilityLabel(Text(item.title))
                    .accessibilityAddTraits(active ? .isSelected : [])
                    .accessibilityIdentifier(item.accessibilityIdentifier)
                    .help(Text(item.title))
                }
            }
            .fixedSize(horizontal: true, vertical: false)
            .padding(2)
            .background(palette.navigationRail, in: Capsule())
            .overlay {
                Capsule()
                    .strokeBorder(palette.subtleBorder, lineWidth: 1)
                    .allowsHitTesting(false)
            }
            .animation(ShiguangbuMotion.tactileSnap(for: effectiveMotionLevel), value: pageSelection)
            .animation(ShiguangbuMotion.tactileSnap(for: effectiveMotionLevel), value: showsSettings)
        }

        ToolbarItem(placement: .primaryAction) {
            HStack(spacing: 1) {
                Button {
                    AtelierSoundFeedback.play(.tap, enabled: displaySettings.interactionSoundEnabled)
                    showsGlobalSearch = true
                } label: {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11.5, weight: .semibold))
                        .frame(width: 24, height: 22)
                        .foregroundStyle(showsGlobalSearch ? palette.navigationAccent : palette.ink)
                        .background(showsGlobalSearch ? palette.navigationSelection : Color.clear, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("拾光目录检索")
                .accessibilityIdentifier("global-search-entry")
                .help("拾光目录检索 (⌘K)")

                Button {
                    AtelierSoundFeedback.play(.tap, enabled: displaySettings.interactionSoundEnabled)
                    openAssetLibrary(for: pageSelection)
                } label: {
                    Image(systemName: "square.grid.2x2")
                        .font(.system(size: 11.5, weight: .semibold))
                        .frame(width: 24, height: 22)
                        .foregroundStyle(palette.ink)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("素材库")
                .accessibilityIdentifier("asset-library-entry")
                .help("打开素材与模板库 (⌘⇧L)")

                Button {
                    AtelierSoundFeedback.play(.tap, enabled: displaySettings.interactionSoundEnabled)
                    if let anim = ShiguangbuMotion.tactileSnap(for: effectiveMotionLevel) {
                        withAnimation(anim) { showsSettings.toggle() }
                    } else {
                        showsSettings.toggle()
                    }
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 11.5, weight: .semibold))
                        .frame(width: 24, height: 22)
                        .foregroundStyle(showsSettings ? palette.navigationAccent : palette.ink)
                        .background(
                            showsSettings ? palette.navigationSelection : Color.clear,
                            in: Capsule()
                        )
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("设置")
                .accessibilityAddTraits(showsSettings ? .isSelected : [])
                .accessibilityIdentifier("settings-entry")
                .help("护眼、全局缩放与动效设置 (⌘,)")
            }
            .fixedSize(horizontal: true, vertical: false)
            .padding(2)
            .background(palette.navigationRail, in: Capsule())
            .overlay {
                Capsule()
                    .strokeBorder(palette.subtleBorder, lineWidth: 1)
                    .allowsHitTesting(false)
            }
        }
    }

    private func navigate(to target: MainNavigationPage) {
        eggTrigger = EasterEggTrigger()
        AtelierSoundFeedback.play(
            .tap,
            enabled: displaySettings.interactionSoundEnabled,
            mutedByActivePlayback: birthday.audioStatus.isPlaying || photoMovie.isPlaying || editor.isPlaybackActive
        )
        if showsSettings {
            if let anim = ShiguangbuMotion.tactileSnap(for: effectiveMotionLevel) {
                withAnimation(anim) { showsSettings = false }
            } else {
                showsSettings = false
            }
        }
        if target == .memories, pageSelection != .memories {
            photoMemories.closeDetail()
        }
        guard pageSelection != target else { return }
        pauseInactiveModules(leaving: pageSelection)
        if let anim = ShiguangbuMotion.moduleGlide(for: effectiveMotionLevel) {
            withAnimation(anim) { pageSelection = target }
        } else {
            pageSelection = target
        }
    }

    private func defaultCategory(for page: MainNavigationPage) -> StudioAssetCategory {
        switch page {
        case .photo: .stickers
        case .movie: .movieTemplates
        case .video: .videoTemplates
        case .birthday, .memories: .stickers
        }
    }

    private func defaultTemplateCategory(for page: MainNavigationPage) -> StudioAssetCategory {
        switch page {
        case .photo: .photoTemplates
        case .movie: .movieTemplates
        case .video: .videoTemplates
        case .birthday, .memories: .photoTemplates
        }
    }

    private func openAssetLibrary(for page: MainNavigationPage) {
        assetLibraryCategory = defaultCategory(for: page)
        showsAssetLibrary = true
    }

    private func openQuickSaveTemplate(for page: MainNavigationPage) {
        quickSaveTemplateName = "\(page.title)自定模板"
        quickSaveTemplateSource = page
    }

    private func canSaveCurrentModuleTemplate(for page: MainNavigationPage) -> Bool {
        switch page {
        case .photo:
            compositorWorkspace?.current.session.document != nil
        case .movie:
            photoMovie.effectiveTemplate != nil
        case .video:
            true
        case .birthday, .memories:
            false
        }
    }

    private func applyStickerFromLibrary(_ sticker: StudioStickerAsset) -> String? {
        guard !sticker.isBrokenReference, let url = sticker.fileURL else {
            return "无法应用贴纸「\(sticker.name)」：贴纸文件已缺失。"
        }
        guard let workspace = compositorWorkspace else {
            return "修图工作区仍在准备中，请稍候重试。"
        }
        guard workspace.current.session.document != nil else {
            return "请先在「修图」中选取照片或新建画布，再添加贴纸。"
        }
        if pageSelection != .photo {
            navigate(to: .photo)
        }
        guard workspace.current.session.insertExternalSticker(at: url, displayName: sticker.name) != nil else {
            return "无法添加贴纸「\(sticker.name)」，请检查当前图层是否处于可编辑状态。"
        }
        showsAssetLibrary = false
        return "已将贴纸「\(sticker.name)」添加到当前修图画布。"
    }

    private func applyLUTFromLibrary(_ lut: StudioLUTAsset) -> String? {
        guard !lut.isBrokenReference else {
            return "无法应用滤镜「\(lut.name)」：滤镜文件已缺失。"
        }
        switch pageSelection {
        case .movie:
            photoMovie.applyLUTFilter(id: lut.id)
            showsAssetLibrary = false
            return "已将滤镜「\(lut.name)」应用到回忆短片。"
        case .video:
            guard let ref = lut.videoLUTReference else {
                return "无法解析视频滤镜「\(lut.name)」的文件引用。"
            }
            if editor.applyLUTReference(ref) {
                showsAssetLibrary = false
                return "已将滤镜「\(lut.name)」应用到当前剪辑片段。"
            }
            return editor.status
        case .photo, .birthday, .memories:
            guard let workspace = compositorWorkspace, workspace.current.session.document != nil else {
                return "请先在「修图」打开照片，或切换到「回忆短片 / 视频剪辑」后再应用滤镜。"
            }
            if pageSelection != .photo {
                navigate(to: .photo)
            }
            if workspace.current.session.applyLUTAsset(id: lut.id, name: lut.name, url: lut.fileURL) != nil {
                showsAssetLibrary = false
                return "已将滤镜「\(lut.name)」添加到修图调色图层。"
            }
            return "无法应用滤镜「\(lut.name)」，请确认当前没有正在进行的弹窗编辑。"
        }
    }

    private func applyEffectFromLibrary(_ preset: StudioEffectPreset) -> String? {
        let preferVideo = preset.target == .video || (pageSelection == .video && preset.video != nil)
        if preferVideo, let videoParams = preset.video {
            if pageSelection != .video {
                navigate(to: .video)
            }
            let lutRef = assetLibrary.resolveVideoLUTReference(id: videoParams.lutID)
            if editor.applyVideoEffectPreset(videoParams, lutReference: lutRef) {
                showsAssetLibrary = false
                return "已将剪辑特效预设「\(preset.name)」应用到时间轴。"
            }
            return editor.status
        }
        if preset.photo != nil {
            guard let workspace = compositorWorkspace, workspace.current.session.document != nil else {
                return "请先在「修图」中打开照片，再应用修图特效预设。"
            }
            if pageSelection != .photo {
                navigate(to: .photo)
            }
            if workspace.current.session.applyPhotoEffectPreset(preset, lutResolver: assetLibrary.resolveLUT(id:)) {
                showsAssetLibrary = false
                return "已将修图特效预设「\(preset.name)」应用到当前画布。"
            }
            return "无法应用修图特效预设「\(preset.name)」。"
        }
        return "该特效预设与当前模块不匹配。"
    }

    private func applyPhotoTemplateFromLibrary(_ template: StudioPhotoTemplateDefinition) -> String? {
        guard let workspace = compositorWorkspace else {
            return "修图工作区仍在准备中，请稍候重试。"
        }
        let source = workspace.current.session.cutoutBaseLayer?.asset?.image
        do {
            _ = try workspace.openStudioPhotoTemplate(
                template,
                source: source,
                stickerResolver: assetLibrary.resolveStickerURL(id:),
                lutResolver: assetLibrary.resolveLUT(id:)
            )
            navigate(to: .photo)
            showsAssetLibrary = false
            return "已新建修图模板工程「\(template.name)」。"
        } catch {
            return "无法应用修图模板「\(template.name)」：\(error.localizedDescription)"
        }
    }

    private func applyMovieTemplateFromLibrary(_ template: StudioMovieTemplateDefinition) -> String? {
        photoMovie.setExtraTemplates(assetLibrary.extraMovieDescriptors)
        photoMovie.selectTemplate(id: template.template.id)
        navigate(to: .movie)
        showsAssetLibrary = false
        return "已切换到回忆短片模板「\(template.name)」。"
    }

    private func applyVideoTemplateFromLibrary(_ template: StudioVideoTemplateDefinition) -> String? {
        let lutRef = assetLibrary.resolveVideoLUTReference(id: template.defaultLUTID)
        guard editor.applyVideoTemplate(template, lutReference: lutRef) else {
            return editor.status
        }
        navigate(to: .video)
        showsAssetLibrary = false
        return editor.status
    }

    private func saveCurrentModuleTemplate(for page: MainNavigationPage, named rawName: String) -> String? {
        let cleanName = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else {
            return "请先输入模板名称。"
        }
        do {
            switch page {
            case .photo:
                guard let session = compositorWorkspace?.current.session,
                      let captured = session.captureStudioPhotoTemplate(
                        name: cleanName,
                        stickerIDResolver: assetLibrary.stickerID(forLayerName:)
                      ) else {
                    return "请先在「修图」中打开一张照片或画布，再存为模板。"
                }
                _ = try assetLibrary.savePhotoTemplate(captured)
                return "已将当前修图作品存为模板「\(cleanName)」。"
            case .movie:
                guard let captured = photoMovie.captureCurrentTemplate(name: cleanName) else {
                    return "当前回忆短片模板无效，无法保存。"
                }
                _ = try assetLibrary.saveMovieTemplate(captured)
                photoMovie.setExtraTemplates(assetLibrary.extraMovieDescriptors)
                return "已将当前回忆短片方案存为模板「\(cleanName)」。"
            case .video:
                let captured = editor.captureVideoTemplate(name: cleanName)
                _ = try assetLibrary.saveVideoTemplate(captured)
                return "已将当前视频剪辑方案存为模板「\(cleanName)」。"
            case .birthday, .memories:
                return "请先切换到「修图」「回忆短片」或「视频剪辑」再保存当前作品为模板。"
            }
        } catch {
            return "保存模板失败：\(error.localizedDescription)"
        }
    }

    private func pickAndImportGiftFolder() async {
        let panel = NSOpenPanel()
        panel.title = "选择本地专属生日素材文件夹（content-private）"
        panel.prompt = "导入并生效"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        let response: NSApplication.ModalResponse = if let window = NSApp.keyWindow {
            await panel.beginSheetModal(for: window)
        } else {
            await panel.begin()
        }
        guard response == .OK, let folder = panel.url else { return }
        if birthday.importGiftFolder(from: folder) {
            navigate(to: .birthday)
        }
    }

    private func countEggTap() {
        if eggTrigger.registerTap(at: ContinuousClock.now) {
            openEasterEgg()
        }
    }

    private func openEasterEgg() {
        eggTrigger = EasterEggTrigger()
        selectedEggSlipIndex = 0
        showsEasterEggNotice = true
    }

    private func openWishNotes() {
        birthday.loadWishNotes()
        showsWishNotesSheet = true
    }

    private func saveWishDraft() {
        let perform = {
            if birthday.addWishNote(wishNoteDraft) {
                wishNoteDraft = ""
            }
        }
        AtelierSoundFeedback.play(.confirm, enabled: displaySettings.interactionSoundEnabled)
        if let anim = ShiguangbuMotion.cardExtract(for: effectiveMotionLevel) {
            withAnimation(anim) { perform() }
        } else {
            perform()
        }
    }

    private func enterFullscreenCelebration() {
        guard birthday.canPresentManually() else { return }
        if pageSelection != .birthday {
            pauseInactiveModules(leaving: pageSelection)
        }
        _ = presentCelebration()
    }

    private func replay() {
        guard pageSelection == .birthday, let day = birthday.day(), birthday.metrics(on: day).isBirthday else { return }
        _ = presentCelebration()
    }

    private func presentCelebration() -> Bool {
        let today = birthday.day()
        let metrics = today.map { birthday.metrics(on: $0) }
        return celebration.present(
            wishes: birthday.wishes,
            birthday: birthday.birthday,
            metrics: metrics,
            reduceMotion: prefersReducedMotion,
            eyeCareTone: eyeCareTone,
            preferredColorScheme: displaySettings.preferredColorScheme(),
            birthdaySession: birthday
        ) {
            if pageSelection != .birthday {
                birthday.stopAudio()
            }
            titleFocusRequest += 1
        }
    }
}

private struct BirthdayCommands: Commands {
    @FocusedValue(\.birthdayActions) private var actions
    @FocusedValue(\.compositorWorkspace) private var compositorWorkspace
    let reload: () -> Void

    var body: some Commands {
        CommandMenu("生日") {
            Button("进入全屏生日模式") { actions?.enterFullscreenCelebration() }
                .keyboardShortcut(compositorWorkspace == nil ? KeyboardShortcut("b", modifiers: [.command, .shift]) : nil)
                .disabled(actions == nil)
            Button("重播生日祝福") { actions?.replay() }
                .disabled(actions?.canReplay != true)
            Divider()
            Button("打开彩蛋") { actions?.openEgg() }
                .keyboardShortcut(compositorWorkspace == nil ? KeyboardShortcut("e", modifiers: [.command, .shift]) : nil)
                .disabled(actions == nil)
            Button("我的心愿便签") { actions?.openWishNotes() }
                .disabled(actions == nil)
            Divider()
            Button("从文件夹导入生日素材…") { actions?.importGiftFolder() }
                .disabled(actions == nil)
            Button("重新加载生日素材", action: reload)
        }
    }
}

private struct BirthdayActions {
    let openEgg: () -> Void
    let openWishNotes: () -> Void
    let enterFullscreenCelebration: () -> Void
    let replay: () -> Void
    let importGiftFolder: () -> Void
    let canReplay: Bool
}

private struct BirthdayActionsKey: FocusedValueKey {
    typealias Value = BirthdayActions
}

private struct StudioWindowCommands: Commands {
    @FocusedValue(\.studioWindowActions) private var actions

    var body: some Commands {
        CommandGroup(replacing: .appSettings) {
            Button("设置…") { actions?.openSettings() }
                .keyboardShortcut(",", modifiers: .command)
                .disabled(actions == nil)
        }
        CommandGroup(after: .appSettings) {
            Button("拾光目录检索…") { actions?.openGlobalSearch() }
                .keyboardShortcut("k", modifiers: .command)
                .disabled(actions == nil)
            Button("素材与模板库…") { actions?.openAssetLibrary() }
                .keyboardShortcut("l", modifiers: [.command, .shift])
                .disabled(actions == nil)
        }
    }
}

private struct StudioWindowActions {
    let openSettings: () -> Void
    let openAssetLibrary: () -> Void
    let openGlobalSearch: () -> Void
}

private struct StudioWindowActionsKey: FocusedValueKey {
    typealias Value = StudioWindowActions
}

private extension FocusedValues {
    var birthdayActions: BirthdayActions? {
        get { self[BirthdayActionsKey.self] }
        set { self[BirthdayActionsKey.self] = newValue }
    }

    var studioWindowActions: StudioWindowActions? {
        get { self[StudioWindowActionsKey.self] }
        set { self[StudioWindowActionsKey.self] = newValue }
    }
}
