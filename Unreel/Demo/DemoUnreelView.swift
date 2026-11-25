import SwiftUI

// The demo's Unreel tab: UnreelView's hero (status, "Days protected", "Hidden today"), what's always hidden,
// the PIN toggles, the PIN, How Unreel works, the plans (the real paywall, real StoreKit) and Stop
// protection, all on DemoMode's state in memory. A less strict change takes the demo PIN (1234). The real
// tab's 48-hour path, Setup and Post in Instagram need Screen Time and the Instagram app, so they're left out.
struct DemoUnreelView: View {
    private struct PINRequest: Identifiable {
        let id = UUID()
        let change: LessStrictChange
    }

    @State private var pinRequest: PINRequest?
    @State private var isHowItWorksShown = false
    @State private var isPaywallShown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .largeTitle) private var streakSize: CGFloat = Theme.streakSize
    @ScaledMetric(relativeTo: .largeTitle) private var shieldHeight: CGFloat = 48

    private var demo: DemoMode { DemoMode.shared }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.l) {
                    hero
                    if demo.isStopped {
                        stoppedCard
                    }
                    alwaysHiddenSection
                    togglesSection
                    pinSection
                    VStack(spacing: 0) {
                        row(symbol: "questionmark.circle", Text("How Unreel works")) {
                            isHowItWorksShown = true
                        }
                        RowDivider()
                        row(symbol: "creditcard", Text("Plans")) {
                            isPaywallShown = true
                        }
                    }
                    .themeCard()
                    if !demo.isStopped {
                        stopSection
                    }
                }
                .padding(.horizontal, Theme.Space.m)
                .padding(.top, Theme.Space.xs)
                // Room for the floating tab bar.
                .padding(.bottom, Theme.Space.xxl * 2)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(Text(verbatim: "Unreel"))
            .navigationBarTitleDisplayMode(.large)
        }
        .tint(Theme.accent)
        .sheet(item: $pinRequest) { request in
            DemoPINView { pin in
                withAnimation(reduceMotion ? nil : .smooth) {
                    demo.allow(request.change, pin: pin)
                }
            }
        }
        .sheet(isPresented: $isHowItWorksShown) {
            HowUnreelWorksView()
        }
        .sheet(isPresented: $isPaywallShown) {
            PaywallView(close: { isPaywallShown = false })
                .overlay(alignment: .topTrailing) {
                    closeButton
                }
        }
    }

    // MARK: Hero

    private var hero: some View {
        VStack(spacing: Theme.Space.m) {
            ShieldMark(height: shieldHeight)
                .padding(.top, Theme.Space.xs)
            if demo.isStopped {
                StatusPill(Text("Protection is stopped"), dot: Theme.secondary)
            } else {
                StatusPill(Text("Protection is on"), dot: Theme.mark)
            }
            VStack(spacing: Theme.Space.xxs) {
                Text(demo.streakDays, format: .number)
                    .font(Theme.streak(size: streakSize))
                    .monospacedDigit()
                    .foregroundStyle(Theme.primary)
                    .contentTransition(.numericText())
                    .animation(reduceMotion ? nil : .snappy, value: demo.streakDays)
                SectionLabel("Days protected")
            }
            VStack(spacing: Theme.Space.xs) {
                SectionLabel("Hidden today")
                let layout = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(spacing: Theme.Space.s))
                    : AnyLayout(HStackLayout(alignment: .top, spacing: Theme.Space.m))
                layout {
                    stat(DemoFeed.hiddenCount(.reel), label: "Reels")
                    stat(DemoFeed.hiddenCount(.suggested), label: "Suggested")
                }
            }
            .padding(.top, Theme.Space.xs)
            Group {
                if demo.isStopped {
                    Text("Turn protection back on to start a new streak.")
                } else if demo.streakDays <= 1 {
                    Text("Today counts as your first day.")
                }
            }
            .font(.footnote)
            .foregroundStyle(Theme.secondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(Theme.Space.l)
        .themeCard()
        .accessibilityElement(children: .combine)
    }

    private func stat(_ count: Int, label: LocalizedStringKey) -> some View {
        VStack(spacing: Theme.Space.xxs) {
            Text(count, format: .number)
                .font(Theme.stat)
                .monospacedDigit()
                .foregroundStyle(demo.isStopped ? Theme.secondary : Theme.mark)
            SectionLabel(label)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    private var stoppedCard: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            Text("Unreel still hides Reels.")
                .foregroundStyle(Theme.primary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                withAnimation(reduceMotion ? nil : .smooth) {
                    demo.turnBackOn()
                }
            } label: {
                Text("Turn protection back on")
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(Theme.Space.m)
        .themeCard()
    }

    // MARK: Settings

    // Reels and suggested posts have no switch at all, PIN or not.
    private var alwaysHiddenSection: some View {
        section("Always hidden", footer: "There's no switch for these, even with the PIN.") {
            VStack(spacing: 0) {
                ThemeRow(symbol: "play.rectangle.on.rectangle", title: Text("Reels"))
                RowDivider()
                ThemeRow(symbol: "person.crop.circle.badge.plus", title: Text("Suggested posts"))
            }
            .themeCard()
        }
    }

    private var togglesSection: some View {
        section("Allowed", footer: "Turning something off works right away. Turning it back on needs the PIN, or takes 48 hours without it.") {
            VStack(spacing: 0) {
                toggleRow(.stories, symbol: "circle.dashed.inset.filled", "Stories", "When it's off, Unreel hides Stories and Highlights.")
                RowDivider()
                toggleRow(.reelsInDMs, symbol: "paperplane.fill", "Reels sent in DMs", "A reel someone sends you plays on its own, without the next ones.")
            }
            .themeCard()
        }
    }

    // Off is free; on asks for the demo PIN (the lock badge says so).
    private func toggleRow(_ toggle: PINToggle, symbol: String, _ title: LocalizedStringKey, _ description: LocalizedStringKey) -> some View {
        let isOn = demo.toggles.contains(toggle)
        return Toggle(isOn: Binding(
            get: { isOn },
            set: { newValue in
                if newValue {
                    pinRequest = PINRequest(change: .turnOn(toggle))
                } else {
                    demo.turnOff(toggle)
                }
            }
        )) {
            ThemeRow(symbol: symbol, description: Text(description), isPadded: false) {
                HStack(spacing: Theme.Space.xs) {
                    Text(title)
                    if !isOn {
                        Image(systemName: "lock.fill")
                            .font(.footnote)
                            .foregroundStyle(Theme.secondary)
                            .accessibilityLabel(Text("Needs the PIN"))
                    }
                }
            }
        }
        .padding(Theme.Space.m)
    }

    private var pinSection: some View {
        section("PIN", footer: "In the demo, the PIN is 1234.") {
            ThemeRow(symbol: "lock.fill", title: Text("PIN set"))
                .themeCard()
        }
    }

    private var stopSection: some View {
        VStack(spacing: Theme.Space.xs) {
            Button(role: .destructive) {
                pinRequest = PINRequest(change: .stopProtection)
            } label: {
                Text("Stop protection")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Theme.danger)
            }
            .buttonStyle(.plain)
            Text("With the PIN, protection stops at once. Without it, it stops 48 hours later.")
                .font(.footnote)
                .foregroundStyle(Theme.secondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    // MARK: Helpers

    private func section<Content: View>(_ title: LocalizedStringKey, footer: LocalizedStringKey,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            SectionLabel(title)
                .padding(.horizontal, Theme.Space.xs)
            content()
            Text(footer)
                .font(.footnote)
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Theme.Space.xs)
        }
    }

    private func row(symbol: String, _ title: Text, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ThemeRow(symbol: symbol, title: title) {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.secondary)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // Top right over the paywall (which has no close of its own outside onboarding), with a full-size tap area.
    private var closeButton: some View {
        Button {
            isPaywallShown = false
        } label: {
            Image(systemName: "xmark")
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.primary)
                .frame(width: Theme.Space.xl, height: Theme.Space.xl)
                .background(Theme.card, in: Circle())
                .frame(width: Theme.Space.xxl, height: Theme.Space.xxl)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Dismiss"))
        .padding(.trailing, Theme.Space.xs)
    }
}
