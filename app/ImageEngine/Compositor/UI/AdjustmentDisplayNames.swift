import AppKit

extension NSMenuItem {
    @MainActor func setCompositorAccessibilityIdentifier(_ id: String) {
        identifier = NSUserInterfaceItemIdentifier(id)
        setAccessibilityIdentifier(id)
    }
}

extension FilterKind {
    nonisolated static let workspaceFilters: [Self] =
        AdjustmentKind.filters.compactMap(\.filterKind) + [.cameraRaw, .volumetricLight, .dither, .scanlines, .rimLight, .lensCorrection]

    nonisolated var displayName: String {
        switch self {
        case .gaussianBlur: "高斯模糊"
        case .motionBlur: "动感模糊"
        case .progressiveBlur: "渐进模糊"
        case .sharpen: "锐化"
        case .reduceNoise: "降噪"
        case .addNoise: "加噪"
        case .vignette: "暗角"
        case .bloomGlow: "泛光"
        case .dither: "抖动"
        case .scanlines: "扫描线"
        case .rgbSplit: "RGB 分离"
        case .lensEffects: "镜头效果"
        case .tonalContrast: "色调对比"
        case .volumetricLight: "体积光"
        case .rimLight: "轮廓光"
        case .lensCorrection: "镜头校正"
        case .cameraRaw: "RAW 显影滤镜"
        case .removeBackground: "移除背景"
        case .contentAwareFill: "内容感知填充"
        case .curves: "曲线"
        case .exposure: "曝光"
        case .gradientMap: "渐变映射"
        case .grain: "颗粒"
        case .blackWhite: "黑白"
        case .colorBalance: "色彩平衡"
        case .basicAdjustments: "基础调色"
        case .lutFilter: "LUT 滤镜"
        case .portraitBeauty: "人像修饰"
        }
    }

    nonisolated var controlID: String {
        rawValue.lowercased().split(separator: " ").filter { $0 != "/" && $0 != "&" }.joined(separator: "-")
    }
}

extension AdjustmentKind {
    nonisolated var displayName: String {
        if let filterKind { return filterKind.displayName }
        switch self {
        case .hsv: return "色相／饱和度"
        case .levels: return "色阶"
        case .invert: return "反相"
        default: return "调整"
        }
    }

    nonisolated var controlID: String { filterKind?.controlID ?? (self == .hsv ? "hue-saturation" : rawValue.lowercased()) }
}

extension LayerEffectKind {
    nonisolated var displayName: String {
        switch self {
        case .stroke: "描边"
        case .shadow: "投影"
        case .colorOverlay: "颜色叠加"
        case .innerShadow: "内阴影"
        case .outerGlow: "外发光"
        case .innerGlow: "内发光"
        }
    }

    nonisolated var controlID: String { rawValue.lowercased().split(separator: " ").joined(separator: "-") }
}

extension LevelsChannel {
    nonisolated var displayName: String {
        switch self {
        case .rgb: "RGB"
        case .red: "红色"
        case .green: "绿色"
        case .blue: "蓝色"
        }
    }
}

extension LevelsSample {
    nonisolated var displayName: String {
        switch self {
        case .black: "黑场"
        case .gray: "灰点"
        case .white: "白场"
        }
    }
}

extension LevelsAuto {
    nonisolated var displayName: String {
        switch self {
        case .contrast: "增强对比"
        case .color: "调整色彩"
        case .neutral: "调整色彩和中性灰"
        }
    }
    nonisolated var controlID: String {
        switch self {
        case .contrast: "contrast"
        case .color: "color"
        case .neutral: "neutral"
        }
    }
}

extension ColorRange {
    nonisolated var displayName: String {
        switch self {
        case .master: "全色域"
        case .reds: "红色"
        case .yellows: "黄色"
        case .greens: "绿色"
        case .cyans: "青色"
        case .blues: "蓝色"
        case .magentas: "品红"
        }
    }
}

extension HueSampleMode {
    nonisolated var displayName: String {
        switch self {
        case .replace: "取样"
        case .add: "扩大色域"
        case .remove: "缩小色域"
        }
    }
}

extension DitherStyle {
    nonisolated var displayName: String {
        switch self {
        case .atkinson: "阿特金森扩散"
        case .floydSteinberg: "弗洛伊德—斯坦伯格扩散"
        case .bayer2: "拜耳矩阵 2 × 2"
        case .bayer4: "拜耳矩阵 4 × 4"
        case .bayer8: "拜耳矩阵 8 × 8"
        case .dots: "半色调圆点"
        case .lines: "半色调条纹"
        case .diamonds: "半色调菱形"
        case .patterns: "复古图案"
        case .ascii: "字符图案"
        }
    }
}

extension DitherPixelShape {
    nonisolated var displayName: String { self == .square ? "方块" : "圆点" }
}

extension DitherColors {
    nonisolated var displayName: String {
        switch self {
        case .blackWhite: "黑白"
        case .twoColors: "自选双色"
        case .original: "原图色彩"
        }
    }
}

extension BackgroundQuality {
    nonisolated var displayName: String { self == .basic ? "快速" : "精细" }
}

extension LensEffect {
    nonisolated var displayName: String {
        switch self {
        case .anamorphicFlare: "横向光晕"
        case .starburst: "星芒"
        case .mist: "柔雾"
        case .prism: "棱镜"
        case .bokeh: "散景"
        }
    }
}

extension BokehShape {
    nonisolated var displayName: String {
        switch self {
        case .round: "圆形"
        case .hexagon: "六边形"
        case .oval: "椭圆形"
        case .catsEye: "猫眼形"
        }
    }
}
