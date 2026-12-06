import Foundation

/// A rectangle measured from the upper left in fractions of the template canvas.
public struct BirthdayPrintFrame: Codable, Equatable, Sendable {
    public let x: Double
    public let y: Double
    public let width: Double
    public let height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public var isValid: Bool {
        [x, y, width, height].allSatisfy(\.isFinite) && x >= 0 && y >= 0
            && width > 0 && height > 0 && x + width <= 1.000_001 && y + height <= 1.000_001
    }
}

/// The bundled geometry and palette for one printable birthday layout.
public struct BirthdayPrintTemplate: Decodable, Equatable, Identifiable, Sendable {
    public enum Kind: String, Decodable, Equatable, Sendable {
        case poster, card

        public var pixelWidth: Int { self == .poster ? 1200 : 1500 }
        public var pixelHeight: Int { self == .poster ? 1500 : 1000 }
    }

    public let id: String
    public let title: String
    public let kind: Kind
    public let paperRGB: UInt32
    public let inkRGB: UInt32
    public let accentRGB: UInt32
    public let photo: BirthdayPrintFrame
    public let heading: BirthdayPrintFrame
    public let message: BirthdayPrintFrame
    public let sticker: BirthdayPrintFrame
    public let stickerID: String

    fileprivate var isValid: Bool {
        !id.isEmpty && !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !stickerID.isEmpty
            && [paperRGB, inkRGB, accentRGB].allSatisfy { $0 <= 0xff_ffff }
            && [photo, heading, message, sticker].allSatisfy(\.isValid)
    }
}

public enum BirthdayPrintTemplateCatalog {
    public enum CatalogError: Error, Equatable, Sendable {
        case invalidCatalog
    }

    /// Reads and validates the catalog before any template can replace a canvas preview.
    public static func decode(_ data: Data) throws -> [BirthdayPrintTemplate] {
        let templates = try JSONDecoder().decode([BirthdayPrintTemplate].self, from: data)
        guard !templates.isEmpty, templates.allSatisfy(\.isValid), Set(templates.map(\.id)).count == templates.count else {
            throw CatalogError.invalidCatalog
        }
        return templates
    }
}
