import Compression
import CoreGraphics
import Foundation

nonisolated struct PSDCrop: Sendable {
    let x: Int
    let y: Int
    let width: Int
    let height: Int
}

/// Unpacks Photoshop layer channels from Adobe’s 2019 Photoshop File Formats
/// Specification (Image Data, raw, PackBits, and ZIP with optional prediction).
nonisolated enum PSDChannelCoder {
    static func decode(compression: Int, width: Int, height: Int, data: Data, largeDocument: Bool = false,
                       crop: PSDCrop? = nil, sampleBytes: Int = 1) throws -> [UInt8] {
        guard width > 0, height > 0 else { return [] }
        if compression == 2 || compression == 3 {
            let decoded = try decodeZIP(data, width: width, height: height, prediction: compression == 3, sampleBytes: sampleBytes)
            if let crop { return try cropRaw(width: width, height: height, data: Data(decoded), crop: crop) }
            return decoded
        }
        guard let crop else {
            return try decodeFull(compression: compression, width: width, height: height, data: data, largeDocument: largeDocument)
        }
        guard crop.x >= 0, crop.y >= 0, crop.width >= 0, crop.height >= 0,
              crop.x + crop.width <= width, crop.y + crop.height <= height else { throw PSDError.truncated }
        guard crop.width > 0, crop.height > 0 else { return [] }
        switch compression {
        case 0:
            return try cropRaw(width: width, height: height, data: data, crop: crop)
        case 1:
            return try unpackRLE(width: width, height: height, data: data, largeDocument: largeDocument, crop: crop)
        default:
            throw PSDError.unsupportedCompression
        }
    }

    private static func decodeZIP(_ data: Data, width: Int, height: Int, prediction: Bool, sampleBytes: Int)
        throws -> [UInt8] {
        let (size, overflow) = width.multipliedReportingOverflow(by: height)
        guard !overflow, size <= 2 * DocumentLimits.maxSurfacePixels else { throw ImageImportError.tooLarge }
        guard data.count >= 8, sampleBytes == 1 || sampleBytes == 2 else { throw PSDError.truncated }
        let header = Int(data[0]) * 256 + Int(data[1])
        guard data[0] & 15 == 8, data[0] >> 4 <= 7, header % 31 == 0,
              data[1] & 32 == 0 else { throw PSDError.truncated }
        let count = size + 1
        var bytes = [UInt8](repeating: 0, count: count)
        let written = bytes.withUnsafeMutableBufferPointer { destination in
            data.withUnsafeBytes { source in
                guard let output = destination.baseAddress, let input = source.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_decode_buffer(output, count, input + 2, data.count - 6, nil, COMPRESSION_ZLIB)
            }
        }
        guard written == size else { throw PSDError.truncated }
        bytes.removeLast()
        let checksum = data.suffix(4).reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
        var a: UInt32 = 1, b: UInt32 = 0
        for byte in bytes {
            a = (a + UInt32(byte)) % 65521
            b = (b + a) % 65521
        }
        guard checksum == (b << 16 | a) else { throw PSDError.truncated }
        if prediction {
            for row in 0..<height {
                let start = row * width
                if sampleBytes == 1 {
                    for index in (start + 1)..<(start + width) { bytes[index] &+= bytes[index - 1] }
                } else {
                    var previous: UInt16 = 0
                    for index in stride(from: start, to: start + width, by: 2) {
                        let delta = UInt16(bytes[index]) << 8 | UInt16(bytes[index + 1])
                        previous &+= delta
                        bytes[index] = UInt8(previous >> 8)
                        bytes[index + 1] = UInt8(truncatingIfNeeded: previous)
                    }
                }
            }
        }
        return bytes
    }

    private static func decodeFull(compression: Int, width: Int, height: Int, data: Data, largeDocument: Bool) throws -> [UInt8] {
        let expected = width * height
        switch compression {
        case 0:
            guard data.count >= expected else { throw PSDError.truncated }
            return Array(data.prefix(expected))
        case 1:
            return try unpackRLE(width: width, height: height, data: data, largeDocument: largeDocument)
        default:
            throw PSDError.unsupportedCompression
        }
    }

    private static func cropRaw(width: Int, height: Int, data: Data, crop: PSDCrop) throws -> [UInt8] {
        let expected = width * height
        guard data.count >= expected else { throw PSDError.truncated }
        var plane = [UInt8](repeating: 0, count: crop.width * crop.height)
        for row in 0..<crop.height {
            let sourceStart = (crop.y + row) * width + crop.x
            let targetStart = row * crop.width
            plane.replaceSubrange(targetStart..<(targetStart + crop.width), with: data[sourceStart..<(sourceStart + crop.width)])
        }
        return plane
    }

    /// A CMYK layer's ink channels as RGB ones, through the document's profile. Photoshop stores CMYK channels inverted
    /// (255 is no ink), and colors as they are, not premultiplied.
    static func rgbPlanes(width: Int, height: Int, cyan: [UInt8], magenta: [UInt8], yellow: [UInt8], black: [UInt8],
                          profile: CMYKProfile) throws -> (red: [UInt8], green: [UInt8], blue: [UInt8]) {
        let count = width * height
        var inks = [UInt8](repeating: 0, count: count * 4)
        for i in 0..<count {
            inks[i * 4] = 255 - cyan[i]; inks[i * 4 + 1] = 255 - magenta[i]
            inks[i * 4 + 2] = 255 - yellow[i]; inks[i * 4 + 3] = 255 - black[i]
        }
        guard let provider = CGDataProvider(data: Data(inks) as CFData),
              let printed = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                                    space: profile.space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
                                    provider: provider, decode: nil, shouldInterpolate: false, intent: .relativeColorimetric),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { throw PSDError.truncated }
        context.setRenderingIntent(.relativeColorimetric)
        context.draw(printed, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let data = context.data?.assumingMemoryBound(to: UInt8.self) else { throw PSDError.truncated }
        var red = [UInt8](repeating: 0, count: count), green = red, blue = red
        // A bitmap context's first row in memory is the top of what's drawn, as the planes are laid out.
        for y in 0..<height {
            let row = data + y * context.bytesPerRow
            for x in 0..<width {
                let i = y * width + x
                red[i] = row[x * 4]; green[i] = row[x * 4 + 1]; blue[i] = row[x * 4 + 2]
            }
        }
        return (red, green, blue)
    }

    static func rgbaImage(width: Int, height: Int, red: [UInt8], green: [UInt8], blue: [UInt8], alpha: [UInt8]) throws -> CGImage {
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let count = width * height
        for i in 0..<count {
            let a = alpha[i]
            pixels[i * 4] = UInt8((UInt16(red[i]) * UInt16(a) + 127) / 255)
            pixels[i * 4 + 1] = UInt8((UInt16(green[i]) * UInt16(a) + 127) / 255)
            pixels[i * 4 + 2] = UInt8((UInt16(blue[i]) * UInt16(a) + 127) / 255)
            pixels[i * 4 + 3] = a
        }
        return try image(width: width, height: height, rgba: pixels)
    }

    static func rgba16Image(width: Int, height: Int, planes: [Int: [UInt8]]) throws -> CGImage {
        let count = width * height
        for channel in [0, 1, 2, -1] {
            if let plane = planes[channel], plane.count < count * 2 { throw PSDError.truncated }
        }
        var pixels = [UInt16](repeating: 0, count: count * 4)
        func sample(_ plane: [UInt8]?, _ offset: Int, missing: UInt32) -> UInt32 {
            guard let plane else { return missing }
            return UInt32(plane[offset]) << 8 | UInt32(plane[offset + 1])
        }
        let red = planes[0], green = planes[1], blue = planes[2], alpha = planes[-1]
        for index in 0..<count {
            let offset = index * 2
            let target = index * 4
            let a = sample(alpha, offset, missing: 65535)
            pixels[target] = UInt16((sample(red, offset, missing: 0) * a + 32767) / 65535)
            pixels[target + 1] = UInt16((sample(green, offset, missing: 0) * a + 32767) / 65535)
            pixels[target + 2] = UInt16((sample(blue, offset, missing: 0) * a + 32767) / 65535)
            pixels[target + 3] = UInt16(a)
        }
        let data = pixels.withUnsafeBytes { Data($0) }
        guard let provider = CGDataProvider(data: data as CFData),
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let image = CGImage(width: width, height: height, bitsPerComponent: 16, bitsPerPixel: 64,
                                  bytesPerRow: width * 8, space: colorSpace,
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue
                                      | CGBitmapInfo.byteOrder16Little.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { throw PSDError.truncated }
        return image
    }

    static func image(width: Int, height: Int, rgba: [UInt8]) throws -> CGImage {
        let bytesPerRow = width * 4
        let data = Data(rgba)
        guard let provider = CGDataProvider(data: data as CFData),
              let image = CGImage(
                width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: bytesPerRow,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue),
                provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { throw PSDError.truncated }
        return image
    }

    static func maskImage(width: Int, height: Int, gray: [UInt8]) throws -> CGImage {
        let data = Data(gray)
        guard let provider = CGDataProvider(data: data as CFData),
              let image = CGImage(
                width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: width,
                space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
                provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { throw PSDError.truncated }
        return image
    }

    private static func unpackRLE(width: Int, height: Int, data: Data, largeDocument: Bool) throws -> [UInt8] {
        var offset = 0
        func next() throws -> UInt8 {
            guard offset < data.count else { throw PSDError.truncated }
            defer { offset += 1 }
            return data[offset]
        }
        var counts = [Int](repeating: 0, count: height)
        for row in 0..<height {
            if largeDocument {
                let a = try next(), b = try next(), c = try next(), d = try next()
                counts[row] = Int(UInt32(a) << 24 | UInt32(b) << 16 | UInt32(c) << 8 | UInt32(d))
            } else {
                let hi = try next(), lo = try next()
                counts[row] = Int(hi) << 8 | Int(lo)
            }
        }
        var plane = [UInt8](repeating: 0, count: width * height)
        for row in 0..<height {
            let end = offset + counts[row]
            guard end <= data.count else { throw PSDError.truncated }
            var written = 0
            while written < width {
                guard offset < end else { throw PSDError.truncated }
                let n = Int8(bitPattern: data[offset])
                offset += 1
                if n >= 0 {
                    let count = Int(n) + 1
                    guard written + count <= width, offset + count <= end else { throw PSDError.truncated }
                    for i in 0..<count { plane[row * width + written + i] = data[offset + i] }
                    offset += count
                    written += count
                } else if n != -128 {
                    let count = 1 - Int(n)
                    guard written + count <= width, offset < end else { throw PSDError.truncated }
                    let value = data[offset]
                    offset += 1
                    for i in 0..<count { plane[row * width + written + i] = value }
                    written += count
                }
            }
            offset = end
        }
        return plane
    }

    private static func unpackRLE(width: Int, height: Int, data: Data, largeDocument: Bool, crop: PSDCrop) throws -> [UInt8] {
        var offset = 0
        func next() throws -> UInt8 {
            guard offset < data.count else { throw PSDError.truncated }
            defer { offset += 1 }
            return data[offset]
        }
        var counts = [Int](repeating: 0, count: height)
        for row in 0..<height {
            if largeDocument {
                let a = try next(), b = try next(), c = try next(), d = try next()
                counts[row] = Int(UInt32(a) << 24 | UInt32(b) << 16 | UInt32(c) << 8 | UInt32(d))
            } else {
                let hi = try next(), lo = try next()
                counts[row] = Int(hi) << 8 | Int(lo)
            }
        }
        var plane = [UInt8](repeating: 0, count: crop.width * crop.height)
        var rowBuffer = [UInt8](repeating: 0, count: width)
        for row in 0..<height {
            let end = offset + counts[row]
            guard end <= data.count else { throw PSDError.truncated }
            guard row >= crop.y, row < crop.y + crop.height else {
                offset = end
                continue
            }
            var written = 0
            while written < width {
                guard offset < end else { throw PSDError.truncated }
                let n = Int8(bitPattern: data[offset])
                offset += 1
                if n >= 0 {
                    let count = Int(n) + 1
                    guard written + count <= width, offset + count <= end else { throw PSDError.truncated }
                    for index in 0..<count { rowBuffer[written + index] = data[offset + index] }
                    offset += count
                    written += count
                } else if n != -128 {
                    let count = 1 - Int(n)
                    guard written + count <= width, offset < end else { throw PSDError.truncated }
                    let value = data[offset]
                    offset += 1
                    for index in 0..<count { rowBuffer[written + index] = value }
                    written += count
                }
            }
            let targetStart = (row - crop.y) * crop.width
            plane.replaceSubrange(targetStart..<(targetStart + crop.width), with: rowBuffer[crop.x..<(crop.x + crop.width)])
            offset = end
        }
        return plane
    }
}
