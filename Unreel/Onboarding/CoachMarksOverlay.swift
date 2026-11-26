import SwiftUI

// Where each coach mark points: the real elements report their bounds (the Unreel and Messages tabs, and
// the feed's web view).
struct CoachMarkTargets: PreferenceKey {
    static let defaultValue: [CoachMarks.Mark: Anchor<CGRect>] = [:]

    static func reduce(value: inout [CoachMarks.Mark: Anchor<CGRect>], nextValue: () -> [CoachMarks.Mark: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

extension View {
    // This view is what `mark` points at (nil: nothing).
    func coachMarkTarget(_ mark: CoachMarks.Mark?) -> some View {
        anchorPreference(key: CoachMarkTargets.self, value: .bounds) { anchor in
            mark.map { [$0: anchor] } ?? [:]
        }
    }

    // The coach marks over this view, pointing at its targets, while `isShown`.
    func coachMarks(isShown: Bool) -> some View {
        overlayPreferenceValue(CoachMarkTargets.self) { targets in
            if isShown {
                CoachMarksOverlay(targets: targets)
            }
        }
    }
}

// D4.4 (owner, 2026-11-15): the screen dimmed except around the real element, and a card just above the
// tab bar with one line, Skip and Next (Done on the last), pointing down at a tab. It takes every tap, the
// cut-out's too: only Next, Done and Skip move on. Once skipped or done nothing of it stays over the web
// view. VoiceOver stays on the card. The cut-out moves to the next element with a spring, or at once with
// Reduce Motion.
struct CoachMarksOverlay: View {
    let targets: [CoachMarks.Mark: Anchor<CGRect>]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    // Instagram's feed is black in dark mode: the dim is stronger there, so it still reads.
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var coachMarks: CoachMarks { .shared }

    // The pointer under the card, at the tab it points at.
    private static let pointerSize = CGSize(width: Theme.Space.m, height: Theme.Space.xs)

    var body: some View {
        GeometryReader { proxy in
            // The tab bar's top is the Unreel tab's: the tips sit above it.
            if let mark = coachMarks.current, let target = targets[mark].map({ proxy[$0] }),
               let tabBarTop = targets[.unreelTab].map({ proxy[$0].minY }) {
                let hole = hole(for: mark, target: target, tabBarTop: tabBarTop)
                let cornerRadius = mark == .feed ? Theme.Radius.card : hole.height / 2
                ZStack(alignment: .bottomLeading) {
                    Spotlight(hole: hole, cornerRadius: cornerRadius)
                        .fill(Theme.shadow.opacity(colorScheme == .dark ? Theme.darkDimOpacity : Theme.dimOpacity),
                              style: FillStyle(eoFill: true))
                        .contentShape(Rectangle())
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 0) {
                        card(mark)
                        if mark != .feed {
                            Pointer()
                                .fill(Theme.card)
                                .frame(width: Self.pointerSize.width, height: Self.pointerSize.height)
                                .padding(.leading, target.midX - Self.pointerSize.width / 2)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // Over the feed's cut-out, or just above the tab it points at.
                    .padding(.bottom, proxy.size.height - tabBarTop + (mark == .feed ? Theme.Space.m : Theme.Space.xxs))
                }
                .animation(reduceMotion ? nil : .smooth, value: mark)
            }
        }
        .ignoresSafeArea()
        .sensoryFeedback(.impact(weight: .light), trigger: coachMarks.current)
    }

    // The feed above the tab bar, or the tab with a little room around it.
    private func hole(for mark: CoachMarks.Mark, target: CGRect, tabBarTop: CGFloat) -> CGRect {
        switch mark {
        case .feed:
            CGRect(x: target.minX, y: target.minY, width: target.width, height: max(0, tabBarTop - Theme.Space.xs - target.minY))
                .insetBy(dx: Theme.Space.xs, dy: 0)
        case .unreelTab, .messages:
            target.insetBy(dx: -Theme.Space.xxs, dy: -Theme.Space.xxs)
        }
    }

    private func card(_ mark: CoachMarks.Mark) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            text(mark)
                .foregroundStyle(Theme.primary)
                .fixedSize(horizontal: false, vertical: true)
            // At accessibility text sizes the button takes the card's width, with Skip and the count under it
            // (side by side, or one under the other if they don't fit), so no word breaks (D6).
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    nextButton(mark, isWide: true)
                    ViewThatFits(in: .horizontal) {
                        HStack {
                            skipButton
                            Spacer(minLength: Theme.Space.xs)
                            stepCount(mark)
                        }
                        VStack(alignment: .leading, spacing: 0) {
                            skipButton
                            stepCount(mark)
                        }
                    }
                }
            } else {
                HStack {
                    skipButton
                    stepCount(mark)
                        .padding(.leading, Theme.Space.xs)
                    Spacer()
                    nextButton(mark, isWide: false)
                }
            }
        }
        .padding(Theme.Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .themeCard()
        .shadow(color: Theme.shadow.opacity(Theme.shadowOpacity), radius: Theme.Space.l, y: Theme.Space.xs)
        .padding(.horizontal, Theme.Space.l)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private var skipButton: some View {
        Button("Skip") {
            coachMarks.skip()
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.secondary)
        .padding(.vertical, Theme.Space.s)
        .contentShape(Rectangle())
    }

    // Which tip this is, of how many.
    private func stepCount(_ mark: CoachMarks.Mark) -> some View {
        Text("\(mark.rawValue + 1) of \(CoachMarks.Mark.allCases.count)")
            .font(.footnote.monospacedDigit())
            .foregroundStyle(Theme.secondary)
    }

    private func nextButton(_ mark: CoachMarks.Mark, isWide: Bool) -> some View {
        Button {
            coachMarks.next()
        } label: {
            Group {
                if mark == CoachMarks.Mark.allCases.last {
                    Text("Done")
                } else {
                    Text("Next")
                }
            }
            .frame(maxWidth: isWide ? .infinity : nil)
        }
        .buttonStyle(.plain)
        .font(.body.weight(.semibold))
        .foregroundStyle(Theme.onAccent)
        .padding(.horizontal, Theme.Space.l)
        .padding(.vertical, Theme.Space.s)
        .background(Theme.accent, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
    }

    private func text(_ mark: CoachMarks.Mark) -> Text {
        switch mark {
        case .unreelTab: Text("Your settings live here. Change the feed order, Stories or the PIN, or stop protection.")
        case .feed: Text("Your Feed, without short videos or suggested posts.")
        case .messages: Text("Your chats, with the unread badge.")
        }
    }
}

// The screen with a rounded hole cut out (filled even-odd); the hole moves smoothly between targets.
private struct Spotlight: Shape {
    var hole: CGRect
    var cornerRadius: CGFloat

    var animatableData: AnimatablePair<CGRect.AnimatableData, CGFloat> {
        get { AnimatablePair(hole.animatableData, cornerRadius) }
        set {
            hole.animatableData = newValue.first
            cornerRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        path.addRoundedRect(in: hole, cornerSize: CGSize(width: cornerRadius, height: cornerRadius), style: .continuous)
        return path
    }
}

// A small triangle pointing down from the card.
private struct Pointer: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}
