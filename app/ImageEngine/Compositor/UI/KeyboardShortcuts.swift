import AppKit
import Foundation
import SwiftUI

nonisolated struct ShortcutChord: Codable, Equatable, Hashable, Sendable {
    var key: String
    var modifiers: Int
    init(_ key: String, _ modifiers: Int = 0) { self.key = key; self.modifiers = modifiers }
    /// No key: one the person cleared, or a menu command that ships without one until the person gives it one.
    static let unassigned = ShortcutChord("")
    var isNone: Bool { key.isEmpty }
    // Stable stored bits: Command, Option, Control, Shift.
    init(_ event: NSEvent) {
        let flags = event.modifierFlags
        modifiers = (flags.contains(.command) ? 1 : 0) | (flags.contains(.option) ? 2 : 0)
            | (flags.contains(.control) ? 4 : 0) | (flags.contains(.shift) ? 8 : 0)
        switch event.keyCode {
        case 51, 117: key = "\u{7f}"
        case 36, 76: key = "\r"
        case 53: key = "\u{1b}"
        case 48: key = "\t"
        case 49: key = " "
        case 123: key = "\u{f702}"
        case 124: key = "\u{f703}"
        case 125: key = "\u{f701}"
        case 126: key = "\u{f700}"
        default:
            let typed = event.charactersIgnoringModifiers?.lowercased() ?? ""
            key = ["{": "[", "}": "]", "+": "=", "_": "-" ][typed] ?? typed
        }
    }
    var eventModifiers: EventModifiers {
        var flags: EventModifiers = []
        if modifiers & 1 != 0 { flags.insert(.command) }
        if modifiers & 2 != 0 { flags.insert(.option) }
        if modifiers & 4 != 0 { flags.insert(.control) }
        if modifiers & 8 != 0 { flags.insert(.shift) }
        return flags
    }
    /// What SwiftUI applies to a menu item or button. The list records Delete as U+007F, as NSEvent reports it;
    /// SwiftUI's Delete key equivalent is U+0008.
    var keyboardShortcut: KeyboardShortcut? {
        key.first.map { KeyboardShortcut($0 == "\u{7f}" ? .delete : KeyEquivalent($0), modifiers: eventModifiers) }
    }
    /// A key equivalent as the list records it: SwiftUI's `.delete` (U+0008) is the Delete key, recorded as U+007F.
    static func recorded(_ key: KeyEquivalent) -> String {
        key == .delete ? "\u{7f}" : String(key.character)
    }
    var cocoaModifiers: NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if modifiers & 1 != 0 { flags.insert(.command) }
        if modifiers & 2 != 0 { flags.insert(.option) }
        if modifiers & 4 != 0 { flags.insert(.control) }
        if modifiers & 8 != 0 { flags.insert(.shift) }
        return flags
    }
    var label: String {
        if isNone { return "无" }
        let special = ["\u{7f}": "退格", "\r": "回车", "\u{1b}": "Esc", "\t": "Tab", " ": "空格",
                       "\u{f702}": "←", "\u{f703}": "→", "\u{f701}": "↓", "\u{f700}": "↑"]
        return (modifiers & 4 != 0 ? "⌃" : "") + (modifiers & 2 != 0 ? "⌥" : "")
            + (modifiers & 8 != 0 ? "⇧" : "") + (modifiers & 1 != 0 ? "⌘" : "")
            + (special[key] ?? key.uppercased())
    }
    func event(like event: NSEvent) -> NSEvent? {
        let codes: [String: UInt16] = ["\u{7f}": 51, "\r": 36, "\u{1b}": 53, "\t": 48, " ": 49,
                                       "\u{f702}": 123, "\u{f703}": 124, "\u{f701}": 125, "\u{f700}": 126,
                                       "=": 24, "-": 27]
        let shifted = modifiers & 8 != 0 ? (["[": "{", "]": "}", "=": "+", "-": "_"][key] ?? key) : key
        return NSEvent.keyEvent(with: event.type, location: event.locationInWindow, modifierFlags: cocoaModifiers,
            timestamp: event.timestamp, windowNumber: event.windowNumber, context: nil,
            characters: shifted, charactersIgnoringModifiers: shifted, isARepeat: event.isARepeat,
            keyCode: codes[key] ?? 0xffff)
    }
}

struct ShortcutDefinition: Identifiable {
    let title: String
    let group: String
    let original: ShortcutChord
    var id: String { "\(group):\(title)" }
    var displayTitle: String {
        switch title {
        case "Undo": "撤销"
        case "Redo": "重做"
        case "New Canvas": "新建画布"
        case "Open Project": "打开工程"
        case "Save": "保存工程"
        case "Save As": "另存工程"
        case "Export PNG": "导出 PNG"
        case "Export As": "导出为"
        case "Close Project": "关闭工程"
        case "Fit Canvas": "适合窗口"
        case "Search Commands": "搜索命令"
        case "Actual Pixels": "实际像素"
        case "Zoom In": "放大"
        case "Zoom Out": "缩小"
        case "Show Transform Controls": "显示变换控件"
        case "Hide Compositor": "隐藏其他应用"
        case "Cut": "剪切"
        case "Copy": "复制"
        case "Copy Merged": "复制合并画面"
        case "Paste": "粘贴"
        case "Fill with Foreground": "填充前景色"
        case "Fill with Background": "填充背景色"
        case "Content-Aware Fill": "内容感知填充"
        case "Select All": "全选"
        case "Deselect": "取消选择"
        case "Inverse Selection": "反选"
        case "Select Subject": "选择主体"
        case "Last Filter": "上次滤镜"
        case "Curves": AdjustmentKind.curves.displayName
        case "Levels": AdjustmentKind.levels.displayName
        case "Hue/Saturation": AdjustmentKind.hsv.displayName
        case "Invert Pixels / Mask": "反相像素 / 蒙版"
        case "Canvas Size": "画布大小"
        case "Image Size": "图像大小"
        case "Transform Layer / Selection": "自由变换图层 / 选区"
        case "Duplicate / Layer via Copy": "复制图层 / 通过拷贝的图层"
        case "Toggle Clipping Mask": "切换剪贴蒙版"
        case "Group Layers": "编组图层"
        case "Ungroup Layers": "取消编组"
        case "New Blank Layer": "新建空白图层"
        case "Move Layer Up": "上移一层"
        case "Move Layer Down": "下移一层"
        case "Merge Layers": "合并图层"
        case "Show Grid": "显示网格"
        case "Show Guides": "显示参考线"
        case "Show Rulers": "显示标尺"
        case "Snap": "吸附"
        case "Lock Guides": "锁定参考线"
        case "CMYK Proof Colors": "CMYK 印刷打样预览"
        case "CMYK Gamut Warning": "CMYK 超色域警告"
        case "Toggle Fullscreen: the canvas alone on black (Esc also leaves)": "切换全屏画布（Esc 也可退出）"
        case "Select tool": "空闲光标"
        case "Move / Transform tool": "移动 / 变换工具"
        case "Hand tool": "抓手工具"
        case "Zoom tool": "缩放工具"
        case "Brush tool": "画笔工具"
        case "Eraser": "橡皮擦"
        case "Spot Healing": "污点修复画笔"
        case "Clone Stamp": "仿制图章"
        case "Type tool": "文字工具"
        case "Gradient tool": "渐变工具"
        case "Shape tool": "形状工具"
        case "Eyedropper tool": "吸管工具"
        case "Marquee / cycle shape": "选框工具 / 切换形状"
        case "Magic": "魔棒 / 对象选择"
        case "Lasso / cycle mode": "套索工具 / 切换模式"
        case "Blur / Smudge / Liquify": "模糊 / 涂抹 / 液化"
        case "Crop tool": "裁剪工具"
        case "Swap foreground/background": "交换前景色与背景色"
        case "Reset colors": "恢复默认黑白色"
        case "Cycle tool mode": "切换当前工具模式"
        case "Temporary Hand tool (hold)": "临时抓手工具（按住）"
        case "Delete selection / layer / effect / lasso point": "删除选区 / 图层 / 样式 / 套索节点"
        case "Apply current canvas operation": "确认当前画布操作"
        case "Cancel current canvas operation": "取消当前画布操作"
        case "Decrease brush size": "减小画笔大小"
        case "Increase brush size": "增大画笔大小"
        case "Decrease brush hardness": "减小画笔硬度"
        case "Increase brush hardness": "增大画笔硬度"
        case "Previous blend mode": "上一个混合模式"
        case "Next blend mode": "下一个混合模式"
        case "Cycle shape kind": "切换形状类型"
        case "Finish editing text": "完成文字编辑"
        case "Decrease tracking": "减小字距"
        case "Increase tracking": "增大字距"
        case "Decrease leading": "减小行距"
        case "Increase leading": "增大行距"
        case "Decrease tracking by 10": "大幅减小字距"
        case "Increase tracking by 10": "大幅增大字距"
        case "Decrease leading by 10": "大幅减小行距"
        case "Increase leading by 10": "大幅增大行距"
        case "Toggle Levels preview": "切换色阶预览"
        default:
            if title.hasPrefix("Opacity digit "), let digit = title.dropFirst("Opacity digit ".count).first {
                "不透明度数字 \(digit)（连按两位设精确百分比）"
            } else if title.hasPrefix("Nudge ") {
                title.replacingOccurrences(of: "Nudge ", with: "微调")
                    .replacingOccurrences(of: "Left", with: "向左")
                    .replacingOccurrences(of: "Right", with: "向右")
                    .replacingOccurrences(of: "Up", with: "向上")
                    .replacingOccurrences(of: "Down", with: "向下")
                    .replacingOccurrences(of: " px", with: " 像素")
            } else if title.hasPrefix("Move selected pixels ") {
                title.replacingOccurrences(of: "Move selected pixels ", with: "移动选区像素")
                    .replacingOccurrences(of: "Left", with: "向左")
                    .replacingOccurrences(of: "Right", with: "向右")
                    .replacingOccurrences(of: "Up", with: "向上")
                    .replacingOccurrences(of: "Down", with: "向下")
                    .replacingOccurrences(of: " px", with: " 像素")
            } else {
                title
            }
        }
    }
    static func groupDisplayName(_ group: String) -> String {
        switch group {
        case "Menus": "菜单栏"
        case "Canvas & Layers": "画布与图层"
        case "Text Editing": "文字编辑"
        default: group
        }
    }
    var isMenu: Bool { group == "Menus" }

    static let all: [ShortcutDefinition] = {
        func entry(_ title: String, _ key: String, _ modifiers: Int = 0, menu: Bool = false) -> ShortcutDefinition {
            .init(title: title, group: menu ? "Menus" : "Canvas & Layers", original: ShortcutChord(key, modifiers))
        }
        var result: [ShortcutDefinition] = [
            entry("Undo", "z", 1, menu: true), entry("Redo", "z", 9, menu: true),
            entry("New Canvas", "n", 1, menu: true), entry("Open Project", "o", 1, menu: true),
            entry("Save", "s", 1, menu: true), entry("Save As", "s", 9, menu: true),
            entry("Export PNG", "e", 9, menu: true), entry("Export As", "s", 11, menu: true),
            entry("Close Project", "w", 1, menu: true), entry("Fit Canvas", "0", 1, menu: true), entry("Search Commands", "f", 1, menu: true),
            entry("Actual Pixels", "1", 1, menu: true), entry("Zoom In", "=", 1, menu: true),
            entry("Zoom Out", "-", 1, menu: true), entry("Show Transform Controls", "h", 1, menu: true),
            entry("Hide Compositor", "h", 3, menu: true), entry("Cut", "x", 1, menu: true),
            entry("Copy", "c", 1, menu: true), entry("Copy Merged", "c", 9, menu: true),
            entry("Paste", "v", 1, menu: true), entry("Fill with Foreground", "\u{7f}", 2, menu: true),
            entry("Fill with Background", "\u{7f}", 1, menu: true), entry("Content-Aware Fill", "\u{7f}", 8, menu: true),
            entry("Select All", "a", 1, menu: true), entry("Deselect", "d", 1, menu: true),
            entry("Inverse Selection", "i", 9, menu: true), entry("Select Subject", "a", 3, menu: true),
            entry("Last Filter", "f", 5, menu: true), entry("Curves", "m", 1, menu: true), entry("Levels", "l", 1, menu: true),
            entry("Hue/Saturation", "u", 1, menu: true), entry("Invert Pixels / Mask", "i", 1, menu: true),
            entry("Canvas Size", "c", 3, menu: true), entry("Image Size", "i", 3, menu: true),
            entry("Transform Layer / Selection", "t", 1, menu: true), entry("Duplicate / Layer via Copy", "j", 1, menu: true),
            entry("Toggle Clipping Mask", "g", 3, menu: true), entry("Group Layers", "g", 1, menu: true),
            entry("Ungroup Layers", "g", 9, menu: true),
            entry("New Blank Layer", "n", 9, menu: true), entry("Move Layer Up", "]", 1, menu: true),
            entry("Move Layer Down", "[", 1, menu: true), entry("Merge Layers", "e", 1, menu: true),
            entry("Show Grid", "'", 1, menu: true), entry("Show Guides", ";", 1, menu: true),
            entry("Show Rulers", "r", 1, menu: true), entry("Snap", ";", 9, menu: true),
            entry("Lock Guides", ";", 3, menu: true),
            // No key by default, so they aren't hit by mistake; Photoshop's are ⌘Y and ⇧⌘Y.
            .init(title: "CMYK Proof Colors", group: "Menus", original: .unassigned),
            .init(title: "CMYK Gamut Warning", group: "Menus", original: .unassigned),
        ]
        for (title, key) in [("Toggle Fullscreen: the canvas alone on black (Esc also leaves)", "f"), ("Select tool", "a"), ("Move / Transform tool", "v"), ("Hand tool", "h"),
            ("Zoom tool", "z"), ("Brush tool", "b"), ("Eraser", "e"), ("Spot Healing", "j"),
            ("Clone Stamp", "s"), ("Type tool", "t"), ("Gradient tool", "g"), ("Shape tool", "u"),
            ("Eyedropper tool", "i"), ("Marquee / cycle shape", "m"), ("Magic", "w"),
            ("Lasso / cycle mode", "l"), ("Blur / Smudge / Liquify", "r"), ("Crop tool", "c"),
            ("Swap foreground/background", "x"), ("Reset colors", "d"), ("Cycle tool mode", "\t"),
            ("Temporary Hand tool (hold)", " "), ("Delete selection / layer / effect / lasso point", "\u{7f}"),
            ("Apply current canvas operation", "\r"), ("Cancel current canvas operation", "\u{1b}"),
            ("Decrease brush size", "["), ("Increase brush size", "]")] {
            result.append(entry(title, key))
        }
        result += [entry("Decrease brush hardness", "[", 8), entry("Increase brush hardness", "]", 8),
                   entry("Previous blend mode", "-", 8), entry("Next blend mode", "=", 8),
                   entry("Cycle shape kind", "u", 8)]
        for digit in 0...9 { result.append(entry("Opacity digit \(digit) (type two for exact %)", String(digit))) }
        for (direction, key) in [("Left", "\u{f702}"), ("Right", "\u{f703}"), ("Up", "\u{f700}"), ("Down", "\u{f701}")] {
            result += [entry("Nudge \(direction) 1 px", key), entry("Nudge \(direction) 10 px", key, 8),
                       entry("Move selected pixels \(direction) 1 px", key, 1), entry("Move selected pixels \(direction) 10 px", key, 9)]
        }
        result.append(.init(title: "Finish editing text", group: "Text Editing", original: ShortcutChord("\r", 1)))
        for (title, key) in [("Decrease tracking", "\u{f702}"), ("Increase tracking", "\u{f703}"),
                             ("Decrease leading", "\u{f700}"), ("Increase leading", "\u{f701}")] {
            result.append(.init(title: title, group: "Text Editing", original: ShortcutChord(key, 2)))
            result.append(.init(title: title + " by 10", group: "Text Editing", original: ShortcutChord(key, 10)))
        }
        result.append(entry("Toggle Levels preview", "p", 2))
        return result
    }()
}

@MainActor @Observable
final class ShortcutSettings {
    static let shared: ShortcutSettings = {
        #if DEBUG
        if let suite = ProcessInfo.processInfo.environment["IOSPS_TEST_SHORTCUT_SUITE"],
           let defaults = UserDefaults(suiteName: suite) {
            return ShortcutSettings(defaults: defaults)
        }
        #endif
        return ShortcutSettings()
    }()
    private(set) var overrides: [String: ShortcutChord] = [:]
    @ObservationIgnored private let panel = FloatingPanelController(name: "keyboardShortcuts")
    private static let storageKey = "keyboardShortcuts.v1"
    private let defaults: UserDefaults
    /// `defaults` is the app's own everywhere but tests, which use a throwaway suite.
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        guard let data = defaults.data(forKey: Self.storageKey),
              let saved = try? JSONDecoder().decode([String: ShortcutChord].self, from: data) else { return }
        // Saved shortcuts are taken one at a time, keeping each that still fits: one for a command that has since gone,
        // or one a new default now takes, drops alone rather than taking every other saved shortcut with it.
        let known = Set(ShortcutDefinition.all.map(\.id))
        var accepted: [String: ShortcutChord] = [:]
        for (id, chord) in saved.sorted(by: { $0.key < $1.key }) where known.contains(id) {
            var trial = accepted
            trial[id] = chord
            if Self.problem(in: trial) == nil { accepted = trial }
        }
        overrides = accepted
    }
    func chord(_ definition: ShortcutDefinition) -> ShortcutChord { overrides[definition.id] ?? definition.original }
    func menu(_ key: KeyEquivalent, modifiers: EventModifiers) -> ShortcutChord {
        let bits = (modifiers.contains(.command) ? 1 : 0) | (modifiers.contains(.option) ? 2 : 0)
            | (modifiers.contains(.control) ? 4 : 0) | (modifiers.contains(.shift) ? 8 : 0)
        let original = ShortcutChord(ShortcutChord.recorded(key), bits)
        guard let definition = ShortcutDefinition.all.first(where: { $0.isMenu && $0.original == original }) else { return original }
        return chord(definition)
    }
    /// The key the person gave a menu command that ships without one, by its title in the list; nil until they do.
    func assigned(_ title: String) -> KeyboardShortcut? {
        ShortcutDefinition.all.first { $0.isMenu && $0.original.isNone && $0.title == title }.flatMap { chord($0).keyboardShortcut }
    }
    func native(_ key: KeyEquivalent, modifiers: EventModifiers = []) -> ShortcutChord {
        let bits = (modifiers.contains(.command) ? 1 : 0) | (modifiers.contains(.option) ? 2 : 0)
            | (modifiers.contains(.control) ? 4 : 0) | (modifiers.contains(.shift) ? 8 : 0)
        let original = ShortcutChord(ShortcutChord.recorded(key), bits)
        guard let definition = ShortcutDefinition.all.first(where: { !$0.isMenu && $0.original == original }) else { return original }
        return chord(definition)
    }
    func show(availableMenuShortcuts: Set<String>) {
        let definitions = ShortcutDefinition.all.filter { !$0.isMenu || availableMenuShortcuts.contains($0.title) }
        panel.show(title: "键盘快捷键", content: KeyboardShortcutsSheet(settings: self, definitions: definitions))
    }
    func close() { panel.close() }
    func save(_ values: [String: ShortcutChord]) {
        guard Self.problem(in: values) == nil, let data = try? JSONEncoder().encode(values) else { return }
        overrides = values
        defaults.set(data, forKey: Self.storageKey)
        close()
    }
    static func problem(in values: [String: ShortcutChord]) -> String? {
        var assigned: [ShortcutChord: String] = [:]
        for definition in ShortcutDefinition.all {
            let chord = values[definition.id] ?? definition.original
            if chord.isNone { continue }
            guard chord.key.count == 1, (0...15).contains(chord.modifiers) else { return "请选择单个按键，可搭配修饰键。" }
            if definition.group == "Text Editing", chord.modifiers & 7 == 0 {
                return "文字编辑快捷键需要包含 Command、Option 或 Control 修饰键，以免影响正常打字。"
            }
            if [ShortcutChord("q", 1), ShortcutChord(",", 1), ShortcutChord("m", 3)].contains(chord) {
                return "\(chord.label) 为系统保留快捷键，无法占用。"
            }
            if let other = assigned[chord] { return "\(chord.label) 同时分配给了“\(other)”和“\(definition.displayTitle)”。" }
            assigned[chord] = definition.displayTitle
        }
        return nil
    }

    /// Translate only at the existing canvas/layer responder boundary. Native text
    /// fields and dialog controls retain their normal typing and navigation behavior.
    func canvasEvent(_ event: NSEvent) -> NSEvent? {
        let event = LatinKeys.event(event)
        let input = ShortcutChord(event)
        // A key that types nothing (a dead key on some layouts) reads as no key, as an unassigned command's does.
        guard !overrides.isEmpty, !input.isNone else { return event }
        if let definition = ShortcutDefinition.all.first(where: { $0.group == "Canvas & Layers" && chord($0) == input }) {
            return definition.original == input ? event : definition.original.event(like: event)
        }
        if ShortcutDefinition.all.contains(where: { $0.group != "Text Editing" && $0.original == input && chord($0) != input }) { return nil }
        // Letter tool shortcuts traditionally also accept Shift. Follow the base
        // assignment unless Shift has its own explicit command (e.g. cycle shape).
        if input.modifiers == 8 {
            let plain = ShortcutChord(input.key)
            if let definition = ShortcutDefinition.all.first(where: { !$0.isMenu && $0.original.modifiers == 0 && chord($0) == plain }) {
                return ShortcutChord(definition.original.key, 8).event(like: event)
            }
            if ShortcutDefinition.all.contains(where: { !$0.isMenu && $0.original == plain && chord($0) != plain }) { return nil }
        }
        return event
    }

    func textEvent(_ event: NSEvent) -> NSEvent? {
        let input = ShortcutChord(event)
        guard !overrides.isEmpty, !input.isNone else { return event }
        let definitions = ShortcutDefinition.all.filter { $0.group == "Text Editing" || $0.original == ShortcutChord("\u{1b}") }
        if let definition = definitions.first(where: { chord($0) == input }) {
            return definition.original == input ? event : definition.original.event(like: event)
        }
        if definitions.contains(where: { $0.original == input && chord($0) != input }) { return nil }
        return event
    }
}

extension View {
    func configuredNativeShortcut(_ key: KeyEquivalent, modifiers: EventModifiers = []) -> some View {
        // nil when the person cleared it: no key at all.
        keyboardShortcut(ShortcutSettings.shared.native(key, modifiers: modifiers).keyboardShortcut)
    }
    func configuredKeyboardShortcut(_ key: KeyEquivalent, modifiers: EventModifiers = .command) -> some View {
        keyboardShortcut(ShortcutSettings.shared.menu(key, modifiers: modifiers).keyboardShortcut)
    }
    /// For a menu item that ships without a key: the one the person gave it in Keyboard Shortcuts, if any.
    func assignableShortcut(_ title: String) -> some View {
        keyboardShortcut(ShortcutSettings.shared.assigned(title))
    }
}

private struct KeyboardShortcutsSheet: View {
    let settings: ShortcutSettings
    let definitions: [ShortcutDefinition]
    @State private var draft: [String: ShortcutChord]
    @State private var search = ""
    @State private var recording: String?
    init(settings: ShortcutSettings, definitions: [ShortcutDefinition]) {
        self.settings = settings
        self.definitions = definitions
        _draft = State(initialValue: settings.overrides)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("点击某个快捷键后按下新的按键组合，或点 ⊗ 清除。点击“保存”后生效。")
                .foregroundStyle(.secondary)
            TextField("搜索快捷键", text: $search)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("compositor-shortcut-query")
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(["Menus", "Canvas & Layers", "Text Editing"], id: \.self) { group in
                        Text(ShortcutDefinition.groupDisplayName(group)).font(.headline).padding(.top, 8)
                        ForEach(definitions.filter {
                            $0.group == group && (search.isEmpty || $0.title.localizedCaseInsensitiveContains(search)
                                || $0.displayTitle.localizedCaseInsensitiveContains(search))
                        }) { definition in
                            HStack {
                                Text(definition.displayTitle)
                                Spacer()
                                ShortcutRecorder(shortcutID: definition.id, chord: draft[definition.id] ?? definition.original,
                                    recording: recording == definition.id,
                                    start: { recording = definition.id },
                                    finish: { chord in
                                        if let chord { draft[definition.id] = chord }
                                        recording = nil
                                    })
                                    .frame(width: 150, height: 26)
                                    // Only on the shortcut being recorded, so the list isn't a column of them.
                                    .overlay(alignment: .trailing) {
                                        if recording == definition.id, !(draft[definition.id] ?? definition.original).isNone {
                                            Button {
                                                draft[definition.id] = .unassigned
                                                recording = nil
                                            } label: { Image(systemName: "xmark.circle.fill") }
                                                .buttonStyle(.borderless).foregroundStyle(.secondary)
                                                .help("移除此快捷键").padding(.trailing, 7)
                                        }
                                    }
                            }
                        }
                    }
                    Divider().padding(.vertical, 8)
                    Text("上下文按键与鼠标手势").font(.headline)
                    Text("输入框保留系统标准文本编辑键。对话框共享上方“确认/取消”键位；数值框可用上下方向键微调（按住 Shift 加大步进）。系统标准命令包括 ⌘Q 退出与 ⌃⌘F 切换全屏。未录制时按回车保存、Esc 取消。")
                    Text("绘画工具下按住 Option 可临时吸色；选区工具下 Shift 加选、Option 减选（也可直接使用顶部“加选/减选”按钮）；⌘ 拖动可移动选区像素；Option 拖动图层可复制；⌘ 点击缩略图可载入选区；右键拖动可调笔刷大小。")
                }.padding(.trailing, 8)
            }.frame(height: 465)
            // Only a conflict takes room here; an empty line left a wide gap above the buttons.
            if let problem = ShortcutSettings.problem(in: draft) {
                Text(problem)
                    .foregroundStyle(.orange).font(.callout).lineLimit(2)
                    .frame(height: 22, alignment: .topLeading)
            }
            Divider()
            HStack {
                Button("恢复默认") {
                    let visibleIDs = Set(definitions.map(\.id))
                    recording = nil
                    draft = draft.filter { !visibleIDs.contains($0.key) }
                }
                .accessibilityIdentifier("shortcuts-restore")
                Spacer()
                Button("取消") { settings.close() }.keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("shortcuts-cancel")
                Button("保存") { settings.save(draft) }.keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("shortcuts-save")
                    .disabled(recording != nil || ShortcutSettings.problem(in: draft) != nil)
            }
        }.padding(24).frame(width: 660).fixedSize()
    }
}

private struct ShortcutRecorder: NSViewRepresentable {
    let shortcutID: String
    let chord: ShortcutChord
    let recording: Bool
    let start: () -> Void
    let finish: (ShortcutChord?) -> Void
    func makeNSView(context: Context) -> RecorderButton { RecorderButton() }
    func updateNSView(_ button: RecorderButton, context: Context) {
        button.start = start; button.finish = finish; button.recording = recording
        button.title = recording ? "请按下按键…" : chord.label
        button.setAccessibilityLabel(recording ? "请按下快捷键" : chord.label)
        button.setAccessibilityIdentifier("compositor-shortcut-\(shortcutID)")
        if recording, button.window?.firstResponder !== button { button.window?.makeFirstResponder(button) }
    }
    final class RecorderButton: NSButton {
        var start: (() -> Void)?
        var finish: ((ShortcutChord?) -> Void)?
        var recording = false
        override var acceptsFirstResponder: Bool { true }
        init() {
            super.init(frame: .zero)
            bezelStyle = .rounded; target = self; action = #selector(beginRecording)
        }
        required init?(coder: NSCoder) { nil }
        @objc private func beginRecording() { window?.makeFirstResponder(self); recording = true; start?() }
        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            guard recording, window?.firstResponder === self else { return super.performKeyEquivalent(with: event) }
            keyDown(with: event); return true
        }
        override func keyDown(with event: NSEvent) {
            guard recording else { super.keyDown(with: event); return }
            let chord = ShortcutChord(event)
            guard chord.key.count == 1 else { NSSound.beep(); return }
            recording = false
            finish?(chord)
            window?.makeFirstResponder(nil)
        }
    }
}
