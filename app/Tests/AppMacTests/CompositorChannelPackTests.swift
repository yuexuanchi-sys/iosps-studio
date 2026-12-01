import Accelerate
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import IOSPS

final class CompositorChannelPackTests: XCTestCase {
    private let width = 64
    private let height = 48

    @MainActor
    func testChannelPackAndSplitChannelsRoundTripPixelByPixel() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        // Four distinctly patterned grayscale images (R, G, B, A).
        // Alpha includes 255 (opaque), 128 (semi-transparent), and 0 (fully transparent corner).
        let expectedRed = makePattern { x, y in
            if x < 24 && y < 20 { return 220 }
            return UInt8(32 + (x * 160) / (width - 1))
        }
        let expectedGreen = makePattern { x, y in
            if x >= 36 && y < 20 { return 190 }
            return UInt8(24 + (y * 180) / (height - 1))
        }
        let expectedBlue = makePattern { x, y in
            if x < 24 && y >= 26 { return 240 }
            return UInt8(48 + ((x + y) * 140) / (width + height - 2))
        }
        let expectedAlpha = makePattern { x, y in
            if x >= 40 && y >= 28 { return 0 }
            if y >= 20 && y < 28 { return 128 }
            return 255
        }

        let files: [(String, [UInt8])] = [
            ("Red", expectedRed),
            ("Green", expectedGreen),
            ("Blue", expectedBlue),
            ("Alpha", expectedAlpha),
        ]
        var urls: [URL] = []
        for (name, plane) in files {
            let url = directory.appendingPathComponent("\(name).png")
            try writeGrayscalePNG(plane, width: width, height: height, to: url)
            urls.append(url)
        }

        let workspace = ProjectWorkspace()
        await workspace.receive(urls, into: workspace.current.id)
        let session = workspace.current.session

        // Add an adjustment layer named "Red" on top to verify defaultSource ignores adjustment layers.
        session.addAdjustment(.invert)
        let adjustmentID = try XCTUnwrap(session.activeLayerID)
        session.renameLayer(adjustmentID, to: "Red")

        let snapshot = try XCTUnwrap(session.projectSnapshot())
        let defaults = ChannelPack.Channel.allCases.map {
            ChannelPack.defaultSource(for: $0, in: snapshot.manifest.layers)
        }
        for (channel, source) in zip(ChannelPack.Channel.allCases, defaults) {
            guard case .layer(let id) = source else {
                XCTFail("Expected layer match for \(channel.rawValue), got \(source)")
                return
            }
            let record = try XCTUnwrap(snapshot.manifest.layers.first { $0.id == id })
            XCTAssertNil(record.adjustment, "Channel Pack defaultSource must skip adjustment layers.")
            XCTAssertEqual(record.name, channel.rawValue)
        }

        // Pack into straight RGBA PNG and verify every single pixel in the encoded PNG (including under alpha == 0).
        let packed = try await ImageExporter.shared.channelPack(snapshot, sources: defaults, width: width, height: height)
        let attachment = XCTAttachment(data: packed.data, uniformTypeIdentifier: UTType.png.identifier)
        attachment.name = "channel-pack-straight-rgba.png"
        attachment.lifetime = .keepAlways
        add(attachment)

        let decodedStraight = try decodeStraightRGBA(packed.data)
        XCTAssertEqual(decodedStraight.width, width)
        XCTAssertEqual(decodedStraight.height, height)
        for index in 0..<(width * height) {
            XCTAssertEqual(decodedStraight.bytes[index * 4 + 0], expectedRed[index], "R mismatch at pixel \(index)")
            XCTAssertEqual(decodedStraight.bytes[index * 4 + 1], expectedGreen[index], "G mismatch at pixel \(index)")
            XCTAssertEqual(decodedStraight.bytes[index * 4 + 2], expectedBlue[index], "B mismatch at pixel \(index)")
            XCTAssertEqual(decodedStraight.bytes[index * 4 + 3], expectedAlpha[index], "A mismatch at pixel \(index)")
        }

        // Round-trip through S-14 Split Channels using an imported packed PNG (alpha in {64, 128, 255}).
        let roundTripAlpha = makePattern { x, y in
            if x >= 40 && y >= 28 { return 64 }
            if y >= 20 && y < 28 { return 128 }
            return 255
        }
        let roundTripAlphaURL = directory.appendingPathComponent("AlphaRoundTrip.png")
        try writeGrayscalePNG(roundTripAlpha, width: width, height: height, to: roundTripAlphaURL)
        await workspace.receive([roundTripAlphaURL], into: workspace.current.id)
        let alphaRTID = try XCTUnwrap(session.activeLayerID)
        let rtSnapshot = try XCTUnwrap(session.projectSnapshot())
        var rtSources = defaults
        rtSources[3] = .layer(alphaRTID)
        let rtPacked = try await ImageExporter.shared.channelPack(rtSnapshot, sources: rtSources, width: width, height: height)
        let packedFile = directory.appendingPathComponent("PackedTexture.png")
        try rtPacked.data.write(to: packedFile)

        let splitWorkspace = ProjectWorkspace()
        await splitWorkspace.receive([packedFile], into: splitWorkspace.current.id)
        let splitSession = splitWorkspace.current.session
        let sourceLayerID = try XCTUnwrap(splitSession.activeLayerID)
        XCTAssertTrue(splitSession.canSplitChannels)

        splitSession.splitChannels()
        let splitLayers = try XCTUnwrap(splitSession.document?.layers)
        XCTAssertEqual(splitLayers.count, 5)
        let group = try XCTUnwrap(splitLayers.first { $0.isGroup })
        XCTAssertEqual(group.name, "PackedTexture")
        let children = splitLayers.filter { $0.parentID == group.id }
        // Stored bottom-to-top: Alpha, Blue, Green, Red (displayed top-to-bottom as Red, Green, Blue, Alpha).
        XCTAssertEqual(children.map(\.name), ["Alpha", "Blue", "Green", "Red"])

        let expectedByName: [String: [UInt8]] = [
            "Red": expectedRed, "Green": expectedGreen, "Blue": expectedBlue, "Alpha": roundTripAlpha,
        ]
        for child in children {
            let expected = try XCTUnwrap(expectedByName[child.name])
            let actual = try ChannelPack.gray(try XCTUnwrap(child.asset?.image), width: width, height: height)
            for index in 0..<(width * height) {
                let tolerance = child.name == "Alpha" || roundTripAlpha[index] == 255 ? 0 : 4
                XCTAssertLessThanOrEqual(abs(Int(actual[index]) - Int(expected[index])), tolerance,
                                         "Split channel \(child.name) mismatch at pixel \(index): got \(actual[index]), expected \(expected[index])")
            }
        }

        // Re-pack directly from the split layers using defaultSource and verify opaque pixels round-trip identically.
        let splitSnapshot = try XCTUnwrap(splitSession.projectSnapshot())
        let repackedSources = ChannelPack.Channel.allCases.map {
            ChannelPack.defaultSource(for: $0, in: splitSnapshot.manifest.layers)
        }
        let repacked = try await ImageExporter.shared.channelPack(splitSnapshot, sources: repackedSources, width: width, height: height)
        let repackedRGBA = try decodeStraightRGBA(repacked.data)
        for index in 0..<(width * height) where roundTripAlpha[index] == 255 {
            XCTAssertEqual(repackedRGBA.bytes[index * 4 + 0], expectedRed[index])
            XCTAssertEqual(repackedRGBA.bytes[index * 4 + 1], expectedGreen[index])
            XCTAssertEqual(repackedRGBA.bytes[index * 4 + 2], expectedBlue[index])
            XCTAssertEqual(repackedRGBA.bytes[index * 4 + 3], 255)
        }

        // Split Channels is a single undoable step.
        splitSession.undo()
        XCTAssertEqual(splitSession.document?.layers.count, 1)
        XCTAssertEqual(splitSession.document?.layers.first?.id, sourceLayerID)
        splitSession.redo()
        XCTAssertEqual(splitSession.document?.layers.count, 5)
    }

    @MainActor
    func testChannelPackDefaultsEmptyChannelsAndInvalidTargetGuards() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let workspace = ProjectWorkspace()
        let session = workspace.current.session
        session.createDocument(width: 32, height: 32, emptyLayer: false)
        session.addAdjustment(.invert)
        let adjustmentID = try XCTUnwrap(session.activeLayerID)
        let originalSnapshot = try XCTUnwrap(session.projectSnapshot())

        // With no pixel/group layers, defaultSource falls back to Black (RGB) and White (Alpha).
        let defaults = ChannelPack.Channel.allCases.map {
            ChannelPack.defaultSource(for: $0, in: originalSnapshot.manifest.layers)
        }
        XCTAssertEqual(defaults, [.black, .black, .black, .white])
        let constantPacked = try await ImageExporter.shared.channelPack(originalSnapshot, sources: defaults, width: 32, height: 32)
        let constantRGBA = try decodeStraightRGBA(constantPacked.data)
        XCTAssertEqual(Array(constantRGBA.bytes.prefix(4)), [0, 0, 0, 255])

        // Adjustment layer or missing UUID is rejected without mutating the document.
        do {
            _ = try await ImageExporter.shared.channelPack(originalSnapshot, sources: [.layer(adjustmentID), .black, .black, .white],
                                                           width: 32, height: 32)
            XCTFail("Expected adjustment layer source to be rejected.")
        } catch let error as ProjectError {
            XCTAssertEqual(error.localizedDescription, ProjectError.missingImage.localizedDescription)
        }
        do {
            _ = try await ImageExporter.shared.channelPack(originalSnapshot, sources: [.layer(UUID()), .black, .black, .white],
                                                           width: 32, height: 32)
            XCTFail("Expected missing layer source to be rejected.")
        } catch let error as ProjectError {
            XCTAssertEqual(error.localizedDescription, ProjectError.missingImage.localizedDescription)
        }
        do {
            _ = try await ImageExporter.shared.channelPack(originalSnapshot, sources: [.black, .white], width: 32, height: 32)
            XCTFail("Expected invalid channel count to be rejected.")
        } catch let error as ExportError {
            XCTAssertEqual(error.localizedDescription, ExportError.tooLarge.localizedDescription)
        }
        XCTAssertEqual(session.document?.layers.map(\.id), [adjustmentID])

        // canSplitChannels rejects adjustment layers, folders, mask targets, and multi-layer selection.
        XCTAssertFalse(session.canSplitChannels)
        session.addGroup()
        XCTAssertFalse(session.canSplitChannels)

        let imageURL = directory.appendingPathComponent("Sample.png")
        try writeGrayscalePNG([UInt8](repeating: 180, count: 32 * 32), width: 32, height: 32, to: imageURL)
        await workspace.receive([imageURL], into: workspace.current.id)
        let layerID = try XCTUnwrap(session.activeLayerID)
        XCTAssertTrue(session.canSplitChannels)

        session.addLayerMask(revealing: true)
        XCTAssertTrue(session.isMaskSelected)
        XCTAssertFalse(session.canSplitChannels)

        session.selectLayerTarget(layerID, mask: false)
        XCTAssertTrue(session.canSplitChannels)
        session.selectLayers([layerID, adjustmentID], primary: layerID)
        XCTAssertFalse(session.canSplitChannels)
    }

    // MARK: - Helpers

    private func makeDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func makePattern(_ value: (Int, Int) -> UInt8) -> [UInt8] {
        var result = [UInt8](repeating: 0, count: width * height)
        for y in 0..<height {
            for x in 0..<width {
                result[y * width + x] = value(x, y)
            }
        }
        return result
    }

    private func writeGrayscalePNG(_ plane: [UInt8], width: Int, height: Int, to url: URL) throws {
        var rgba = [UInt8](repeating: 255, count: width * height * 4)
        for index in 0..<(width * height) {
            let gray = plane[index]
            rgba[index * 4 + 0] = gray
            rgba[index * 4 + 1] = gray
            rgba[index * 4 + 2] = gray
        }
        let image = try ChannelPack.image(rgba, width: width, height: height, opaque: true)
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
    }

    private func decodeStraightRGBA(_ pngData: Data) throws -> (width: Int, height: Int, bytes: [UInt8]) {
        let source = try XCTUnwrap(CGImageSourceCreateWithData(pngData as CFData, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        var format = vImage_CGImageFormat(
            bitsPerComponent: 8, bitsPerPixel: 32,
            colorSpace: Unmanaged.passUnretained(CGColorSpace(name: CGColorSpace.sRGB)!),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
            version: 0, decode: nil, renderingIntent: .defaultIntent
        )
        var buffer = vImage_Buffer()
        let status = vImageBuffer_InitWithCGImage(&buffer, &format, nil, image, vImage_Flags(kvImageNoFlags))
        XCTAssertEqual(status, kvImageNoError)
        defer { free(buffer.data) }
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        for y in 0..<image.height {
            let row = buffer.data.advanced(by: y * buffer.rowBytes).assumingMemoryBound(to: UInt8.self)
            for x in 0..<(image.width * 4) {
                bytes[y * image.width * 4 + x] = row[x]
            }
        }
        return (image.width, image.height, bytes)
    }
}
