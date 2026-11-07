import FamilyControls
import SwiftUI

// Phase 6b: over the browser until onboarding is done. The login step is a card at the bottom, so
// Instagram's own login (and then the feed without Reels) stays usable above it; every other step is
// a full page. Continue is enabled once the step is done: logged in, Screen Time set up, the automation
// proven by opening Instagram, a PIN set or skipped; the paywall finishes setup once a plan is active.
struct OnboardingView: View {
    var store: BrowserStore
    // The login card's height from the bottom of the safe area (0 on other steps): ContentView ends the
    // web view above it.
    @Binding var loginCardHeight: CGFloat
    @State private var loginCardContentHeight: CGFloat = 0
    // While Instagram's login form has the keyboard up, the card steps aside (build 91: it rode up with
    // the keyboard and the web view above it had no room left for the fields).
    @State private var isKeyboardShown = false
    @State private var selection = Protection.shared.selection
    @State private var isPickerPresented = false
    @State private var isChoosingPIN = false
    @State private var introScreen = IntroScreen.story
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var onboarding: Onboarding { Onboarding.shared }
    private var protection: Protection { Protection.shared }
    private var redirect: Redirect { Redirect.shared }
    private var purchases: Purchases { Purchases.shared }

    var body: some View {
        Group {
            switch onboarding.step {
            case .welcome: welcome
            case .login: login
            case .screenTime: screenTime
            case .whenYouOpen: whenYouOpen
            case .automation: automation
            case .proof: proof
            case .pin: pin
            case .paywall: paywall
            }
        }
        .tint(.unreelAccent)
        .animation(reduceMotion ? nil : .smooth, value: onboarding.step)
        .familyActivityPicker(isPresented: $isPickerPresented, selection: $selection)
        .onChange(of: selection) { _, newSelection in
            if newSelection != protection.selection {
                protection.save(newSelection)
            }
        }
        .sheet(isPresented: $isChoosingPIN) {
            PINEntryView(purpose: .choose)
        }
        // A trial started, a plan bought or restored: setup is done.
        .onChange(of: purchases.isEntitled) { _, isEntitled in
            if isEntitled == true, onboarding.step == .paywall {
                onboarding.next()
            }
        }
        // A light tap on Continue (a new step or intro screen).
        .sensoryFeedback(.impact(weight: .light), trigger: onboarding.step)
        .sensoryFeedback(.impact(weight: .light), trigger: introScreen)
    }

    // MARK: Steps

    // What the customer gets, in four swipeable screens; "Get started" on the last. The pager gets
    // the width it's offered: a page-style TabView sizes itself from its pages' ideal widths, and
    // unwrapped titles made the first screen wider than the phone (build 81).
    private var welcome: some View {
        VStack(spacing: 12) {
            GeometryReader { proxy in
                TabView(selection: $introScreen) {
                    ForEach(IntroScreen.allCases) { screen in
                        IntroPage(screen: screen)
                            .tag(screen)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
            PageDots(count: IntroScreen.allCases.count, current: introScreen.rawValue)
            Button {
                if let next = IntroScreen(rawValue: introScreen.rawValue + 1) {
                    withAnimation(reduceMotion ? nil : .smooth) {
                        introScreen = next
                    }
                } else {
                    onboarding.next()
                }
            } label: {
                Group {
                    if introScreen == .howItWorks {
                        Text("Get started")
                    } else {
                        Text("Continue")
                    }
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.horizontal, 24)
            .padding(.bottom, 8)
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
    }

    // Instagram's login above, this card below; the feed shows once logged in. The web view ends above
    // the card (never under it: build 90 covered Instagram's cookie dialog), and the card scrolls when
    // it would take more than half the screen (small phones, large text). While the keyboard is up the
    // card is hidden and the web view gets the whole screen, handling the keyboard itself.
    private var login: some View {
        GeometryReader { proxy in
            VStack {
                Spacer()
                if !isKeyboardShown {
                    ScrollView {
                        loginCardContent
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { loginCardContentHeight = $0 }
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(height: min(loginCardContentHeight, proxy.size.height / 2))
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .shadow(color: .black.opacity(0.15), radius: 20, y: 6)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { loginCardHeight = $0 }
                    .onDisappear {
                        loginCardHeight = 0
                    }
                }
            }
        }
        .ignoresSafeArea(.keyboard)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            isKeyboardShown = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            isKeyboardShown = false
        }
        .onDisappear {
            loginCardHeight = 0
            isKeyboardShown = false
        }
    }

    private var loginCardContent: some View {
        VStack(spacing: 12) {
            progress
            Image(systemName: "person.crop.circle.badge.checkmark")
                .font(.title2)
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(LinearGradient.unreel, in: RoundedRectangle(cornerRadius: 14))
                .accessibilityHidden(true)
            Text("Log in to Instagram")
                .font(.system(.title3, design: .rounded, weight: .bold))
            if store.username == nil {
                Text("Instagram runs inside Unreel. You log in once and stay logged in on this iPhone.")
            } else {
                Label("You're in. This is your feed, without Reels.", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }
            continueButton(enabled: store.username != nil, title: "Continue")
        }
        .multilineTextAlignment(.center)
        .padding(20)
        .frame(maxWidth: .infinity)
    }

    private var screenTime: some View {
        page(symbol: "hourglass", title: "Turn on protection",
             text: "Unreel only uses it to notice when you open the real Instagram. Apple keeps the details private, and we never see them.",
             canContinue: protection.isSetUp) {
            VStack(spacing: 14) {
                if protection.authorization == .approved {
                    done("Screen Time access is allowed.")
                } else {
                    // What iOS will show next.
                    ScreenTimePromptMock()
                        .padding(.bottom, 4)
                    wideButton("Allow Screen Time access", prominent: true) {
                        Task { await protection.requestAuthorization() }
                    }
                    .disabled(protection.isRequestingAuthorization)
                }
                if protection.authorization == .approved {
                    if protection.isSetUp {
                        done("The Instagram app is selected.")
                    } else {
                        Text("In the list, select the Instagram app.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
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
            VStack(alignment: .leading, spacing: 16) {
                OpenSequenceVisual()
                FeatureList(mark: .none, items: [
                    .init(symbol: "bell.fill", color: .orange, title: "Notifications",
                          detail: "They still come from Instagram. Tap one and it opens in Unreel."),
                    .init(symbol: "lock.fill", color: .unreelAccent, title: "Without the automation",
                          detail: "Screen Time locks the real Instagram after a minute and sends you here."),
                ])
                .padding(.horizontal, 16)
                .padding(.vertical, 4)
                .unreelCard()
            }
        }
    }

    private var automation: some View {
        page(symbol: "arrow.triangle.branch", title: "Open Unreel instead of Instagram",
             text: "The automation sends you here when you tap Instagram.",
             canContinue: true) {
            VStack(alignment: .leading, spacing: 16) {
                // The finished automation (the owner's video once it's bundled).
                AutomationVideoSlot()
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(RedirectView.steps.indices, id: \.self) { index in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text((index + 1).formatted())
                                .font(.subheadline.bold().monospacedDigit())
                                .foregroundStyle(Color.unreelAccent)
                                .frame(minWidth: 18)
                            Text(RedirectView.steps[index])
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .unreelCard()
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
            VStack(alignment: .leading, spacing: 16) {
                AutomationProofView()
                if redirect.isInstagramInstalled, !redirect.hasPassedProof, redirect.needsProofHelp {
                    VStack(spacing: 8) {
                        wideButton("Continue without it", prominent: false) {
                            onboarding.skipProof()
                        }
                        Text("That's fine. If you open the real Instagram, Screen Time locks it after a minute and sends you here.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 4)
                }
            }
        }
    }

    private var pin: some View {
        page(symbol: "lock.fill", title: "Want it stricter?",
             text: "You can skip this. Give your phone to someone you trust and let them pick a 4-digit PIN they keep. Then turning something back on or stopping protection needs that PIN, or waits 48 hours.",
             canContinue: true, continueTitle: PINLock.shared.isSet ? "Continue" : "Not now") {
            // Centered like the rest of the page.
            VStack(spacing: 18) {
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

    // 6c: the plans. Protection turns on with the trial or purchase; a reinstall with a plan still
    // active (or one just restored) shows it as active.
    @ViewBuilder
    private var paywall: some View {
        if purchases.isEntitled == true {
            page(symbol: "checkmark.seal.fill", title: "Your plan is active", canContinue: true, continueTitle: "Finish setup") {
                EmptyView()
            }
        } else {
            PaywallView()
        }
    }

    // MARK: Parts

    // One step per capsule, the current and earlier ones in the accent.
    private var progress: some View {
        HStack(spacing: 6) {
            ForEach(Onboarding.Step.allCases, id: \.self) { step in
                Capsule()
                    .fill(step.rawValue <= onboarding.step.rawValue ? Color.unreelAccent : Color.secondary.opacity(0.25))
                    .frame(height: 4)
            }
        }
        .accessibilityHidden(true)
    }

    private func page<Content: View>(symbol: String, title: LocalizedStringKey, text: LocalizedStringKey? = nil, canContinue: Bool,
                                     continueTitle: LocalizedStringKey = "Continue", @ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) {
            progress
                .padding(.horizontal, 24)
                .padding(.vertical, 8)
            // Centered when it fits, scrolling when it doesn't (iPhone SE, large text).
            CenteredScroll {
                VStack(spacing: 20) {
                    Image(systemName: symbol)
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 76, height: 76)
                        .background(LinearGradient.unreel, in: RoundedRectangle(cornerRadius: 22))
                        .shadow(color: Color.unreelAccent.opacity(0.35), radius: 16, y: 8)
                        .accessibilityHidden(true)
                    Text(title)
                        .font(.system(.title, design: .rounded, weight: .bold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    if let text {
                        Text(text)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    content()
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
                .entranceEffect()
            }
        }
        .safeAreaInset(edge: .bottom) {
            continueButton(enabled: canContinue, title: continueTitle)
                .padding(.horizontal, 24)
                .padding(.bottom, 8)
                .background(Color(uiColor: .systemGroupedBackground))
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
    }

    // Disabled, a tinted grey pill (build 91: the system's disabled prominent fill was a black pill).
    @ViewBuilder
    private func continueButton(enabled: Bool, title: LocalizedStringKey) -> some View {
        let button = Button {
            onboarding.next()
        } label: {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity)
        }
        if enabled {
            button
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
        } else {
            button
                .buttonStyle(DisabledButtonStyle())
                .disabled(true)
        }
    }

    @ViewBuilder
    private func wideButton(_ title: LocalizedStringKey, prominent: Bool, action: @escaping () -> Void) -> some View {
        let button = Button(action: action) {
            Text(title)
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity)
        }
        if prominent {
            button.buttonStyle(.borderedProminent).controlSize(.large)
        } else {
            button.buttonStyle(.bordered).controlSize(.large)
        }
    }

    private func done(_ text: LocalizedStringKey) -> some View {
        Label(text, systemImage: "checkmark.circle.fill")
            .font(.body.weight(.semibold))
            .foregroundStyle(.green)
    }

    private func problem(_ text: LocalizedStringKey) -> some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .font(.footnote)
            .foregroundStyle(.orange)
    }
}

