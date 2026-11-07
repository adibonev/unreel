import SwiftUI

// Unreel's mark from the app icon (Design/app-icon.svg): an outlined shield with a play button inside,
// rounded joins. The strokes are part of the shape, so it fills with any style and keeps the icon's
// proportions at any size (620 × 730, the stroked mark on the icon's 1024-point canvas). Filled: a solid
// shield with the play button cut out (the selected tab).
struct UnreelMarkShape: Shape {
    static let aspectRatio: CGFloat = 620.0 / 730.0

    var isFilled = false

    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width / 620, rect.height / 730)
        let origin = CGPoint(x: rect.midX - 310 * scale, y: rect.midY - 365 * scale)
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: origin.x + (x - 202) * scale, y: origin.y + (y - 164) * scale)
        }

        var shield = Path()
        shield.move(to: point(512, 196))
        shield.addCurve(to: point(790, 282), control1: point(606, 252), control2: point(700, 274))
        shield.addLine(to: point(790, 516))
        shield.addCurve(to: point(512, 862), control1: point(790, 690), control2: point(672, 806))
        shield.addCurve(to: point(234, 516), control1: point(352, 806), control2: point(234, 690))
        shield.addLine(to: point(234, 282))
        shield.addCurve(to: point(512, 196), control1: point(324, 274), control2: point(418, 252))
        shield.closeSubpath()

        var play = Path()
        play.move(to: point(452, 430))
        play.addLine(to: point(452, 638))
        play.addLine(to: point(630, 534))
        play.closeSubpath()

        let outline = shield.strokedPath(StrokeStyle(lineWidth: 64 * scale, lineJoin: .round))
        let button = play.strokedPath(StrokeStyle(lineWidth: 46 * scale, lineJoin: .round)).union(play)
        if isFilled {
            return outline.union(shield).subtracting(button)
        }
        return outline.union(button)
    }
}
