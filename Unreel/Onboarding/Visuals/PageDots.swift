import SwiftUI

// The intro's page indicator, drawn under the pager instead of over it: the system's dots covered
// the last footnote (build 83). The current page is a longer accent capsule, the others neutral dots.
struct PageDots: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: Theme.Space.xs) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index == current ? Theme.accent : Theme.separator)
                    .frame(width: index == current ? Theme.Space.l : Theme.Space.xs, height: Theme.Space.xs)
            }
        }
        .animation(.smooth, value: current)
        .accessibilityHidden(true)
    }
}
