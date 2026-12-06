import Foundation
import XCTest
@testable import TemplateKit

final class StudioAssetFormatsTests: XCTestCase {
    func testBuiltInExtensionsAndTemplatesValidateCleanly() throws {
        XCTAssertGreaterThanOrEqual(StudioBuiltInExtensions.effectPresets.count, 5)
        for preset in StudioBuiltInExtensions.effectPresets {
            _ = try preset.validated()
        }

        XCTAssertGreaterThanOrEqual(StudioBuiltInExtensions.photoTemplates.count, 2)
        for tpl in StudioBuiltInExtensions.photoTemplates {
            let valid = try tpl.validated()
            XCTAssertTrue(valid.usesPlaceholderMedia)
        }

        let movieTemplates = StudioBuiltInExtensions.movieTemplates()
        XCTAssertGreaterThanOrEqual(movieTemplates.count, 3)
        for tpl in movieTemplates {
            let valid = try tpl.validated()
            XCTAssertTrue(valid.usesPlaceholderMedia)
            XCTAssertNotNil(valid.template.scenes.first?.filterID)
        }

        XCTAssertGreaterThanOrEqual(StudioBuiltInExtensions.videoTemplates.count, 3)
        for tpl in StudioBuiltInExtensions.videoTemplates {
            let valid = try tpl.validated()
            XCTAssertTrue(valid.usesPlaceholderMedia)
            XCTAssertFalse(valid.slots.isEmpty)
        }
    }

    func testShareablePackageRoundTripsPlaceholdersOnlyAndOptionalEmbeddedAssets() throws {
        let photoTpl = try XCTUnwrap(StudioBuiltInExtensions.photoTemplates.first)
        let placeholderPkg = StudioTemplatePackage(
            category: .photoTemplates,
            privacyMode: .placeholdersOnly,
            photoTemplate: photoTpl
        )
        let encoded = try StudioTemplatePackage.encodeJSON(placeholderPkg)
        let decoded = try StudioTemplatePackage.decodeJSON(encoded)
        XCTAssertEqual(decoded.category, .photoTemplates)
        XCTAssertEqual(decoded.privacyMode, .placeholdersOnly)
        XCTAssertFalse(decoded.containsPersonalMedia)
        XCTAssertTrue(decoded.embeddedAssets.isEmpty)
        XCTAssertEqual(decoded.photoTemplate, photoTpl)

        let fakePNG = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00])
        let embedded = StudioTemplatePackage.EmbeddedAsset(
            assetID: "custom-sticker-1",
            displayName: "测试贴纸",
            kind: .stickerPNG,
            fileName: "custom-sticker-1.png",
            sha256: "abc123",
            dataBase64: fakePNG.base64EncodedString()
        )
        let bundledPkg = StudioTemplatePackage(
            category: .photoTemplates,
            privacyMode: .includeSelectedCustomAssets,
            photoTemplate: photoTpl,
            embeddedAssets: [embedded]
        )
        let bundledData = try StudioTemplatePackage.encodeJSON(bundledPkg)
        let bundledDecoded = try StudioTemplatePackage.decodeJSON(bundledData)
        XCTAssertEqual(bundledDecoded.embeddedAssets.count, 1)
        XCTAssertEqual(try bundledDecoded.embeddedAssets[0].decodedData(), fakePNG)
    }

    func testPackageAndPresetValidationRejectsCorruptOrUnsafeInputs() {
        let badVersion = Data(#"{"schemaVersion":99,"packageID":"x","appName":"拾光簿","exportedAt":"2026-12-05T00:00:00Z","category":"photoTemplates","privacyMode":"placeholdersOnly","containsPersonalMedia":false,"embeddedAssets":[]}"#.utf8)
        XCTAssertThrowsError(try StudioTemplatePackage.decodeJSON(badVersion))

        let badEffect = StudioEffectPreset(
            id: "bad-fx",
            name: "越界特效",
            subtitle: "",
            target: .photo,
            photo: StudioPhotoEffectParameters(brightness: 999)
        )
        XCTAssertThrowsError(try badEffect.validated())

        let unsafeAsset = StudioTemplatePackage.EmbeddedAsset(
            assetID: "evil",
            displayName: "越界路径",
            kind: .stickerPNG,
            fileName: "../secret.png",
            sha256: "00",
            dataBase64: Data([1, 2, 3]).base64EncodedString()
        )
        let unsafePkg = StudioTemplatePackage(
            category: .videoTemplates,
            privacyMode: .includeSelectedCustomAssets,
            videoTemplate: StudioBuiltInExtensions.videoTemplates.first,
            embeddedAssets: [unsafeAsset]
        )
        XCTAssertThrowsError(try unsafePkg.validated())
    }

    func testMemoryTemplateEncodeDecodeRoundTripWithFilterID() throws {
        let movie = try XCTUnwrap(StudioBuiltInExtensions.movieTemplates().first)
        let data = try JSONEncoder().encode(movie.template)
        let decoded = try JSONDecoder().decode(MemoryTemplate.self, from: data)
        XCTAssertEqual(decoded, movie.template)
        XCTAssertEqual(decoded.scenes.first?.filterID, "gtg-color-science")
    }
}
