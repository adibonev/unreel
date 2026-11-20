import FamilyControls
import SwiftUI

// Phase 6b: over the browser until onboarding is done. Every step is a full page; the login step shows
// the browser's own login page full screen when asked (D4 flow, owner 2026-11-14). Continue is enabled
// once the step is done: logged in, Screen Time set up, the automation proven by opening Instagram, a PIN
// set or skipped; once a plan is active the paywall step shows what the user chose (D4.4) and "Open my
// Feed" finishes setup.
// D4.1 (owner, 2026-11-14): in the design system (Theme, direction B2 "Warm paper"), like the Unreel tab
// and the paywall: the accent tile where the gradient was, one primary button at the bottom over a fade.
struct OnboardingView: View {
    var store: BrowserStore
    // The login step's "Log in to Instagram" shows the web view under this view (see login).
    @State private var isLoginPageShown = false
    // The demo fits its page without scrolling (see demo).
    @State private var isDemoFitting = true
    @State private var selection = Protection.shared.selection
    @State private var isPickerPresented = false
    @State private var isChoosingPIN = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .largeTitle) private var pageIconSize: CGFloat = Theme.Size.pageIcon
    @ScaledMetric(relativeTo: .largeTitle) private var compactPageIconSize: CGFloat = Theme.Size.compactPageIcon
    // The page's scroll area, to tell a short screen (see page's isCompactWhenShort).
    @State private var pageHeight: CGFloat = 0

    private var onboarding: Onboarding { Onboarding.shared }
    private var protection: Protection { Protection.shared }
    private var redirect: Redirect { Redirect.shared }
    private var purchases: Purchases { Purchases.shared }

    var body: some View {
        Group {
            switch onboarding.step {
            case .welcome: welcome
            case .time: time
            case .number: number
            case .demo: demo
            case .howItWorks: howItWorks
            case .login: login
            case .screenTime: screenTime
            case .whenYouOpen: whenYouOpen
            case .automation: automation
            case .proof: proof
            case .pin: pin
            case .adMeasurement: adMeasurement
            case .paywall: paywall
            }
        }
        .tint(Theme.accent)
        .animation(reduceMotion ? nil : .smooth, value: onboarding.step)
        .animation(reduceMotion ? nil : .smooth, value: isLoginPageShown)
        .familyActivityPicker(isPresented: $isPickerPresented, selection: $selection)
        .onChange(of: selection) { _, newSelection in
            if newSelection != protection.selection {
                protection.save(newSelection)
            }
        }
        .sheet(isPresented: $isChoosingPIN) {
            PINEntryView(purpose: .choose)
        }
        // A light tap on Continue (a new step).
        .sensoryFeedback(.impact(weight: .light), trigger: onboarding.step)
        // Logged in on Instagram's page: back to the login step's page, which says so.
        .onChange(of: isLoggedIn) { _, isLoggedIn in
            if isLoggedIn {
                isLoginPageShown = false
            }
        }
    }

    // MARK: Steps

    // The story, then "Get started" (D4 flow: the demo and how it works are steps of their own).
    private var welcome: some View {
        VStack(spacing: Theme.Space.s) {
            IntroPage(screen: .story)
                // A long page fades out above the button instead of ending at a hard edge.
                .overlay(alignment: .bottom) {
                    EdgeFade()
                }
            Button("Get started") {
                onboarding.next()
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.horizontal, Theme.Space.l)
            .padding(.bottom, Theme.Space.xs)
        }
        .background(Theme.background.ignoresSafeArea())
    }

    // D4.2: the one question (CLAUDE.md, owner 2026-11-10), one answer per row, Continue once one is
    // chosen. The average under it is the sourced one, for all social media.
    private var time: some View {
        // All six answers above the fold on the iPhone SE at the default text size (owner, 2026-11-14).
        page(symbol: "clock", title: "How much time do you spend on Instagram a day?", canContinue: onboarding.dailyTime != nil,
             isCompactWhenShort: true) {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                VStack(spacing: 0) {
                    ForEach(DailyTime.allCases) { option in
                        if option != DailyTime.allCases.first {
                            RowDivider(leading: Theme.Space.m)
                        }
                        timeRow(option)
                    }
                }
                .themeCard()
                Text("On average, people spend 2 h 21 min a day across all social media (DataReportal / GWI, 2026).")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Theme.Space.xs)
            }
            .sensoryFeedback(.selection, trigger: onboarding.dailyTime)
        }
    }

    // A row like the Unreel tab's, with the choice's mark at its end (the Home feed cards' marks).
    private func timeRow(_ option: DailyTime) -> some View {
        let isSelected = onboarding.dailyTime == option
        return Button {
            onboarding.answer(option)
        } label: {
            // A little tighter than the Unreel tab's rows (still at least 44 pt), so six fit the iPhone SE.
            ThemeRow(symbol: nil, title: option.label, isPadded: false) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Theme.mark : Theme.secondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Theme.Space.m)
            .padding(.vertical, Theme.Space.s)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // D4.2: the personal number from the answer alone (only with an answer; "Not sure" skips this step).
    private var number: some View {
        page(symbol: nil, title: nil, canContinue: true) {
            if let answer = onboarding.dailyTime, let days = answer.daysPerYear {
                // "4 hours or more" is a floor, so its days are "at least".
                YearNumber(days: days, isAtLeast: answer == .fourHoursOrMore)
            }
        }
    }

    // D4 flow: Instagram's feed and the feed with Unreel, one switch apart (FeedDemo).
    // When it fits without scrolling (the default text size, the iPhone SE too), nothing scrolls under
    // Continue, so the page keeps no room for the fade there and the phone gets it (owner, 2026-11-15).
    private var demo: some View {
        page(symbol: nil, title: nil, canContinue: true, fadesAboveContinue: !isDemoFitting) {
            // What's left of the scroll area under its padding (and above the fade, when there is one).
            FeedDemo(availableHeight: pageHeight - Theme.Space.m * 2 - (isDemoFitting ? 0 : Theme.fadeHeight)) { fits in
                isDemoFitting = fits
            }
        }
    }

    private var howItWorks: some View {
        page(symbol: nil, title: nil, canContinue: true) {
            HowItWorks()
        }
    }

    // D4 flow (owner, 2026-11-14): a page first, Instagram → Unreel, with "Log in to Instagram". The button
    // shows Instagram's login page full screen: the browser's one web view under this view, with only a
    // close button of ours over it (nothing else of ours on Instagram's login pages). Once Instagram's
    // session cookie is there (BrowserStore.isLoggedIn) the page comes back with "You're in" and Continue;
    // closed without logging in, it comes back as it was. Our message after a failed login shows over
    // Instagram's page (ContentView).
    @ViewBuilder
    private var login: some View {
        if isLoginPageShown, !isLoggedIn {
            closeLoginPageButton
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            // One button at a time, like Screen Time: "Log in to Instagram" until logged in, then Continue.
            page(symbol: nil, title: nil, canContinue: isLoggedIn, showsContinue: isLoggedIn) {
                VStack(spacing: Theme.Space.l) {
                    // The text under it says what it shows.
                    AppHopVisual()
                        .accessibilityHidden(true)
                    VStack(spacing: Theme.Space.m) {
                        Text("Log in to see your Feed")
                            .font(Theme.title)
                            .foregroundStyle(Theme.primary)
                            .accessibilityAddTraits(.isHeader)
                        if isLoggedIn {
                            done("You're in. This is your Feed, without Reels.")
                        } else {
                            Text("Instagram runs inside Unreel. You log in once and stay logged in on this iPhone.")
                                .foregroundStyle(Theme.secondary)
                        }
                    }
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    if !isLoggedIn {
                        wideButton("Log in to Instagram", prominent: true) {
                            isLoginPageShown = true
                        }
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    // Top left over Instagram's login page, with a full-size tap area; our message after a failed login
    // goes with it.
    private var closeLoginPageButton: some View {
        Button {
            isLoginPageShown = false
            store.dismissLoginError()
        } label: {
            Image(systemName: "xmark")
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.primary)
                .frame(width: Theme.Space.xl, height: Theme.Space.xl)
                .background(Theme.card, in: Circle())
                .shadow(color: Theme.shadow.opacity(Theme.shadowOpacity), radius: Theme.Space.xs, y: Theme.Space.xxs)
                .frame(width: Theme.Space.xxl, height: Theme.Space.xxl)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Dismiss"))
        .padding(.leading, Theme.Space.xs)
    }

    // Instagram's session cookie is in the store (sessionid).
    private var isLoggedIn: Bool {
        #if DEBUG
        if let isLoggedIn = Self.isLoggedInForSnapshots {
            return isLoggedIn
        }
        #endif
        return store.isLoggedIn == true
    }

    // Without the Instagram app (owner, 2026-11-15) there's no app to pick: access alone is enough, and
    // Screen Time keeps instagram.com closed in other browsers.
    private var screenTime: some View {
        let hasApp = redirect.isInstagramInstalled
        return page(symbol: "hourglass", title: "Turn on protection",
             text: hasApp
                ? "Unreel only uses it to notice when you open the real Instagram. Apple keeps the details private, and we never see them."
                : "Unreel only uses it to keep instagram.com closed in Safari and other browsers. Apple keeps the details private, and we never see them.",
             // One button at a time (owner, 2026-11-14): "Allow Screen Time access" until it's allowed, then Continue.
             canContinue: hasApp ? protection.isSetUp : protection.authorization == .approved,
             showsContinue: protection.authorization == .approved) {
            VStack(spacing: Theme.Space.m) {
                if protection.authorization == .approved {
                    done("Screen Time access is allowed.")
                } else {
                    // What iOS will show next.
                    ScreenTimePromptMock()
                        .padding(.bottom, Theme.Space.xxs)
                    wideButton("Allow Screen Time access", prominent: true) {
                        Task { await protection.requestAuthorization() }
                    }
                    .disabled(protection.isRequestingAuthorization)
                }
                if protection.authorization == .approved, !hasApp {
                    Text("You don't have the Instagram app, so there's nothing to redirect. Unreel works on its own.")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else if protection.authorization == .approved {
                    if protection.isSetUp {
                        done("The Instagram app is selected.")
                    } else {
                        Text("In the list, select the Instagram app.")
                            .font(.footnote)
                            .foregroundStyle(Theme.secondary)
                        if !protection.selection.applicationTokens.isEmpty || !protection.selection.webDomainTokens.isEmpty {
                            if !protection.hasOneApp {
                                problem("Select only one app, Instagram.")
                            }
                            if protection.hasCategories {
                                problem("Don't select categories, only the Instagram app.")
                            }
                        }
                    }
                    wideButton("Choose Instagram", prominent: !protection.isSetUp) {
                        isPickerPresented = true
                    }
                }
            }
        }
    }

    // Before the automation is set up: what happens from now on when you tap Instagram, that its
    // notifications still work, and what Screen Time does without the automation.
    private var whenYouOpen: some View {
        page(symbol: "hand.tap.fill", title: "When you open Instagram",
             text: "From now on, Unreel opens instead of Instagram. It takes about a second.",
             canContinue: true) {
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                OpenSequenceVisual()
                FeatureList(items: [
                    .init(symbol: "bell.fill", title: "Notifications",
                          detail: "They still come from Instagram. Tap one and it opens in Unreel."),
                    .init(symbol: "lock.fill", title: "Without the automation",
                          detail: "Screen Time locks the real Instagram after a minute and sends you here."),
                ])
                .themeCard()
            }
        }
    }

    private var automation: some View {
        page(symbol: "arrow.triangle.branch", title: "Open Unreel instead of Instagram",
             text: "The automation sends you here when you tap Instagram.",
             canContinue: true) {
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                // The finished automation (the owner's video once it's bundled).
                AutomationVideoSlot()
                VStack(alignment: .leading, spacing: Theme.Space.s) {
                    ForEach(RedirectView.steps.indices, id: \.self) { index in
                        // At accessibility sizes the number goes above, so the text gets the width.
                        let layout = dynamicTypeSize.isAccessibilitySize
                            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Space.xxs))
                            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Theme.Space.s))
                        layout {
                            Text((index + 1).formatted())
                                .font(.body.weight(.semibold).monospacedDigit())
                                .foregroundStyle(Theme.mark)
                                .frame(minWidth: Theme.Space.m)
                            Text(RedirectView.steps[index])
                                .foregroundStyle(Theme.primary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(Theme.Space.m)
                .frame(maxWidth: .infinity, alignment: .leading)
                .themeCard()
            }
        }
    }

    // The automation must bring the user back before setup goes on (see AutomationProofView). It may
    // never fire (build 86: on iOS 27.2 no "App Is Opened" automation ran at all), so once the help
    // shows, the user can go on without it: Screen Time's shield still guards the real Instagram.
    private var proof: some View {
        page(symbol: "checkmark.seal.fill", title: "Check that it works",
             text: "Go to your Home Screen and open Instagram. Unreel should open by itself.",
             canContinue: redirect.hasPassedProof) {
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                AutomationProofView()
                if redirect.isInstagramInstalled, !redirect.hasPassedProof, redirect.needsProofHelp {
                    VStack(spacing: Theme.Space.xs) {
                        wideButton("Continue without it", prominent: false) {
                            onboarding.skipProof()
                        }
                        Text("That's fine. If you open the real Instagram, Screen Time locks it after a minute and sends you here.")
                            .font(.footnote)
                            .foregroundStyle(Theme.secondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, Theme.Space.xxs)
                }
            }
        }
    }

    private var pin: some View {
        page(symbol: "lock.fill", title: "Want it stricter?",
             text: "You can skip this. Give your phone to someone you trust and let them pick a 4-digit PIN they keep. After that, turning something back on or stopping protection needs that PIN, or a 48-hour wait.",
             canContinue: true, continueTitle: PINLock.shared.isSet ? "Continue" : "Not now",
             // One accent button: while "Set a PIN" is the main action, skipping it is the secondary one.
             isContinuePrimary: PINLock.shared.isSet) {
            // Centered like the rest of the page.
            VStack(spacing: Theme.Space.m) {
                PINPadMock(isSet: PINLock.shared.isSet)
                if PINLock.shared.isSet {
                    done("PIN set")
                } else {
                    wideButton("Set a PIN", prominent: true) {
                        isChoosingPIN = true
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    // 1.0.1 (owner, 2026-11-20): only where Meta app events need the user's OK (MetaConsent). Owner's text.
    // Two equal beige buttons in the page, like the login step's own button, so neither answer is pushed;
    // either one goes on to the paywall, and the Unreel tab can change it later. Side by side, stacked at
    // accessibility text sizes (the PIN card's buttons).
    private var adMeasurement: some View {
        page(symbol: "chart.bar.fill", title: "Help us measure our ads?",
             text: "Unreel tells Meta when you install or open the app, start a trial or buy a plan, so we know which ads work. Nothing from Instagram is ever sent.",
             canContinue: true, showsContinue: false) {
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: Theme.Space.xs))
                : AnyLayout(HStackLayout(spacing: Theme.Space.s))
            layout {
                wideButton("Allow", prominent: false) {
                    MetaConsent.shared.set(true, from: "onboarding")
                    onboarding.next()
                }
                wideButton("No thanks", prominent: false) {
                    MetaConsent.shared.set(false, from: "onboarding")
                    onboarding.next()
                }
            }
        }
    }

    // 6c: the plans. Protection turns on with the trial or purchase. Then (or straight away, with a plan
    // still active from before or just restored) D4.4's end: what the user chose, and "Open my Feed"
    // finishes setup.
    @ViewBuilder
    private var paywall: some View {
        if purchases.isEntitled == true {
            page(symbol: nil, title: nil, canContinue: true, continueTitle: "Open my Feed") {
                SetupSummary(homeFeed: store.homeFeed, isCompact: pageHeight > 0 && pageHeight < Theme.Size.shortPage)
            }
        } else {
            PaywallView()
        }
    }

    // MARK: Parts

    // One step per capsule, the current and earlier ones in the accent.
    private var progress: some View {
        HStack(spacing: Theme.Space.xxs) {
            ForEach(Onboarding.Step.allCases, id: \.self) { step in
                Capsule()
                    .fill(step.rawValue <= onboarding.step.rawValue ? Theme.accent : Theme.separator)
                    .frame(height: Theme.Space.xxs)
            }
        }
        .accessibilityHidden(true)
    }

    // A step's symbol on an accent tile (where the gradient was), scaled with Dynamic Type; smaller on a
    // short page where the step asks for it.
    private func pageIcon(_ symbol: String, isCompact: Bool = false) -> some View {
        Image(systemName: symbol)
            .font(isCompact ? .title3.weight(.semibold) : .title.weight(.semibold))
            .foregroundStyle(Theme.onAccent)
            .frame(width: isCompact ? compactPageIconSize : pageIconSize, height: isCompact ? compactPageIconSize : pageIconSize)
            .background(Theme.accent, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
            .accessibilityHidden(true)
    }

    // Like the paywall: the content scrolls under a soft fade into the button's bar, with room at the
    // bottom to scroll its last part clear of the fade. With isCompactWhenShort, a short page (the iPhone
    // SE) gets a smaller symbol and tighter spacing around the title.
    private func page<Content: View>(symbol: String?, title: LocalizedStringKey?, text: LocalizedStringKey? = nil, canContinue: Bool,
                                     continueTitle: LocalizedStringKey = "Continue", isContinuePrimary: Bool = true,
                                     showsContinue: Bool = true, isCompactWhenShort: Bool = false,
                                     fadesAboveContinue: Bool = true,
                                     @ViewBuilder content: () -> Content) -> some View {
        let isCompact = isCompactWhenShort && pageHeight > 0 && pageHeight < Theme.Size.shortPage
        return VStack(spacing: 0) {
            HStack(spacing: Theme.Space.xs) {
                if onboarding.canGoBack {
                    backButton
                }
                progress
            }
            .padding(.leading, onboarding.canGoBack ? Theme.Space.xs : Theme.Space.l)
            .padding(.trailing, Theme.Space.l)
            // The back button's tap area already gives the row its height.
            .padding(.vertical, onboarding.canGoBack ? 0 : Theme.Space.xs)
            .background(Theme.background)
            // Centered when it fits, scrolling when it doesn't (iPhone SE, large text).
            CenteredScroll {
                VStack(spacing: isCompact ? Theme.Space.m : Theme.Space.l) {
                    // None of the three (the number, the demo): no empty header, so no gap above the content.
                    if symbol != nil || title != nil || text != nil {
                        VStack(spacing: isCompact ? Theme.Space.xs : Theme.Space.m) {
                            if let symbol {
                                pageIcon(symbol, isCompact: isCompact)
                            }
                            if let title {
                                Text(title)
                                    .font(Theme.title)
                                    .foregroundStyle(Theme.primary)
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .accessibilityAddTraits(.isHeader)
                            }
                            if let text {
                                Text(text)
                                    .foregroundStyle(Theme.secondary)
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    content()
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, Theme.Space.l)
                .padding(.vertical, Theme.Space.m)
                .padding(.bottom, fadesAboveContinue ? Theme.fadeHeight : 0)
                .entranceEffect()
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { pageHeight = $0 }
            // What scrolls up fades out under the progress bar instead of meeting it at a hard edge.
            .overlay(alignment: .top) {
                EdgeFade(edge: .top, height: Theme.Space.m)
            }
        }
        .safeAreaInset(edge: .bottom) {
            if showsContinue {
                continueButton(enabled: canContinue, title: continueTitle, isPrimary: isContinuePrimary)
                    .padding(.horizontal, Theme.Space.l)
                    .padding(.top, Theme.Space.m)
                    .padding(.bottom, Theme.Space.xs)
                    .background(Theme.background)
                    .background(alignment: .top) {
                        if fadesAboveContinue {
                            EdgeFade()
                                .offset(y: -Theme.fadeHeight)
                        }
                    }
            }
        }
        .background(Theme.background.ignoresSafeArea())
    }

    // Left of the progress bar (the references' place for it), with a full-size tap area.
    private var backButton: some View {
        Button {
            onboarding.back()
        } label: {
            Image(systemName: "chevron.left")
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.secondary)
                .frame(width: Theme.Space.xxl, height: Theme.Space.xxl)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Back"))
    }

    // The design system's primary button, dimmed until the step is done; the secondary one for a skip.
    @ViewBuilder
    private func continueButton(enabled: Bool, title: LocalizedStringKey, isPrimary: Bool = true) -> some View {
        if isPrimary {
            Button(title) {
                onboarding.next()
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!enabled)
        } else {
            Button(title) {
                onboarding.next()
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(!enabled)
        }
    }

    @ViewBuilder
    private func wideButton(_ title: LocalizedStringKey, prominent: Bool, action: @escaping () -> Void) -> some View {
        if prominent {
            Button(title, action: action)
                .buttonStyle(PrimaryButtonStyle())
        } else {
            Button(title, action: action)
                .buttonStyle(SecondaryButtonStyle())
        }
    }

    private func done(_ text: LocalizedStringKey) -> some View {
        Label {
            Text(text)
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.primary)
        } icon: {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Theme.mark)
        }
    }

    private func problem(_ text: LocalizedStringKey) -> some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .font(.footnote)
            .foregroundStyle(Theme.warning)
    }
}

#if DEBUG
extension OnboardingView {
    // Screenshot tests only (Tests/ScreenSnapshotTests.swift); Debug builds only, so never in TestFlight:
    // the login step as logged in or not, whatever the simulator's cookies say (nil goes by the store).
    static var isLoggedInForSnapshots: Bool?
}
#endif
