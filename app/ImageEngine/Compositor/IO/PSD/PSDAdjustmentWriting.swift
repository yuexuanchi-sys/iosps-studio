import AppKit
import Foundation

nonisolated extension PSDAdjustments {
    static var balanceComponents: [WritableKeyPath<ColorBalanceSettings, Double>] {
        [\.shadowCyanRed, \.shadowMagentaGreen, \.shadowYellowBlue,
         \.midCyanRed, \.midMagentaGreen, \.midYellowBlue,
         \.highlightCyanRed, \.highlightMagentaGreen, \.highlightYellowBlue]
    }

    static var blackWhiteComponents: [(String, WritableKeyPath<BlackWhiteSettings, Double>)] {
        [("Rd  ", \.reds), ("Yllw", \.yellows), ("Grn ", \.greens),
         ("Cyn ", \.cyans), ("Bl  ", \.blues), ("Mgnt", \.magentas)]
    }

    static func encoded(_ adjustment: LayerAdjustment) -> (key: String, data: Data)? {
        var body = PSDBytes()
        switch adjustment.kind {
        case .levels:
            guard adjustment.levels.ranges.count == 4 else { return nil }
            body.u16(2)
            let channels = adjustment.levels.ranges + Array(repeating: LevelRange(), count: 25)
            for range in channels {
                let value = range.normalized
                body.u16(Int(value.black.rounded()))
                body.u16(Int(value.white.rounded()))
                body.u16(Int(value.outputBlack.rounded()))
                body.u16(Int(value.outputWhite.rounded()))
                body.u16(Int((value.gamma * 100).rounded()))
            }
            return ("levl", body.bytes)
        case .curves:
            let curves = adjustment.curves
            guard curves.isValid, curves.channels.allSatisfy({ (2...19).contains($0.count) }) else { return nil }
            body.u8(0)
            body.u16(1)
            body.u32(0b1111)
            for channel in curves.channels {
                let samples = channel.map { (Int($0.x.rounded()), Int($0.y.rounded())) }
                guard Set(samples.map { $0.0 }).count == samples.count else { return nil }
                body.u16(samples.count)
                for (x, y) in samples { body.u16(y); body.u16(x) }
            }
            return ("curv", body.bytes)
        case .hsv:
            let hsv = adjustment.resolvedHSV
            guard !hsv.invertRange else { return nil }
            func values(_ value: RangeAdjustment, in bytes: inout PSDBytes) {
                bytes.i16(quantize(value.hue, range: -180...360))
                bytes.i16(quantize(value.saturation, range: -100...100))
                bytes.i16(quantize(value.lightness, range: -100...100))
            }
            body.u16(2)
            body.u8(hsv.colorize ? 1 : 0); body.u8(0)
            let master = hsv.adjustments[.master] ?? RangeAdjustment()
            values(hsv.colorize ? master : RangeAdjustment(), in: &body)
            values(hsv.colorize ? RangeAdjustment() : master, in: &body)
            for range in ColorRange.colorRanges {
                let band = hsv.bands[range] ?? range.defaultBand
                for degree in [band.falloffStart, band.rangeStart, band.rangeEnd, band.falloffEnd] {
                    body.i16(quantize(degree, range: -360...360))
                }
                values(hsv.adjustments[range] ?? RangeAdjustment(), in: &body)
            }
            return ("hue2", body.bytes)
        case .exposure:
            let value = adjustment.exposure.normalized
            body.u16(1)
            for channel in [value.exposure, value.offset, value.gamma] {
                body.u32(Int(Float(channel).bitPattern))
            }
            return ("expA", body.bytes)
        case .colorBalance:
            let settings = adjustment.colorBalance
            guard settings.isValid else { return nil }
            for channel in balanceComponents {
                body.i16(quantize(settings[keyPath: channel], range: -100...100))
            }
            body.u8(settings.preserveLuminosity ? 1 : 0)
            return ("blnc", body.bytes)
        case .blackWhite:
            let settings = adjustment.blackWhite
            guard settings.isValid else { return nil }
            var fields: [(String, PSDDescriptorField)] = blackWhiteComponents.map { name, keyPath in
                (name, .integer(quantize(settings[keyPath: keyPath], range: -200...300)))
            }
            let color = NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
            let tint = NSColor(deviceHue: CGFloat(settings.tintHue / 360), saturation: CGFloat(settings.tintSaturation / 100),
                               brightness: 1, alpha: 1).usingColorSpace(.sRGB) ?? color
            fields.append(("useTint", .boolean(settings.tint)))
            fields.append(("tintColor", .object("RGBC", [
                ("Rd  ", .double(Double(tint.redComponent * 255))),
                ("Grn ", .double(Double(tint.greenComponent * 255))),
                ("Bl  ", .double(Double(tint.blueComponent * 255))),
            ])))
            fields.append(("bwPresetKind", .integer(1)))
            body.descriptor(classID: "blackAndWhite", fields: fields, versioned: true)
            return ("blwh", body.bytes)
        case .invert:
            return ("nvrt", Data())
        default:
            return nil
        }
    }

    static func parseBlackWhite(_ data: Data) -> LayerAdjustment? {
        var reader = PSDDescriptorReader(data: data)
        guard let descriptor = reader.descriptor(versioned: true) else { return nil }
        func value(_ fields: [String: DescriptorValue], _ key: String) -> Double? {
            if case .number(let number) = fields[key], number.isFinite { return number }
            return nil
        }
        var settings = BlackWhiteSettings()
        for (name, keyPath) in blackWhiteComponents {
            if let channel = value(descriptor, name) { settings[keyPath: keyPath] = channel }
        }
        settings.tint = value(descriptor, "useTint") == 1
        if settings.tint, case .descriptor(let color) = descriptor["tintColor"],
           let red = value(color, "Rd  "), let green = value(color, "Grn "), let blue = value(color, "Bl  "),
           [red, green, blue].allSatisfy({ (0...255).contains($0) }) {
            let tint = NSColor(deviceRed: red / 255, green: green / 255, blue: blue / 255, alpha: 1)
            settings.tintHue = Double(tint.hueComponent) * 360
            settings.tintSaturation = Double(tint.saturationComponent) * 100
        }
        guard settings.isValid else { return nil }
        return LayerAdjustment(kind: .blackWhite, blackWhiteSettings: settings)
    }

    private static func quantize(_ value: Double, range: ClosedRange<Double>) -> Int {
        Int((value.isFinite ? min(range.upperBound, max(range.lowerBound, value)) : 0).rounded())
    }
}
