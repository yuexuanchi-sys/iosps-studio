import CoreGraphics
import Foundation

nonisolated struct PenNode: Codable, Equatable, Sendable {
    var point: CGPoint
    var incoming: CGPoint? = nil
    var outgoing: CGPoint? = nil

    var isValid: Bool { [point, incoming, outgoing].compactMap { $0 }.allSatisfy(\.isValidSelectionCoordinate) }

    func transformed(_ transform: CGAffineTransform) -> Self {
        Self(point: point.applying(transform), incoming: incoming?.applying(transform), outgoing: outgoing?.applying(transform))
    }
}

nonisolated struct PenPath: Codable, Equatable, Identifiable, Sendable {
    static let maximumNodes = 2_048
    var id = UUID()
    var name: String
    var nodes: [PenNode] = []
    var isClosed = false

    var isValid: Bool {
        name.isValidSelectionName && nodes.count <= Self.maximumNodes
            && (!isClosed || nodes.count >= 3) && nodes.allSatisfy(\.isValid)
    }

    var geometry: CGPath {
        let path = CGMutablePath()
        guard let first = nodes.first else { return path }
        path.move(to: first.point)
        var previous = first
        for next in nodes.dropFirst() {
            addSegment(to: next, from: previous, in: path)
            previous = next
        }
        if isClosed {
            addSegment(to: first, from: previous, in: path)
            path.closeSubpath()
        }
        return path
    }

    func transformed(_ transform: CGAffineTransform) -> Self {
        var result = self
        result.nodes = nodes.map { $0.transformed(transform) }
        return result
    }

    private func addSegment(to target: PenNode, from start: PenNode, in path: CGMutablePath) {
        if start.outgoing == nil, target.incoming == nil {
            path.addLine(to: target.point)
        } else {
            path.addCurve(to: target.point, control1: start.outgoing ?? start.point, control2: target.incoming ?? target.point)
        }
    }
}

/// Exact commands for a selection, including cubic segments created by path Boolean operations.
nonisolated struct SelectionOutline: Codable, Equatable, Sendable {
    static let maximumCommands = 48_000
    enum Segment: Codable, Equatable, Sendable {
        case move(CGPoint)
        case line(CGPoint)
        case quadratic(CGPoint, CGPoint)
        case cubic(CGPoint, CGPoint, CGPoint)
        case close

        var coordinates: [CGPoint] {
            switch self {
            case .move(let p), .line(let p): [p]
            case .quadratic(let c, let p): [c, p]
            case .cubic(let c1, let c2, let p): [c1, c2, p]
            case .close: []
            }
        }

        func appending(to path: CGMutablePath, transform: CGAffineTransform) {
            switch self {
            case .move(let p): path.move(to: p.applying(transform))
            case .line(let p): path.addLine(to: p.applying(transform))
            case .quadratic(let c, let p): path.addQuadCurve(to: p.applying(transform), control: c.applying(transform))
            case .cubic(let c1, let c2, let p): path.addCurve(to: p.applying(transform), control1: c1.applying(transform), control2: c2.applying(transform))
            case .close: path.closeSubpath()
            }
        }
    }

    private(set) var segments: [Segment]

    init(_ path: CGPath) {
        var segments: [Segment] = []
        path.applyWithBlock { pointer in
            guard segments.count <= Self.maximumCommands else { return }
            let item = pointer.pointee
            let points = item.points
            switch item.type {
            case .moveToPoint: segments.append(.move(points[0]))
            case .addLineToPoint: segments.append(.line(points[0]))
            case .addQuadCurveToPoint: segments.append(.quadratic(points[0], points[1]))
            case .addCurveToPoint: segments.append(.cubic(points[0], points[1], points[2]))
            case .closeSubpath: segments.append(.close)
            @unknown default: break
            }
        }
        self.segments = segments
    }

    var isValid: Bool {
        guard !segments.isEmpty, segments.count <= Self.maximumCommands else { return false }
        var hasAnchor = false
        for segment in segments {
            guard segment.coordinates.allSatisfy(\.isValidSelectionCoordinate) else { return false }
            switch segment {
            case .move: hasAnchor = true
            case .close:
                guard hasAnchor else { return false }
                hasAnchor = false
            default:
                guard hasAnchor else { return false }
            }
        }
        return true
    }

    func path(transform: CGAffineTransform = .identity) -> CGPath {
        let path = CGMutablePath()
        for segment in segments { segment.appending(to: path, transform: transform) }
        return path
    }
}

nonisolated struct NamedAlphaChannel: Codable, Equatable, Identifiable, Sendable {
    var id = UUID()
    var name: String
    var outline: SelectionOutline
    var antialiased: Bool
    var feather: CGFloat

    var selection: DocumentSelection { DocumentSelection(path: outline.path(), antialiased: antialiased, feather: feather) }
    var isValid: Bool {
        name.isValidSelectionName && outline.isValid && feather.isFinite && (0...2_000).contains(feather)
    }

    func transformed(_ transform: CGAffineTransform, featherScale: CGFloat) -> Self {
        var result = self
        result.outline = SelectionOutline(outline.path(transform: transform))
        result.feather = min(2_000, feather * featherScale)
        return result
    }
}

nonisolated struct PrecisionSelections: Codable, Equatable, Sendable {
    static let maximumPaths = 64
    static let maximumChannels = 32
    static let commandBudget = 96_000
    var paths: [PenPath] = []
    var alphaChannels: [NamedAlphaChannel] = []

    var isEmpty: Bool { paths.isEmpty && alphaChannels.isEmpty }
    var isValid: Bool {
        paths.count <= Self.maximumPaths && alphaChannels.count <= Self.maximumChannels
            && Set(paths.map(\.id)).count == paths.count && Set(alphaChannels.map(\.id)).count == alphaChannels.count
            && paths.allSatisfy(\.isValid) && alphaChannels.allSatisfy(\.isValid)
            && alphaChannels.reduce(0) { $0 + $1.outline.segments.count } <= Self.commandBudget
    }

    func transformed(_ transform: CGAffineTransform, featherScale: CGFloat = 1) -> Self {
        Self(paths: paths.map { $0.transformed(transform) },
             alphaChannels: alphaChannels.map { $0.transformed(transform, featherScale: featherScale) })
    }
}

private extension CGPoint {
    nonisolated var isValidSelectionCoordinate: Bool {
        x.isFinite && y.isFinite && abs(x) <= 1_000_000 && abs(y) <= 1_000_000
    }
}

private extension String {
    nonisolated var isValidSelectionName: Bool {
        !trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && utf8.count <= 256
    }
}

extension EditorSession {
    var penPaths: [PenPath] { document?.precisionSelections.paths ?? [] }
    var namedAlphaChannels: [NamedAlphaChannel] { document?.precisionSelections.alphaChannels ?? [] }

    var activePenPath: PenPath? {
        penPaths.first(where: { $0.id == penPathID }) ?? penPaths.last
    }

    func makePenPath() -> PenPath {
        let names = Set(penPaths.map(\.name))
        let number = (1...(PrecisionSelections.maximumPaths + 1)).first(where: { !names.contains("路径 \($0)") })
        return PenPath(name: "路径 \(number ?? 1)")
    }

    func beginPenPath() {
        let path = makePenPath()
        setPenPath(path)
        choosePenPath(path.id)
    }

    func choosePenPath(_ id: UUID) {
        guard penPaths.contains(where: { $0.id == id }) else { return }
        penPathID = id
        selectedPenNode = nil
    }

    func closePenPath() {
        guard var path = activePenPath, !path.isClosed, path.nodes.count >= 3 else { return }
        path.isClosed = true
        setPenPath(path)
    }

    func deletePenNode() {
        guard var path = activePenPath, let index = selectedPenNode, path.nodes.indices.contains(index) else { return }
        path.nodes.remove(at: index)
        if path.nodes.count < 3 { path.isClosed = false }
        selectedPenNode = nil
        setPenPath(path)
    }

    func setPenPath(_ path: PenPath) {
        guard canEditSelection, path.isValid, var data = document?.precisionSelections else { return }
        if let index = data.paths.firstIndex(where: { $0.id == path.id }) {
            guard data.paths[index] != path else { return }
            data.paths[index] = path
        } else {
            guard data.paths.count < PrecisionSelections.maximumPaths else { return }
            data.paths.append(path)
        }
        beginEdit("编辑钢笔路径")
        document?.precisionSelections = data
        endEdit()
    }

    func removePenPath(_ id: UUID) {
        guard canEditSelection, let index = penPaths.firstIndex(where: { $0.id == id }) else { return }
        beginEdit("删除路径")
        document?.precisionSelections.paths.remove(at: index)
        if penPathID == id { penPathID = nil; selectedPenNode = nil }
        endEdit()
    }

    func selectPenPath(_ id: UUID) {
        guard let path = penPaths.first(where: { $0.id == id }), path.isClosed else { return }
        applySelection(path.geometry, mode: .replace, name: "路径转选区")
    }

    func applyPenMask(_ id: UUID) {
        guard canEditMask, let path = penPaths.first(where: { $0.id == id }), path.isClosed,
              let layer = activeLayer, layer.mask == nil,
              let index = document?.layers.firstIndex(where: { $0.id == layer.id }) else { return }
        let width = layer.asset?.image.width ?? Int(layer.size.width.rounded())
        let height = layer.asset?.image.height ?? Int(layer.size.height.rounded())
        do {
            guard width > 0, height > 0, width * height <= DocumentLimits.maxSurfacePixels else {
                throw ProjectError.tooLarge
            }
            let context = try BrushRaster.context(width: width, height: height, mask: true)
            context.setFillColor(gray: 0, alpha: 1)
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
            let placement = BrushRaster.pixelToDocument(layer.transform, width: width, height: height).inverted()
            context.concatenate(placement)
            context.setShouldAntialias(true)
            context.setFillColor(gray: 1, alpha: 1)
            context.addPath(path.geometry)
            context.fillPath(using: .winding)
            guard let pixels = context.makeImage() else { throw ExportError.render }
            let normalization = CGAffineTransform(scaleX: 1 / CGFloat(width), y: 1 / CGFloat(height))
            let outline = SelectionOutline(path.transformed(placement.concatenating(normalization)).geometry)
            guard outline.isValid else { throw ProjectError.invalid }
            let mask = LayerMask(asset: try LayerMask.asset(from: pixels), vectorOutline: outline)
            finishOpacityEdit()
            beginEdit("生成矢量蒙版")
            document?.layers[index].mask = mask
            isMaskSelected = true
            endEdit()
        } catch {
            brushError = "无法生成蒙版。请检查路径和图层尺寸。"
        }
    }

    @discardableResult
    func storeAlphaChannel(named proposedName: String) -> NamedAlphaChannel? {
        let name = proposedName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard canEditSelection, name.isValidSelectionName, let selection, !selection.isEmpty,
              var data = document?.precisionSelections, !data.alphaChannels.contains(where: { $0.name == name }),
              data.alphaChannels.count < PrecisionSelections.maximumChannels else { return nil }
        let channel = NamedAlphaChannel(name: name, outline: SelectionOutline(selection.path),
                                        antialiased: selection.antialiased, feather: selection.feather)
        data.alphaChannels.append(channel)
        guard data.isValid else { return nil }
        beginEdit("保存透明通道")
        document?.precisionSelections = data
        endEdit()
        return channel
    }

    @discardableResult
    func renameAlphaChannel(_ id: UUID, name proposedName: String) -> Bool {
        let name = proposedName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard canEditSelection, name.isValidSelectionName,
              let index = namedAlphaChannels.firstIndex(where: { $0.id == id }),
              !namedAlphaChannels.contains(where: { $0.id != id && $0.name == name }) else { return false }
        guard namedAlphaChannels[index].name != name else { return true }
        beginEdit("重命名透明通道")
        document?.precisionSelections.alphaChannels[index].name = name
        endEdit()
        return true
    }

    func removeAlphaChannel(_ id: UUID) {
        guard canEditSelection, let index = namedAlphaChannels.firstIndex(where: { $0.id == id }) else { return }
        beginEdit("删除透明通道")
        document?.precisionSelections.alphaChannels.remove(at: index)
        endEdit()
    }

    func loadAlphaChannel(_ id: UUID, mode: SelectionMode) {
        guard let channel = namedAlphaChannels.first(where: { $0.id == id }), let document else { return }
        let saved = channel.selection
        if mode == .replace || (mode == .add && selection == nil) {
            let canvas = CGPath(rect: CGRect(origin: .zero, size: document.size), transform: nil)
            let bounds = saved.path.boundingBoxOfPath
            let clipped = canvas.boundingBoxOfPath.contains(bounds) ? saved.path : saved.path.intersection(canvas, using: .winding)
            setSelection(DocumentSelection(path: clipped, antialiased: saved.antialiased, feather: saved.feather),
                         name: "载入透明通道")
        } else {
            applySelection(saved.path, mode: mode, name: "合并透明通道")
        }
    }
}
