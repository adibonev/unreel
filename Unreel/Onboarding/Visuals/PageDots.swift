import SwiftUI

// The intro's page indicator, drawn under the pager instead of over it: the system's dots covered
// the last footnote (build 83).
struct PageDots: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index == current ? Color.unreelAccent : Color.secondary.opacity(0.35))
                    .frame(width: index == current ? 20 : 7, height: 7)
            }
        }
        .animation(.smooth, value: current)
        .accessibilityHidden(true)
    }
}
