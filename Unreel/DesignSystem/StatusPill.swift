import SwiftUI

// A short status in a capsule with a dot in the state's color (the accent when all is well, orange or red
// for real warnings); a spinner while the status is still being checked.
struct StatusPill: View {
    let text: Text
    let dot: Color
    var isLoading = false

    init(_ text: Text, dot: Color, isLoading: Bool = false) {
        self.text = text
        self.dot = dot
        self.isLoading = isLoading
    }

    var body: some View {
        HStack(spacing: Theme.Space.xs) {
            if isLoading {
                ProgressView()
                    .tint(Theme.secondary)
                    .controlSize(.small)
            } else {
                Circle()
                    .fill(dot)
                    .frame(width: Theme.Space.xs, height: Theme.Space.xs)
                    .accessibilityHidden(true)
                text
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.primary)
            }
        }
        .padding(.horizontal, Theme.Space.m)
        .padding(.vertical, Theme.Space.xs)
        .background(Theme.background, in: Capsule())
    }
}
