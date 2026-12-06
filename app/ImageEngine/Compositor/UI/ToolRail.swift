import DesignSystem
import SwiftUI

/// How the tool rail lays out its tools: one column as it always has, or two for a rail about half as tall when one
/// doesn't fit.
enum ToolRailLayout {
    static let buttonSize: CGFloat = 34
    static let columnSpacing: CGFloat = 8
    static let rowSpacing: CGFloat = 6

    /// 56 pt in one column; 92 in two (two buttons, the gap between them and 6 pt margins each side).
    static func width(columns: Int) -> CGFloat {
        columns >= 2 ? buttonSize * 2 + columnSpacing + 12 : 56
    }

    /// The tools in rows of `columns`, in the rail's order read left to right.
    static func rows(_ tools: [NavigationTool], columns: Int) -> [[NavigationTool]] {
        let count = min(2, max(1, columns))
        return stride(from: 0, to: tools.count, by: count).map { Array(tools[$0..<min($0 + count, tools.count)]) }
    }
}

/// The tools down the left of the window, with the color swatches under them: in one column while it fits the
/// window's height, otherwise in two, which scroll if the window is shorter still.
struct ToolRail: View {
    @Bindable var session: EditorSession

    var body: some View {
        ViewThatFits(in: .vertical) {
            ToolRailStack(session: session, columns: 1)
            // Scrolls when the window is too short for every tool, rather than pushing the bars above and below away.
            IndicatorlessScrollView { ToolRailStack(session: session, columns: 2) }
                .frame(width: ToolRailLayout.width(columns: 2))
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

/// The rail's contents: the tools in rows, and the color swatches.
struct ToolRailStack: View {
    @Environment(\.shiguangbuMotionLevel) private var motionLevel
    @Bindable var session: EditorSession
    let columns: Int
    @State private var hoveredTool: NavigationTool?
    @Namespace private var activeToolNamespace

    private var tools: [NavigationTool] { NavigationTool.allCases.filter { $0 != .idle } }

    var body: some View {
        let width = ToolRailLayout.width(columns: columns)
        let twoColumns = columns >= 2
        VStack(spacing: ToolRailLayout.rowSpacing) {
            ForEach(Array(ToolRailLayout.rows(tools, columns: columns).enumerated()), id: \.offset) { _, row in
                HStack(spacing: ToolRailLayout.columnSpacing) {
                    ForEach(row, id: \.self) { toolButton($0) }
                }
                // A lone last tool stays in the left column.
                .frame(width: twoColumns ? ToolRailLayout.buttonSize * 2 + ToolRailLayout.columnSpacing : ToolRailLayout.buttonSize,
                       alignment: .leading)
            }
            ColorPaletteControls(session: session)
        }
        .padding(.top, 10).padding(.bottom, 10)
        .frame(width: width)
    }

    private func toolButton(_ tool: NavigationTool) -> some View {
        let active = session.tool == tool
        let hovered = hoveredTool == tool
        return Button {
            if let anim = ShiguangbuMotion.tactileSnap(for: motionLevel) {
                withAnimation(anim) { session.selectTool(tool) }
            } else {
                session.selectTool(tool)
            }
        } label: {
            Group {
                if tool == .gradient { GradientToolIcon().frame(width: 18, height: 18) }
                else if tool == .cloneStamp { CloneStampToolIcon().frame(width: 18, height: 18) }
                else if tool == .type { TypeToolIcon().frame(width: 18, height: 18) }
                else if tool == .lasso, session.lassoKind == .polygonal { PolygonalLassoToolIcon().frame(width: 18, height: 18) }
                else if tool == .wand, session.wandMode == .object { ObjectSelectionToolIcon().frame(width: 18, height: 18) }
                // The Marquee's icon follows its shape: a dashed circle in Ellipse mode.
                else {
                    Image(systemName: tool == .marquee && session.marqueeKind == .ellipse ? "circle.dashed" : session.symbol(for: tool))
                        .font(.system(size: 17))
                        // The hand turned so its thumb is on the left, as a left hand grabbing the canvas.
                        .scaleEffect(x: tool == .hand ? -1 : 1, y: 1)
                }
            }
            .frame(width: ToolRailLayout.buttonSize, height: ToolRailLayout.buttonSize)
            .background {
                if active {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(StudioPalette.accent.opacity(0.22))
                        .matchedGeometryEffect(id: "compositor-active-tool", in: activeToolNamespace)
                } else if hovered {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.white.opacity(0.08))
                }
            }
            .overlay(alignment: .leading) {
                if active {
                    Capsule()
                        .fill(StudioPalette.accent)
                        .frame(width: 2.5, height: 16)
                        .padding(.leading, 2)
                        .allowsHitTesting(false)
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(active ? StudioPalette.accent.opacity(0.65) : (hovered ? Color.white.opacity(0.16) : .clear), lineWidth: 1)
                    .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(TactilePressButtonStyle(motionLevel: motionLevel))
        .onHover { isInside in
            hoveredTool = isInside ? tool : (hoveredTool == tool ? nil : hoveredTool)
        }
        .help(tool.label)
        .accessibilityLabel(tool.label)
        .accessibilityIdentifier("tool-\(tool.rawValue)")
        .foregroundStyle(active ? StudioPalette.accent : Color.primary)
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}

/// Crisp serif-inspired "T" vector icon for the Type tool so Chinese macOS never substitutes SF Symbol `textformat` ("格式").
struct TypeToolIcon: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let topY = h * 0.16
            let bottomY = h * 0.84
            let midX = w * 0.5
            let leftX = w * 0.16
            let rightX = w * 0.84
            let serifDrop = h * 0.14
            let footHalf = w * 0.18

            var strokes = Path()
            // Top bar with subtle downward serifs
            strokes.move(to: CGPoint(x: leftX, y: topY + serifDrop))
            strokes.addLine(to: CGPoint(x: leftX, y: topY))
            strokes.addLine(to: CGPoint(x: rightX, y: topY))
            strokes.addLine(to: CGPoint(x: rightX, y: topY + serifDrop))
            // Vertical stem
            strokes.move(to: CGPoint(x: midX, y: topY))
            strokes.addLine(to: CGPoint(x: midX, y: bottomY))
            // Base serif
            strokes.move(to: CGPoint(x: midX - footHalf, y: bottomY))
            strokes.addLine(to: CGPoint(x: midX + footHalf, y: bottomY))

            context.stroke(
                strokes,
                with: .foreground,
                style: StrokeStyle(lineWidth: 1.75, lineCap: .round, lineJoin: .round)
            )
        }
        .accessibilityHidden(true)
    }
}
