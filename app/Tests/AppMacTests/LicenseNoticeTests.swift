import AppKit
import XCTest
@testable import IOSPS

final class LicenseNoticeTests: XCTestCase {
    func testPackagedLicenseNoticesResolveAllTextAndSources() throws {
        let notices = try LicenseNotice.load()
        XCTAssertEqual(notices.map(\.id), [
            "xcodegen",
            "actions-checkout",
            "actions-upload-artifact",
            "novacut",
            "compositor",
            "iosps-original-bgm",
            "iosps-original-luts",
            "iosps-original-stickers",
            "iosps-original-print-templates",
            "iosps-original-app-icon",
            "fluentui-emoji",
            "noto-emoji",
            "gtg-color-grading",
            "rhinelab-ui",
            "threejs",
        ])
        XCTAssertTrue(notices.allSatisfy { $0.source.scheme == "https" && $0.source.host == "github.com" })
        for notice in notices[0...10] {
            XCTAssertTrue(notice.text.contains("Permission is hereby granted"))
        }
        XCTAssertTrue(notices[0].text.contains("Copyright (c) 2018 Yonas Kolb"))
        for notice in notices[1...2] {
            XCTAssertTrue(notice.text.contains("Copyright (c) 2018 GitHub, Inc. and contributors"))
        }
        XCTAssertTrue(notices[3].source.path.contains("722178133bc8d82592ddc093382511e3e8e591b2"))
        XCTAssertTrue(notices[4].source.path.contains("4a17b264a93b6da5fa5ff81357e6194ef9ad61a2"))
        XCTAssertTrue(notices[4].text.contains("Copyright (c) 2026 Wonder Assembly LLC"))
        XCTAssertTrue(notices[5].source.path.contains("iosps-studio"))
        XCTAssertTrue(notices[5].text.contains("CC0 1.0 Universal"))
        XCTAssertTrue(notices[5].text.contains("warm-piano.m4a"))
        XCTAssertTrue(notices[6].source.path.contains("iosps-studio"))
        XCTAssertTrue(notices[6].text.contains("CC0 1.0 Universal"))
        XCTAssertTrue(notices[6].text.contains("warm-paper.cube"))
        XCTAssertTrue(notices[7].source.path.contains("iosps-studio"))
        XCTAssertTrue(notices[7].text.contains("CC0 1.0 Universal"))
        XCTAssertTrue(notices[7].text.contains("birthday-cake.png"))
        XCTAssertTrue(notices[8].text.contains("birthday-print-templates.json"))
        XCTAssertTrue(notices[8].text.contains("CC0 1.0 Universal"))
        XCTAssertTrue(notices[9].source.path.contains("iosps-studio"))
        XCTAssertTrue(notices[9].text.contains("CC0 1.0 Universal"))
        XCTAssertTrue(notices[9].text.contains("icon_512x512@2x.png"))
        XCTAssertTrue(notices[10].source.path.contains("1ffb34c752ecf5d402f04cfb4b392c77f57c54bc"))
        XCTAssertTrue(notices[10].text.contains("Copyright (c) Microsoft Corporation"))
        XCTAssertTrue(notices[11].source.path.contains("99701e07d3d1fe1bdbcdb14964547f0fd592966f"))
        XCTAssertTrue(notices[11].text.contains("SIL OPEN FONT LICENSE Version 1.1"))
        XCTAssertTrue(notices[11].text.contains("Apache License"))
        XCTAssertTrue(notices[11].text.contains("Version 2.0"))
        XCTAssertTrue(notices[12].source.path.contains("62fe12d95099b6ce4b0e495e80a13b3f85e23017"))
        XCTAssertTrue(notices[12].text.contains("CC0 1.0 Universal"))
        XCTAssertTrue(notices[12].text.contains("gtg-color-science.cube"))
        XCTAssertTrue(notices[13].source.path.contains("12cc5e4013acb9408f753ff71de6b8492299b7c8"))
        XCTAssertTrue(notices[13].text.contains("Copyright (c) 2026 LBEILC"))
        XCTAssertTrue(notices[13].text.contains("Permission is hereby granted"))
        XCTAssertTrue(notices[14].source.path.contains("r174"))
        XCTAssertTrue(notices[14].text.contains("three.js authors"))
        XCTAssertTrue(notices[14].text.contains("Permission is hereby granted"))
    }

    @MainActor
    func testOfficialChineseAppNameAndBundledAppIconMetadata() {
        XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String, "拾光簿")
        XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String, "拾光簿")
        let iconName = Bundle.main.object(forInfoDictionaryKey: "CFBundleIconName") as? String
            ?? Bundle.main.object(forInfoDictionaryKey: "CFBundleIconFile") as? String
        XCTAssertEqual(iconName, "AppIcon")
        XCTAssertNotNil(NSApp.applicationIconImage)
        XCTAssertGreaterThan(NSApp.applicationIconImage.size.width, 0)
    }
}
