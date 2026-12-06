import BirthdayCore
import Foundation

/// Atomically persists user-created Memory LightBoxes (`MemoryLightBoxes/lightboxes.json`).
public actor MemoryLightBoxStore {
    private let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    public nonisolated var indexURL: URL {
        directory.appending(path: "lightboxes.json", directoryHint: .notDirectory)
    }

    public func load() throws -> MemoryLightBoxCollection {
        do {
            let data = try Data(contentsOf: indexURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode(MemoryLightBoxCollection.self, from: data)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            return MemoryLightBoxCollection()
        }
    }

    public func save(_ collection: MemoryLightBoxCollection) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(collection)
        try data.write(to: indexURL, options: .atomic)
    }
}
