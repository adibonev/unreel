import SwiftUI

// The passcode shake after a wrong PIN: two side-to-side swings per step of `shakes`, back at rest on
// whole numbers (so without an animation, e.g. with Reduce Motion, nothing moves).
struct ShakeEffect: GeometryEffect {
    var shakes: CGFloat

    var animatableData: CGFloat {
        get { shakes }
        set { shakes = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 12 * sin(shakes * .pi * 4), y: 0))
    }
}
