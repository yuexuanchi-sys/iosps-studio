import Foundation

public enum PhotoCollageMode: String, CaseIterable, Equatable, Identifiable, Sendable {
    case grid, free, long, horizontalLong

    public var id: String { rawValue }
}

/// Source dimensions and optional free-layout offsets from −1 to 1.
public struct PhotoCollageInput: Equatable, Sendable {
    public let width: Int
    public let height: Int
    public let horizontal: Double
    public let vertical: Double

    public init(width: Int, height: Int, horizontal: Double = 0, vertical: Double = 0) {
        self.width = width
        self.height = height
        self.horizontal = horizontal
        self.vertical = vertical
    }
}

/// The ordered pixel frames for a collage's editable image layers.
public struct PhotoCollageLayout: Equatable, Sendable {
    public struct Frame: Equatable, Sendable {
        public let x: Double
        public let y: Double
        public let width: Double
        public let height: Double
    }

    public enum LayoutError: Error, Equatable, Sendable { case invalidPhotos }

    public static let photoCount = 2...9
    public static let gapRange = 0...48
    public static let maximumLongHeight = 12_000
    public static let maximumLongWidth = 12_000

    public let width: Int
    public let height: Int
    public let frames: [Frame]

    /// Tiles the selected sources while preserving their array order.
    public static func make(mode: PhotoCollageMode, photos: [PhotoCollageInput], gap: Int) throws -> Self {
        guard photoCount.contains(photos.count), photos.allSatisfy({
            $0.width > 0 && $0.height > 0 && $0.horizontal.isFinite && $0.vertical.isFinite
        }) else { throw LayoutError.invalidPhotos }
        let gap = Double(min(gapRange.upperBound, max(gapRange.lowerBound, gap)))
        switch mode {
        case .grid: return grid(count: photos.count, gap: gap)
        case .free: return free(photos: photos, gap: gap)
        case .long: return strip(photos: photos, gap: gap)
        case .horizontalLong: return horizontalStrip(photos: photos, gap: gap)
        }
    }

    private static func grid(count: Int, gap: Double) -> Self {
        let size = 1200.0
        let columns = count <= 4 ? 2 : 3
        let rows = (count + columns - 1) / columns
        let side = (size - Double(columns + 1) * gap) / Double(columns)
        let step = side + gap
        let top = (size - (Double(rows) * step - gap)) / 2
        let frames = (0..<count).map { index in
            let row = index / columns
            let inRow = min(columns, count - row * columns)
            let left = (size - (Double(inRow) * step - gap)) / 2
            return Frame(x: left + Double(index % columns) * step, y: top + Double(row) * step, width: side, height: side)
        }
        return Self(width: Int(size), height: Int(size), frames: frames)
    }

    private static func free(photos: [PhotoCollageInput], gap: Double) -> Self {
        let width = 1440.0, height = 1080.0
        let firstWidth = (width - 3 * gap) * 0.53
        let rest = photos.count - 1
        let columns = rest <= 2 ? 1 : (rest <= 6 ? 2 : 3)
        let rows = (rest + columns - 1) / columns
        let tileWidth = (width - firstWidth - Double(columns + 2) * gap) / Double(columns)
        let tileHeight = (height - Double(rows + 1) * gap) / Double(rows)
        var frames = [Frame(x: gap, y: gap, width: firstWidth, height: height - 2 * gap)]
        frames += (0..<rest).map { index in
            Frame(x: firstWidth + 2 * gap + Double(index % columns) * (tileWidth + gap),
                  y: gap + Double(index / columns) * (tileHeight + gap), width: tileWidth, height: tileHeight)
        }
        let shifted = zip(frames, photos).map { frame, photo in
            let dx = min(1, max(-1, photo.horizontal)) * 240
            let dy = min(1, max(-1, photo.vertical)) * 240
            return Frame(x: min(width - frame.width, max(0, frame.x + dx)),
                         y: min(height - frame.height, max(0, frame.y + dy)), width: frame.width, height: frame.height)
        }
        return Self(width: Int(width), height: Int(height), frames: shifted)
    }

    private static func strip(photos: [PhotoCollageInput], gap: Double) -> Self {
        let width = 1200.0
        let heights = photos.map { (width - 2 * gap) * Double($0.height) / Double($0.width) }
        let naturalHeight = heights.reduce(0, +) + Double(photos.count + 1) * gap
        let scale = min(1, Double(maximumLongHeight - photos.count) / naturalHeight)
        let scaledGap = gap * scale
        var y = scaledGap
        let frames = heights.map { height in
            let frame = Frame(x: scaledGap, y: y, width: max(1, (width - 2 * gap) * scale), height: max(1, height * scale))
            y += frame.height + scaledGap
            return frame
        }
        return Self(width: Int(ceil(max(width * scale, 1 + 2 * scaledGap))), height: Int(ceil(y)), frames: frames)
    }

    private static func horizontalStrip(photos: [PhotoCollageInput], gap: Double) -> Self {
        let height = 1000.0
        let widths = photos.map { (height - 2 * gap) * Double($0.width) / Double($0.height) }
        let naturalWidth = widths.reduce(0, +) + Double(photos.count + 1) * gap
        let scale = min(1, Double(maximumLongWidth - photos.count) / naturalWidth)
        let scaledGap = gap * scale
        var x = scaledGap
        let frames = widths.map { width in
            let frame = Frame(x: x, y: scaledGap, width: max(1, width * scale), height: max(1, (height - 2 * gap) * scale))
            x += frame.width + scaledGap
            return frame
        }
        return Self(width: Int(ceil(x)), height: Int(ceil(max(height * scale, 1 + 2 * scaledGap))), frames: frames)
    }
}
