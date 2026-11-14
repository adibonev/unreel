import SwiftUI

// A page's content rising into place with a spring when it appears; with Reduce Motion it only fades.
struct EntranceEffect: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isShown = false

    func body(content: Content) -> some View {
        content
            .opacity(isShown ? 1 : 0)
            .offset(y: isShown || reduceMotion ? 0 : Theme.Space.l)
            .onAppear {
                withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .smooth(duration: 0.5)) {
                    isShown = true
                }
            }
    }
}

extension View {
    func entranceEffect() -> some View {
        modifier(EntranceEffect())
    }
}
