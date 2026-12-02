/// Localizes display values without changing the names used by saved settings.
enum CameraRawDisplay {
    static func name(_ rawValue: String) -> String {
        switch rawValue {
        case "Parametric": "分区曲线"
        case "Point": "点曲线"
        case "RGB": "RGB"
        case "Red": "红色"
        case "Green": "绿色"
        case "Blue": "蓝色"
        case "HSL": "全部色系"
        case "Color": "颜色"
        case "Point Color": "取样颜色"
        case "Hue": "色相"
        case "Saturation": "饱和度"
        case "Luminance": "明亮度"
        case "Three-Way": "三色轮"
        case "Shadows": "阴影"
        case "Midtones": "中间调"
        case "Highlights": "高光"
        case "Global": "全局"
        case "Custom": "自定义"
        case "Auto": "自动"
        case "Diffusion": "漫射"
        case "Bloom": "泛光"
        case "Halation": "红晕"
        case "Highlight Priority": "高光优先"
        case "Color Priority": "颜色优先"
        case "Paint Overlay": "均匀覆盖"
        case "Off": "关闭"
        case "Guided": "按参考线拉直"
        case "Perspective": "透视"
        case "Rectilinear": "直线"
        case "Version 1": "第 1 版"
        case "Version 2": "第 2 版"
        case "Version 3": "第 3 版"
        case "Version 4": "第 4 版"
        case "Version 5": "第 5 版"
        case "Version 6": "第 6 版"
        default: "默认"
        }
    }
}

extension CameraRawGroup {
    var displayName: String {
        switch self {
        case .light: "光线"
        case .color: "颜色"
        case .effects: "效果"
        case .curve: "曲线"
        case .mixer: "混色器"
        case .grading: "色彩分级"
        case .detail: "细节"
        case .optics: "光学"
        case .geometry: "几何"
        case .calibration: "校准"
        }
    }

    var controlID: String {
        switch self {
        case .light: "light"
        case .color: "color"
        case .effects: "effects"
        case .curve: "curve"
        case .mixer: "mixer"
        case .grading: "grading"
        case .detail: "detail"
        case .optics: "optics"
        case .geometry: "geometry"
        case .calibration: "calibration"
        }
    }
}
