import Foundation

nonisolated struct BrushTipPreset: Codable, Equatable, Identifiable, Sendable {
    var id = UUID()
    let name: String
    var diameter: CGFloat
    var hardness: CGFloat
    var opacity: CGFloat
    var smoothing: CGFloat
    var antialiased: Bool

    init(name: String, diameter: CGFloat, hardness: CGFloat, opacity: CGFloat, smoothing: CGFloat, antialiased: Bool = true) {
        self.name = name
        self.diameter = diameter
        self.hardness = hardness
        self.opacity = opacity
        self.smoothing = smoothing
        self.antialiased = antialiased
    }

    init(name: String, settings: BrushSettings) {
        self.init(name: name, diameter: settings.diameter, hardness: settings.hardness,
                  opacity: settings.opacity, smoothing: settings.smoothing, antialiased: settings.antialiased)
    }

    var isValid: Bool {
        !name.isEmpty && name.count <= 32 && !name.contains(where: \.isNewline)
            && (1...2000).contains(diameter) && (0...1).contains(hardness)
            && (0.01...1).contains(opacity) && (0...100).contains(smoothing)
    }

    func apply(to settings: inout BrushSettings) {
        guard isValid else { return }
        settings.diameter = diameter
        settings.hardness = hardness
        settings.opacity = opacity
        settings.smoothing = smoothing
        settings.antialiased = antialiased
    }

    static let supplied: [Self] = [
        .init(name: "硬边描绘", diameter: 15, hardness: 1, opacity: 1, smoothing: 8),
        .init(name: "柔边修饰", diameter: 65, hardness: 0.15, opacity: 0.3, smoothing: 15),
        .init(name: "细线勾勒", diameter: 4, hardness: 0.9, opacity: 0.9, smoothing: 28),
        .init(name: "像素笔尖", diameter: 1, hardness: 1, opacity: 1, smoothing: 0, antialiased: false),
    ]

    static func decode(_ data: Data) -> [Self] {
        guard data.count <= 32_768, let presets = try? JSONDecoder().decode([Self].self, from: data) else { return [] }
        var ids = Set<UUID>()
        return presets.prefix(32).filter { $0.isValid && ids.insert($0.id).inserted }
    }
}
