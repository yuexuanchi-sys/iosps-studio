import BirthdayCore
import Foundation

/// Tracks the persisted photo identity for one upstream editing session.
@MainActor
final class CompositorProjectPersistence {
    private var initial: PhotoContentFingerprint?
    private var saved: PhotoContentFingerprint?
    private var hasSavedSubstantiveEdit = false

    func begin(_ snapshot: ProjectSnapshot, alreadySaved: Bool) {
        let fingerprint = PhotoContentFingerprint.compute(for: snapshot)
        initial = fingerprint
        saved = alreadySaved ? fingerprint : nil
        hasSavedSubstantiveEdit = false
    }

    func restore(_ metadata: PhotoDraftMetadata) {
        initial = metadata.initialFingerprintHex.map(PhotoContentFingerprint.init(hex:))
        saved = metadata.lastSavedFingerprintHex.map(PhotoContentFingerprint.init(hex:))
        hasSavedSubstantiveEdit = metadata.hasSavedSubstantiveEdit
    }

    func metadata(
        for session: EditorSession, title: String, documentID: UUID, at date: Date, savedProjectDigest: ProjectDigest? = nil
    ) -> PhotoDraftMetadata {
        PhotoDraftMetadata(
            schemaVersion: PhotoDraftMetadata.currentSchemaVersion,
            projectID: ProjectID(rawValue: documentID),
            projectURLPath: session.projectURL?.path,
            sourceImageURLPath: session.sourceImageURL?.path,
            displayName: title,
            initialFingerprintHex: initial?.hex,
            lastSavedFingerprintHex: saved?.hex,
            hasSavedSubstantiveEdit: hasSavedSubstantiveEdit,
            updatedAt: date,
            savedProjectDigest: savedProjectDigest?.value,
            isModified: session.history.isModified
        )
    }

    func recordSave(_ snapshot: ProjectSnapshot, asNew: Bool) -> Bool {
        let fingerprint = PhotoContentFingerprint.compute(for: snapshot)
        let changed = asNew
            ? fingerprint != initial || hasSavedSubstantiveEdit
            : fingerprint != (saved ?? initial)
        saved = fingerprint
        hasSavedSubstantiveEdit = hasSavedSubstantiveEdit || changed
        return changed
    }

    static func savedEvent(_ snapshot: ProjectSnapshot, to url: URL, asNew: Bool, at date: Date) async -> PhotoProjectSavedEvent {
        let manifest = snapshot.manifest
        let preview = (try? await ImageExporter.shared.pngData(snapshot)) ?? Data()
        return PhotoProjectSavedEvent(
            reference: PhotoProjectReference(projectID: ProjectID(rawValue: manifest.documentID), fileURL: url),
            title: url.deletingPathExtension().lastPathComponent,
            savedAt: date,
            pixelWidth: manifest.width,
            pixelHeight: manifest.height,
            previewPNGData: preview,
            isSavedAsNew: asNew
        )
    }
}

extension ProjectSnapshot {
    func withDocumentID(_ id: UUID) -> ProjectSnapshot {
        let original = manifest
        let copy = ProjectManifest(
            format: original.format,
            version: original.version,
            colorSpace: original.colorSpace,
            resolution: original.resolution,
            documentID: id,
            width: original.width,
            height: original.height,
            activeLayerID: original.activeLayerID,
            layers: original.layers,
            guides: original.guides
        )
        return ProjectSnapshot(manifest: copy, images: images, masks: masks, animations: animations, filterSources: filterSources)
    }
}
