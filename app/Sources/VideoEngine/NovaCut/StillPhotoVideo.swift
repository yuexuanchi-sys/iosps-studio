import AVFoundation
import CoreGraphics
import CoreMedia
import CoreVideo
import CryptoKit
import Foundation
import ImageIO

/// Encodes the oriented source raster for NovaCut's existing held-frame composition path.
enum StillPhotoVideo {
    @concurrent
    static func prepare(from url: URL, in cache: URL) async throws -> URL {
        let bytes = try Data(contentsOf: url, options: .mappedIfSafe)
        let key = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
        let destination = cache.appendingPathComponent(key).appendingPathExtension("mov")
        if FileManager.default.fileExists(atPath: destination.path) { return destination }
        guard let source = CGImageSourceCreateWithData(bytes as CFData, nil),
              let photo = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 1920,
              ] as CFDictionary) else { throw MediaImportError.notPlayable }

        let width = max(2, (photo.width + 1) & ~1)
        let height = max(2, (photo.height + 1) & ~1)
        try FileManager.default.createDirectory(at: cache, withIntermediateDirectories: true)
        let staging = cache.appendingPathComponent(UUID().uuidString).appendingPathExtension("mov")
        defer { try? FileManager.default.removeItem(at: staging) }
        let writer = try AVAssetWriter(outputURL: staging, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.proRes422,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoColorPropertiesKey: [
                AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
                AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
            ],
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height,
        ])
        guard writer.canAdd(input) else { throw MediaImportError.videoNotDecodable }
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? MediaImportError.videoNotDecodable }
        writer.startSession(atSourceTime: .zero)
        do {
            guard let pool = adaptor.pixelBufferPool else { throw MediaImportError.videoNotDecodable }
            let pixels = try makeImageBuffer(photo, pool: pool, width: width, height: height)
            let deadline = ContinuousClock.now + .seconds(5)
            for frame in 0..<3 {
                while !input.isReadyForMoreMediaData {
                    guard writer.status == .writing, ContinuousClock.now < deadline else {
                        throw writer.error ?? MediaImportError.videoNotDecodable
                    }
                    try await Task.sleep(for: .milliseconds(2))
                }
                try Task.checkCancellation()
                guard adaptor.append(pixels, withPresentationTime: CMTime(value: Int64(frame), timescale: 30)) else {
                    throw writer.error ?? MediaImportError.videoNotDecodable
                }
            }
            writer.endSession(atSourceTime: CMTime(value: 3, timescale: 30))
            input.markAsFinished()
            await writer.finishWriting()
            guard writer.status == .completed else { throw writer.error ?? MediaImportError.videoNotDecodable }
            try Task.checkCancellation()
            do {
                try FileManager.default.moveItem(at: staging, to: destination)
            } catch {
                guard FileManager.default.fileExists(atPath: destination.path) else { throw error }
            }
            return destination
        } catch {
            if writer.status == .writing { writer.cancelWriting() }
            throw error
        }
    }

    private static func makeImageBuffer(_ photo: CGImage, pool: CVPixelBufferPool, width: Int, height: Int) throws -> CVPixelBuffer {
        var storage: CVPixelBuffer?
        let result = CVPixelBufferPoolCreatePixelBuffer(nil, pool, &storage)
        guard result == kCVReturnSuccess, let storage,
              CVPixelBufferLockBaseAddress(storage, []) == kCVReturnSuccess else {
            throw MediaImportError.videoNotDecodable
        }
        defer { CVPixelBufferUnlockBaseAddress(storage, []) }
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: CVPixelBufferGetBaseAddress(storage), width: width, height: height,
            bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(storage), space: space,
            bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        ) else { throw MediaImportError.videoNotDecodable }
        let bounds = CGRect(x: 0, y: 0, width: width, height: height)
        context.setFillColor(CGColor(gray: 0, alpha: 1))
        context.fill(bounds)
        context.interpolationQuality = .high
        context.draw(photo, in: bounds)
        return storage
    }
}
