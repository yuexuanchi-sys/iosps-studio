import AppKit
import BirthdayCore
import DesignSystem
import Foundation
import MediaIO
import SwiftUI

struct PhotoMemoryTimelineView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.eyeCareTone) private var eyeCareTone
    @Environment(\.iospsInterfaceScale) private var interfaceScale
    let session: PhotoMemorySession
    let largeText: Bool
    let onGoToEditor: () -> Void
    let onContinueEditing: (PhotoProjectReference) -> Void
    let onMakeMovie: (ImportedMedia, String) -> Void
    let onSendToEditor: (ImportedMedia, String) -> Void
    let onMakeMovieBatch: ([(media: ImportedMedia, title: String)]) -> Void
    let onSendToEditorBatch: ([(media: ImportedMedia, title: String)]) -> Void

    @FocusState private var focusedMemoryID: ProjectID?

    private var flatIndexByID: [ProjectID: Int] {
        Dictionary(uniqueKeysWithValues: session.items.enumerated().map { ($0.element.id, $0.offset) })
    }

    var body: some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, surface: .gallery, eyeCareTone: eyeCareTone)
        Group {
            if let detail = session.selectedMemory {
                detailView(for: detail, palette: palette)
            } else {
                listView(palette: palette)
            }
        }
        .font(.system(size: largeText ? 18 : AppInterfaceScale.scaledFont(14, by: interfaceScale, minSize: 12, maxSize: 21)))
        .controlSize(largeText || interfaceScale >= 1.25 ? .large : .regular)
        .frame(minWidth: 700, minHeight: 460)
        .background { WarmAlbumBackdrop(surface: .gallery) }
        .task {
            await session.reload()
            restoreListFocus()
        }
        .onChange(of: session.selectedMemoryID) { oldValue, newValue in
            if oldValue != nil, newValue == nil {
                restoreListFocus()
            }
        }
    }

    private func listView(palette: WarmAlbumPalette) -> some View {
        VStack(spacing: 0) {
            listHeader(palette: palette)
            Divider()
            if !session.selectedMemoryIDs.isEmpty {
                batchSelectionBar(palette: palette)
                Divider()
            }
            if session.hasPendingRetries || session.errorMessage != nil {
                errorBanner
                Divider()
            }
            if session.items.isEmpty {
                emptyState(palette: palette)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 18) {
                            ForEach(session.daySections) { section in
                                VStack(alignment: .leading, spacing: 10) {
                                    HStack(spacing: 8) {
                                        Capsule()
                                            .fill(palette.accent)
                                            .frame(width: 14, height: 2)
                                            .accessibilityHidden(true)
                                        Text(verbatim: section.title)
                                            .font(.system(size: largeText ? 21 : 15, weight: .semibold))
                                            .foregroundStyle(palette.secondaryInk)
                                            .accessibilityAddTraits(.isHeader)
                                    }
                                    ForEach(section.items) { item in
                                        let index = flatIndexByID[item.id] ?? 0
                                        memoryRow(item, index: index, palette: palette)
                                            .id(item.id)
                                    }
                                }
                            }
                        }
                        .padding(20)
                    }
                    .onAppear {
                        if let anchor = session.lastOpenedMemoryID {
                            proxy.scrollTo(anchor, anchor: .center)
                        }
                    }
                    .onChange(of: session.selectedMemoryID) { oldValue, newValue in
                        if oldValue != nil, newValue == nil, let anchor = session.lastOpenedMemoryID {
                            proxy.scrollTo(anchor, anchor: .center)
                        }
                    }
                }
            }
        }
    }

    private func listHeader(palette: WarmAlbumPalette) -> some View {
        HStack(spacing: 10) {
            Text("作品回忆")
                .font(.system(size: largeText ? 28 : 22, weight: .semibold, design: .serif))
                .foregroundStyle(palette.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("memories-title")
            if !session.items.isEmpty {
                Text("共 \(session.items.count) 件作品")
                    .font(.subheadline)
                    .foregroundStyle(palette.secondaryInk)
                    .accessibilityIdentifier("memories-count")
            }
            Spacer()
            Button("去修图", action: onGoToEditor)
                .buttonStyle(.borderedProminent)
                .tint(palette.buttonTint)
                .accessibilityIdentifier("memories-header-edit")
            Button("刷新") { Task { await session.reload() } }
                .disabled(session.isBusy)
                .accessibilityIdentifier("memories-refresh")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(palette.paper.opacity(0.82))
    }

    private func batchSelectionBar(palette: WarmAlbumPalette) -> some View {
        let readyInputs = session.selectedMovieInputs
        return HStack(spacing: 10) {
            Text("已选 \(session.selectedMemories.count) 件作品")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(palette.ink)
                .accessibilityIdentifier("memories-selection-count")
            Spacer()
            Button("生成回忆短片", systemImage: "film.stack") {
                onMakeMovieBatch(readyInputs)
                session.clearSelection()
            }
            .buttonStyle(.borderedProminent)
            .tint(palette.buttonTint)
            .disabled(readyInputs.isEmpty)
            .accessibilityIdentifier("memories-batch-make-movie")

            Button("送去剪辑", systemImage: "scissors") {
                onSendToEditorBatch(readyInputs)
                session.clearSelection()
            }
            .buttonStyle(.bordered)
            .disabled(readyInputs.isEmpty)
            .accessibilityIdentifier("memories-batch-send-to-video")

            Button("取消选择") {
                session.clearSelection()
            }
            .buttonStyle(.borderless)
            .accessibilityIdentifier("memories-batch-clear")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 9)
        .background(palette.surfaceTint)
    }

    private var errorBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .accessibilityHidden(true)
            Text(verbatim: session.errorMessage ?? String(localized: "有待重试的回忆更新。"))
                .lineLimit(2)
                .accessibilityIdentifier("memories-error-banner")
            Spacer()
            if session.hasPendingRetries {
                Button("重试更新索引") {
                    Task { _ = await session.retryPendingPublications() }
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("memories-retry-index")
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(Color.orange.opacity(0.12))
    }

    private func emptyState(palette: WarmAlbumPalette) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 38))
                .foregroundStyle(palette.accent)
                .accessibilityHidden(true)
            Text("还没有已保存的修图作品")
                .font(.title3.weight(.semibold))
                .foregroundStyle(palette.ink)
            Text("保存修图工程后，作品会按最近编辑时间自动出现在这里，也可以多选一键生成回忆短片或送去剪辑。")
                .font(.subheadline)
                .foregroundStyle(palette.secondaryInk)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            Button("去修图", action: onGoToEditor)
                .buttonStyle(.borderedProminent)
                .tint(palette.buttonTint)
                .accessibilityIdentifier("memories-go-edit")
        }
        .padding(32)
        .background(palette.paper, in: RoundedRectangle(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(palette.border, lineWidth: 1)
        }
        .shadow(color: palette.shadow, radius: 14, x: 0, y: 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func memoryRow(_ item: ResolvedPhotoMemory, index: Int, palette: WarmAlbumPalette) -> some View {
        let selected = session.isSelected(item.id)
        return HStack(spacing: 12) {
            Button {
                session.toggleSelection(item.id)
            } label: {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18))
                    .foregroundStyle(selected ? palette.accent : palette.secondaryInk.opacity(0.6))
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(selected ? "取消选择 \(item.entry.title)" : "选择 \(item.entry.title)"))
            .accessibilityIdentifier("memory-select-\(index)")

            Button {
                session.openDetail(id: item.id)
            } label: {
                HStack(spacing: 14) {
                    thumbnailView(for: item)
                        .frame(width: largeText ? 112 : 92, height: largeText ? 84 : 68)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: item.entry.title)
                            .font(.system(size: largeText ? 20 : 15, weight: .semibold))
                            .foregroundStyle(palette.ink)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Text("\(item.entry.pixelWidth) × \(item.entry.pixelHeight) 像素 · \(formattedTime(item.entry.savedAt))")
                            .font(.caption)
                            .foregroundStyle(palette.secondaryInk)
                            .monospacedDigit()
                        if let notice = healthNotice(for: item.health) {
                            Label(notice, systemImage: "exclamationmark.circle")
                                .font(.caption)
                                .foregroundStyle(.orange)
                                .lineLimit(2)
                        }
                    }
                    Spacer(minLength: 8)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .focused($focusedMemoryID, equals: item.id)
            .accessibilityLabel(Text("\(item.entry.title)，\(item.entry.pixelWidth) × \(item.entry.pixelHeight) 像素"))
            .accessibilityIdentifier("memory-card-\(index)")

            HStack(spacing: 8) {
                if item.canReopenProject {
                    Button("继续编辑") {
                        onContinueEditing(PhotoProjectReference(projectID: item.id, fileURL: item.projectURL))
                    }
                    .accessibilityIdentifier("memory-row-edit-\(index)")
                } else {
                    Button("重新检查") {
                        Task { await session.reload() }
                    }
                    .accessibilityIdentifier("memory-row-recheck-\(index)")
                }
            }
        }
        .padding(12)
        .background(
            selected ? palette.surfaceTint : (focusedMemoryID == item.id ? palette.paperElevated : palette.paper),
            in: RoundedRectangle(cornerRadius: 14)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(
                    selected || focusedMemoryID == item.id ? palette.accent : palette.border,
                    lineWidth: selected ? 1.5 : 1
                )
        }
        .shadow(color: palette.shadow, radius: 5, x: 0, y: 2)
    }

    private func detailView(for item: ResolvedPhotoMemory, palette: WarmAlbumPalette) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button("返回回忆", systemImage: "chevron.left") {
                    session.closeDetail()
                }
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("memories-back")

                Button("上一张") { session.selectAdjacentDetail(offset: -1) }
                    .disabled(!session.canSelectAdjacentDetail(offset: -1))
                    .accessibilityIdentifier("memories-prev")

                Button("下一张") { session.selectAdjacentDetail(offset: 1) }
                    .disabled(!session.canSelectAdjacentDetail(offset: 1))
                    .accessibilityIdentifier("memories-next")

                Spacer()

                Button("做短片", systemImage: "film.stack") {
                    if let media = item.movieMedia {
                        onMakeMovie(media, item.entry.title)
                    }
                }
                .disabled(item.movieMedia == nil)
                .accessibilityIdentifier("memories-make-movie")

                Button("送去剪辑", systemImage: "scissors") {
                    if let media = item.movieMedia { onSendToEditor(media, item.entry.title) }
                }
                .disabled(item.movieMedia == nil)
                .accessibilityIdentifier("memories-send-to-video")

                Button("继续编辑", systemImage: "slider.horizontal.3") {
                    onContinueEditing(PhotoProjectReference(projectID: item.id, fileURL: item.projectURL))
                }
                .buttonStyle(.borderedProminent)
                .tint(palette.buttonTint)
                .disabled(!item.canReopenProject)
                .accessibilityIdentifier("memories-continue-edit")
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(palette.paper.opacity(0.84))

            Divider()

            VStack(spacing: 12) {
                if let url = item.previewImageURL, let image = NSImage(contentsOf: url) {
                    Image(nsImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .accessibilityLabel(Text("\(item.entry.title) 预览"))
                        .accessibilityIdentifier("memories-detail-image")
                } else {
                    ContentUnavailableView {
                        Label("预览缩略图暂时不可读", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text(healthNotice(for: item.health) ?? String(localized: "可重新打开原工程并再次保存以修复预览。"))
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: item.entry.title)
                            .font(.headline)
                            .foregroundStyle(palette.ink)
                            .accessibilityIdentifier("memories-detail-title")
                        Text("\(item.entry.pixelWidth) × \(item.entry.pixelHeight) 像素 · 保存于 \(formattedDateTime(item.entry.savedAt))")
                            .font(.caption)
                            .foregroundStyle(palette.secondaryInk)
                            .monospacedDigit()
                            .accessibilityIdentifier("memories-detail-meta")
                    }
                    Spacer()
                    if let notice = healthNotice(for: item.health) {
                        Text(verbatim: notice)
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .accessibilityIdentifier("memories-detail-notice")
                    }
                }
                .padding(12)
                .background(palette.paper, in: RoundedRectangle(cornerRadius: 12))
                .overlay {
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(palette.border, lineWidth: 1)
                }
            }
            .padding(20)
        }
    }

    @ViewBuilder
    private func thumbnailView(for item: ResolvedPhotoMemory) -> some View {
        if let url = item.previewThumbnailURL, let image = NSImage(contentsOf: url) {
            Image(nsImage: image)
                .resizable()
                .scaledToFill()
        } else {
            ZStack {
                Color.secondary.opacity(0.15)
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
            }
        }
    }

    private func healthNotice(for health: PhotoMemoryEntryHealth) -> String? {
        switch health {
        case .ready:
            nil
        case .missingProject:
            String(localized: "原照片工程文件已丢失，其余回忆已保留；恢复文件后可点击「重新检查」。")
        case .unreadableProject:
            String(localized: "原照片工程暂无法读取（可能权限已撤回），请恢复权限后重试。")
        case .damagedPreview:
            String(localized: "预览缩略图已损坏，点击「继续编辑」重开工程并重新保存即可修复。")
        }
    }

    private func restoreListFocus() {
        guard session.selectedMemoryID == nil else { return }
        if let last = session.lastOpenedMemoryID, session.items.contains(where: { $0.id == last }) {
            focusedMemoryID = last
        } else {
            focusedMemoryID = session.items.first?.id
        }
    }

    private func formattedTime(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .standard)
    }

    private func formattedDateTime(_ date: Date) -> String {
        date.formatted(date: .numeric, time: .standard)
    }
}
