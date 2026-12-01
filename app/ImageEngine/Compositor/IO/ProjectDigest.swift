import CryptoKit
import Foundation

/// A project package's manifest and asset names, sizes, and optionally their complete contents.
/// The workspace compares complete digests for both external reloads and guarded replacement.
nonisolated struct ProjectDigest: Equatable, Sendable {
    let value: Data

    /// Reads the package outside file coordination on purpose: it is called after a change was already seen and
    /// it must never wait on a writer. A package caught half written yields a digest that matches nothing, or an
    /// error; both make the caller wait for the next change.
    static func compute(for url: URL, includingAssetContents: Bool = false) throws -> ProjectDigest {
        var hasher = SHA256()
        let root = url.resolvingSymlinksInPath().standardizedFileURL.path + "/"
        let metadata = url.appendingPathComponent("manifest.json")
        if includingAssetContents {
            guard metadata.resolvingSymlinksInPath().standardizedFileURL.path.hasPrefix(root) else {
                throw ProjectError.invalid
            }
            let properties = try metadata.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            guard properties.isRegularFile == true, let size = properties.fileSize,
                  size <= 4 * 1024 * 1024 else { throw ProjectError.tooLarge }
        }
        hasher.update(data: try Data(contentsOf: metadata))
        let images = url.appendingPathComponent("images", isDirectory: true)
        guard !includingAssetContents || images.resolvingSymlinksInPath().standardizedFileURL.path.hasPrefix(root) else {
            throw ProjectError.invalid
        }
        let names: [String]
        do { names = try FileManager.default.contentsOfDirectory(atPath: images.path).sorted() }
        catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            names = []
        }
        for name in names {
            let asset = images.appendingPathComponent(name)
            let values = try asset.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey, .isSymbolicLinkKey])
            guard values.isRegularFile == true, values.isSymbolicLink != true else { continue }
            hasher.update(data: Data(name.utf8))
            let count = UInt64(values.fileSize ?? 0)
            withUnsafeBytes(of: count) { hasher.update(bufferPointer: $0) }
            if includingAssetContents {
                guard count <= 512 * 1024 * 1024 else { throw ProjectError.tooLarge }
                let file = try FileHandle(forReadingFrom: asset)
                defer { try? file.close() }
                var remaining = Int(count)
                while remaining > 0 {
                    guard let bytes = try file.read(upToCount: min(1_048_576, remaining)), !bytes.isEmpty else {
                        throw ProjectError.sourceChangedDuringRead
                    }
                    hasher.update(data: bytes)
                    remaining -= bytes.count
                }
                if let extra = try file.read(upToCount: 1), !extra.isEmpty { throw ProjectError.sourceChangedDuringRead }
            }
        }
        return ProjectDigest(value: Data(hasher.finalize()))
    }
}
