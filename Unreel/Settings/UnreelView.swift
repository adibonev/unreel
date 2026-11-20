import FamilyControls
import SwiftUI
import UIKit

// Phase 6a: Unreel's own screen, the tab in the middle of the tab bar (where Instagram has Reels).
// A hero card (protection's status and the streak), "Post in Instagram" (iOS 26+), then cards: Home's
// feed, changes waiting 48 hours, the PIN toggles, the PIN, Screen Time and the Instagram selection
// (until Phase 6b's onboarding), and Stop protection / Turn back on. The shield's debug buttons are in
// the debug menu. D3 (owner, 2026-11-10): in the design system (Theme, direction B2 "Warm paper").
struct UnreelView: View {
    private struct PINEntry: Identifiable {
        let id = UUID()
        let purpose: PINEntryView.Purpose
    }

    var store: BrowserStore
    @State private var isPickerPresented = false
    @State private var selection: FamilyActivitySelection
    @State private var pinEntry: PINEntry?
    // A less strict change asked for with no PIN set: it waits 48 hours once confirmed.
    @State private var withoutPIN: LessStrictChange?
    @State private var isHowItWorksShown = false
    @State private var isTestingAutomation = false
    @State private var isSettingUpAutomation = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .largeTitle) private var streakSize: CGFloat = Theme.streakSize
    @ScaledMetric(relativeTo: .largeTitle) private var shieldHeight: CGFloat = 48
    @ScaledMetric(relativeTo: .title3) private var checkSize: CGFloat = 24
    @ScaledMetric(relativeTo: .body) private var ringSize: CGFloat = 40

    private var protection: Protection { Protection.shared }
    private var toggles: PINToggles { PINToggles.shared }
    private var pinLock: PINLock { PINLock.shared }
    private var pending: PendingChanges { PendingChanges.shared }
    private var redirect: Redirect { Redirect.shared }
    private var hiddenToday: HiddenToday { HiddenToday.shared }

    #if DEBUG
    // Screenshot tests only (the App Store's Home feed frame, owner 2026-11-15): the tab starts at the Home
    // feed label, without the title, the hero and Post in Instagram above it. Debug builds only, so
    // TestFlight and the App Store never get it.
    static var startsAtHomeFeedForSnapshots = false
    #endif

    private static var startsAtHomeFeed: Bool {
        #if DEBUG
        return startsAtHomeFeedForSnapshots
        #else
        return false
        #endif
    }

    // After "Stop protection": also over Instagram when the 48 hours end while Unreel is closed. Set up
    // without the Instagram app, there's no automation to delete.
    @MainActor static var stoppedText: Text {
        Protection.shared.isWithoutApp
            ? Text("Unreel still hides Reels.")
            : Text("Unreel still hides Reels. To open the real Instagram again, delete the Unreel automation. In Shortcuts, tap Automation, swipe left on it and tap Delete.")
    }

    init(store: BrowserStore) {
        self.store = store
        _selection = State(initialValue: Protection.shared.selection)
    }

    // A standard large title that collapses into an inline bar with the system's blur when scrolled
    // (build 78: without a bar, the cards ran under the clock and battery).
    var body: some View {
        NavigationStack {
            content
                .navigationTitle(Text(verbatim: "Unreel"))
                .navigationBarTitleDisplayMode(.large)
                .toolbar(Self.startsAtHomeFeed ? .hidden : .automatic, for: .navigationBar)
        }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.l) {
                if !Self.startsAtHomeFeed {
                    hero
                }
                if protection.status == .stopped {
                    stoppedCard
                }
                // While Instagram is locked, the banner says how to get it back instead.
                if PostMode.isAvailable, !Self.startsAtHomeFeed, protection.status == .on, !protection.isShielded, !protection.isWithoutApp,
                   redirect.isInstagramInstalled {
                    PostWindowCard()
                }
                homeFeedSection
                if !pending.all.isEmpty {
                    waitingSection
                }
                togglesSection
                pinSection
                howItWorksRow
                siteLinks
                setupSection
                if protection.status == .on, !pending.isPending(.stopProtection) {
                    stopSection
                }
                versionFooter
            }
            .padding(.horizontal, Theme.Space.m)
            .padding(.top, Theme.Space.xs)
            // Room for the floating tab bar.
            .padding(.bottom, Theme.Space.xxl * 2)
        }
        .background(Theme.background.ignoresSafeArea())
        .tint(Theme.accent)
        .sheet(isPresented: $isHowItWorksShown) {
            HowUnreelWorksView()
        }
        .sheet(isPresented: $isTestingAutomation) {
            AutomationTestView()
        }
        .sheet(isPresented: $isSettingUpAutomation) {
            AutomationSetupView()
        }
        .sheet(item: $pinEntry) { entry in
            PINEntryView(purpose: entry.purpose)
        }
        .alert(Text("This takes 48 hours"), isPresented: Binding(
            get: { withoutPIN != nil },
            set: { if !$0 { withoutPIN = nil } }
        ), presenting: withoutPIN) { change in
            Button("Start the 48 hours") {
                tap("Start the 48 hours") {
                    PendingChanges.shared.start(change)
                }
            }
            Button("Cancel", role: .cancel) {
                HomeLog.write("less strict: 48 hours not started (Cancel)")
            }
        } message: { _ in
            Text("Without the PIN, this happens in 48 hours. You can cancel it until then.")
        }
        .familyActivityPicker(isPresented: $isPickerPresented, selection: $selection)
        .onChange(of: selection) { _, newSelection in
            if newSelection != protection.selection {
                protection.save(newSelection)
            }
        }
    }

    // The version and build, with a marker when the debug tools are compiled in (D8), so the TestFlight
    // build and the submission build can be told apart on the device. Not translated: a name and numbers.
    private var versionFooter: some View {
        let info = Bundle.main.infoDictionary
        var line = "Unreel \(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
        #if UNREEL_DEBUG_TOOLS
        line += " · debug tools"
        #endif
        return Text(verbatim: line)
            .font(.caption2)
            .foregroundStyle(Theme.secondary)
            .frame(maxWidth: .infinity)
    }

    // MARK: Hero

    private var hero: some View {
        VStack(spacing: Theme.Space.m) {
            // Unreel's mark; the pill below says the status.
            ShieldMark(height: shieldHeight, glows: showsMilestoneGlow)
                .padding(.top, Theme.Space.xs)
            statusPill
            VStack(spacing: Theme.Space.xxs) {
                Text(protection.streakDays, format: .number)
                    .font(Theme.streak(size: streakSize))
                    .monospacedDigit()
                    .foregroundStyle(Theme.primary)
                    .contentTransition(.numericText())
                    .animation(reduceMotion ? nil : .snappy, value: protection.streakDays)
                    .sensoryFeedback(.increase, trigger: protection.streakDays) { old, new in new > old }
                SectionLabel("Days protected")
            }
            hiddenTodayStats
            if let heroLine {
                heroLine
                    .font(.footnote)
                    .foregroundStyle(Theme.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(Theme.Space.l)
        .themeCard()
        .accessibilityElement(children: .combine)
    }

    // The milestone glow (owner, 2026-11-10; D5, 2026-11-15): on the day a milestone of 7, 30 or 100 days was
    // first shown, gone the next local day, and only while protection is on and no stop is waiting (owner,
    // 2026-11-11; off, stopping or no entitlement: no glow). The rule is MilestoneRule's.
    private var showsMilestoneGlow: Bool {
        Milestones.shared.glows()
    }

    // What Unreel hid in Home's feed today (owner, 2026-11-09), the daily reward (owner, 2026-11-11): two
    // numbers in the accent, side by side (stacked at accessibility sizes), 0 shown as is.
    private var hiddenTodayStats: some View {
        VStack(spacing: Theme.Space.xs) {
            SectionLabel("Hidden today")
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: Theme.Space.s))
                : AnyLayout(HStackLayout(alignment: .top, spacing: Theme.Space.m))
            layout {
                stat(hiddenToday.counts.reels, label: "Reels")
                stat(hiddenToday.counts.suggested, label: "Suggested")
            }
        }
        .padding(.top, Theme.Space.xs)
    }

    private func stat(_ count: Int, label: LocalizedStringKey) -> some View {
        VStack(spacing: Theme.Space.xxs) {
            Text(count, format: .number)
                .font(Theme.stat)
                .monospacedDigit()
                // The accent only while protection is on (owner, 2026-11-11); off, stopped or ended: calm.
                .foregroundStyle(protection.status == .on ? Theme.mark : Theme.secondary)
                .contentTransition(.numericText())
                .animation(reduceMotion ? nil : .snappy, value: count)
            SectionLabel(label)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    // Only where it explains something (owner, 2026-11-11): while protection is on, "Days protected" says
    // it already, except on day 1 (a lone "1" can look like nothing happened yet); while a stop waits,
    // what it costs.
    private var heroLine: Text? {
        switch protection.status {
        case .on:
            let streak = protection.streakDays
            if pending.isPending(.stopProtection), streak > 0 {
                return Text("You'll lose your \(streak)-day streak.")
            }
            return streak <= 1 ? Text("Today counts as your first day.") : nil
        case .off:
            return Text("Unreel lost its Screen Time access. Allow it again to turn protection back on.")
        case .stopped:
            return Text("Turn protection back on to start a new streak.")
        case .notSetUp:
            return Text("Set up Screen Time below to start.")
        // Unreel shows only the paywall then.
        case .checking, .noEntitlement:
            return nil
        }
    }

    // The dot says it: the accent on, orange while a stop waits (with the time left), red off.
    private var statusPill: some View {
        TimelineView(.periodic(from: .now, by: 60)) { _ in
            StatusPill(pillText, dot: pillDot, isLoading: protection.status == .checking)
        }
    }

    private var pillText: Text {
        switch protection.status {
        case .on:
            guard let remaining = pending.remaining(.stopProtection) else {
                return Text("Protection is on")
            }
            let time = Duration.seconds(remaining).formatted(.units(allowed: [.days, .hours, .minutes], width: .narrow, maximumUnitCount: 2))
            return Text("Stopping in \(time)")
        case .off, .noEntitlement:
            return Text("Protection is off")
        case .stopped:
            return Text("Protection is stopped")
        case .checking, .notSetUp:
            return Text("Protection isn't set up")
        }
    }

    private var pillDot: Color {
        switch protection.status {
        case .on: pending.isPending(.stopProtection) ? Theme.warning : Theme.mark
        // "Protection is off" is a real warning (owner, 2026-11-11), whichever the reason.
        case .off, .noEntitlement: Theme.danger
        case .stopped, .checking, .notSetUp: Theme.secondary
        }
    }

    // Stopped: how to remove the automation, and the way back.
    private var stoppedCard: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            Self.stoppedText
                .foregroundStyle(Theme.primary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                tap("Turn protection back on") {
                    protection.resume()
                }
            } label: {
                Text("Turn protection back on")
            }
            .buttonStyle(PrimaryButtonStyle())
            Button {
                tap("Open Shortcuts") {
                    UIApplication.shared.open(URL(string: "shortcuts://")!)
                }
            } label: {
                Text("Open Shortcuts", tableName: "Penalty",
                     comment: "Banner in Unreel while the real Instagram app is blocked: button that opens Apple's Shortcuts app (use its name in this language).")
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .padding(Theme.Space.m)
        .themeCard()
    }

    // MARK: Home feed

    // Equally strict both ways: no PIN, at once.
    private var homeFeedSection: some View {
        section("Home feed", footer: "Reels and suggested posts stay hidden either way.") {
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: Theme.Space.s))
                : AnyLayout(HStackLayout(alignment: .top, spacing: Theme.Space.s))
            layout {
                feedCard(.friendsFirst, symbol: "person.2.fill", "Friends first", "Instagram's own order, with friends' posts and Stories first. You'll still see ads.")
                feedCard(.newestFirst, symbol: "clock.fill", "Newest first", "Accounts you follow, newest first, with no ads.")
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    // Centered; the mark at the bottom of both cards (they keep one height) shows the choice, no outline.
    private func feedCard(_ feed: BrowserStore.HomeFeed, symbol: String, _ title: LocalizedStringKey, _ description: LocalizedStringKey) -> some View {
        let isSelected = store.homeFeed == feed
        return Button {
            guard !isSelected else { return }
            tap("home feed \(feed.rawValue)") {
                withAnimation(reduceMotion ? nil : .smooth) {
                    store.setHomeFeed(feed)
                }
            }
        } label: {
            VStack(spacing: Theme.Space.xs) {
                Image(systemName: symbol)
                    .font(.body)
                    .foregroundStyle(Theme.secondary)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Theme.primary)
                Text(description)
                    .font(.footnote)
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: Theme.Space.xxs)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(isSelected ? Theme.mark : Theme.secondary)
                    .accessibilityHidden(true)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(Theme.Space.m)
            .themeCard()
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: Waiting changes

    private var waitingSection: some View {
        section("Waiting", footer: "Without the PIN, a change happens 48 hours after you ask for it. You can cancel it until then.") {
            VStack(spacing: 0) {
                ForEach(Array(pending.all.enumerated()), id: \.element.id) { index, item in
                    if index > 0 {
                        RowDivider(leading: dynamicTypeSize.isAccessibilitySize ? Theme.Space.m : Theme.Space.m * 2 + ringSize)
                    }
                    waitingRow(item.change)
                }
            }
            .themeCard()
        }
    }

    // What, a ring with the share of the 48 hours that has passed, the time left (trusted, read every
    // second) and Cancel. At accessibility sizes the ring is left out and Cancel goes under the text, so
    // the words get the width.
    private func waitingRow(_ change: LessStrictChange) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let remaining = pending.remaining(change) ?? 0
            let isLarge = dynamicTypeSize.isAccessibilitySize
            let layout = isLarge
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Space.s))
                : AnyLayout(HStackLayout(spacing: Theme.Space.m))
            layout {
                if !isLarge {
                    ProgressRing(progress: 1 - remaining / PendingChanges.delay)
                        .frame(width: ringSize, height: ringSize)
                }
                VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                    Group {
                        switch change {
                        case .turnOn(.reelsInDMs): Text("Turn on Reels sent in DMs")
                        case .turnOn(.stories): Text("Turn on Stories")
                        case .removePIN: Text("Remove the PIN")
                        case .stopProtection: Text("Stop protection")
                        }
                    }
                    .foregroundStyle(Theme.primary)
                    Text("Happens in \(Duration.seconds(remaining).formatted(.time(pattern: .hourMinuteSecond)))")
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(Theme.secondary)
                }
                if !isLarge {
                    Spacer(minLength: Theme.Space.xs)
                }
                Button("Cancel") {
                    tap("Cancel \(change.logName)") {
                        withAnimation(reduceMotion ? nil : .smooth) {
                            pending.cancel(change)
                        }
                    }
                }
                .buttonStyle(SecondaryButtonStyle(isCompact: true))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Theme.Space.m)
        }
    }

    // MARK: Toggles and PIN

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

    // Turning a toggle off is stricter and always free; turning it on needs the PIN (the lock badge)
    // or, without one set, 48 hours.
    private func toggleRow(_ toggle: PINToggle, symbol: String, _ title: LocalizedStringKey, _ description: LocalizedStringKey) -> some View {
        let isOn = toggles.on.contains(toggle)
        return Toggle(isOn: Binding(
            get: { isOn },
            set: { newValue in
                tap("\(toggle.rawValue) \(newValue ? "on" : "off")") {
                    if newValue {
                        askForLessStrict(.turnOn(toggle))
                    } else {
                        toggles.set(toggle, isOn: false)
                    }
                }
            }
        )) {
            ThemeRow(symbol: symbol, description: Text(description), isPadded: false) {
                HStack(spacing: Theme.Space.xs) {
                    Text(title)
                    if !isOn, pinLock.isSet {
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

    // Onboarding's What changes and How it works again.
    private var howItWorksRow: some View {
        Button {
            tap("How Unreel works") {
                isHowItWorksShown = true
            }
        } label: {
            ThemeRow(symbol: "questionmark.circle", title: Text("How Unreel works")) {
                chevron()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .themeCard()
    }

    // Our website's Privacy Policy and Support pages, in the app's language (SiteLinks; owner, 2026-11-15).
    // Above them, where the user had to agree to Meta app events first (MetaConsent), the switch for it.
    private var siteLinks: some View {
        VStack(spacing: 0) {
            if MetaConsent.shared.showsSetting {
                adMeasurementRow
                RowDivider()
            }
            siteLink("hand.raised", Text("Privacy Policy"), SiteLinks.privacyPolicy)
            RowDivider()
            siteLink("envelope", Text("Support"), SiteLinks.support)
        }
        .themeCard()
    }

    // 1.0.1 (owner, 2026-11-20): onboarding's "Help us measure our ads?" answer. Free both ways and at
    // once: it has nothing to do with protection, so no PIN and no 48 hours.
    private var adMeasurementRow: some View {
        Toggle(isOn: Binding(
            get: { MetaConsent.shared.allowsMeasurement },
            set: { newValue in
                tap("ad measurement \(newValue ? "on" : "off")") {
                    MetaConsent.shared.set(newValue, from: "Unreel tab")
                }
            }
        )) {
            ThemeRow(symbol: "chart.bar", title: Text("Ad measurement"),
                     description: Text("Unreel tells Meta when you install or open the app, start a trial or buy a plan. Nothing from Instagram is sent."),
                     isPadded: false)
        }
        .padding(Theme.Space.m)
    }

    private func siteLink(_ symbol: String, _ title: Text, _ url: URL) -> some View {
        Link(destination: url) {
            ThemeRow(symbol: symbol, title: title) {
                Image(systemName: "arrow.up.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.secondary)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var pinSection: some View {
        section("PIN", footer: "It's optional. Someone you trust picks the PIN and keeps it.") {
            // The state, then the buttons: side by side, stacked at accessibility text sizes.
            VStack(spacing: Theme.Space.m) {
                ThemeRow(symbol: "lock.fill", title: pinLock.isSet ? Text("PIN set") : Text("No PIN"), isPadded: false)
                if pinLock.isSet {
                    let layout = dynamicTypeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(spacing: Theme.Space.xs))
                        : AnyLayout(HStackLayout(spacing: Theme.Space.s))
                    layout {
                        pinButton("Change PIN", log: "Change PIN") {
                            pinEntry = PINEntry(purpose: .change)
                        }
                        pinButton("Remove PIN", log: "Remove PIN", role: .destructive) {
                            pinEntry = PINEntry(purpose: .allow(.removePIN))
                        }
                    }
                } else {
                    pinButton("Set PIN", log: "Set PIN") {
                        pinEntry = PINEntry(purpose: .choose)
                    }
                }
            }
            .padding(Theme.Space.m)
            .themeCard()
        }
    }

    // The beige button; a destructive one has red text.
    private func pinButton(_ title: LocalizedStringKey, log: String, role: ButtonRole? = nil,
                           action: @escaping () -> Void) -> some View {
        Button(role: role) {
            tap(log) {
                action()
            }
        } label: {
            Text(title)
        }
        .buttonStyle(SecondaryButtonStyle())
    }

    // MARK: Setup

    // A checkmark when Screen Time access and the selection are fine; details only when they aren't. Set up
    // without the Instagram app (owner, 2026-11-15): that row says so, and there's no automation or lock.
    private var setupSection: some View {
        section("Setup", footer: protection.isWithoutApp
                ? "Unreel uses Screen Time only to keep instagram.com closed in other browsers."
                : "Unreel uses Screen Time only to notice when the real Instagram is used.") {
            VStack(spacing: 0) {
                if protection.authorization == .approved {
                    statusRow(symbol: "hourglass", Text("Screen Time"), okLabel: Text("Screen Time access is allowed."))
                } else {
                    VStack(alignment: .leading, spacing: Theme.Space.s) {
                        ThemeRow(symbol: "hourglass", title: Text("Screen Time"), isPadded: false)
                        Button {
                            let start = ContinuousClock.now
                            logTap("Allow Screen Time access", since: start)
                            Task {
                                await protection.requestAuthorization()
                                logTap("Allow Screen Time access, answered", since: start)
                            }
                        } label: {
                            Text("Allow Screen Time access")
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(protection.isRequestingAuthorization)
                    }
                    .padding(Theme.Space.m)
                }
                if protection.authorization == .approved {
                    RowDivider()
                    if protection.isWithoutApp {
                        withoutAppRow
                    } else if protection.isSetUp {
                        Button {
                            tap("Choose Instagram") {
                                isPickerPresented = true
                            }
                        } label: {
                            statusRow(symbol: Self.instagramSymbol, Text("Instagram app"),
                                      okLabel: Text("The Instagram app is selected."), showsChevron: true)
                        }
                        .buttonStyle(.plain)
                    } else {
                        selectionProblems
                    }
                }
                if !protection.isWithoutApp {
                    RowDivider()
                    automationRow
                    if protection.status == .on {
                        RowDivider()
                        screenTimeLockRow
                    }
                }
            }
            .themeCard()
        }
    }

    // The Instagram rows use a one-color SF Symbol like the other rows (owner, 2026-11-10: a stand-in, not
    // a recolored Instagram glyph; Meta's glyph stays only where onboarding shows the app).
    private static let instagramSymbol = "camera"

    // Without the Instagram app: not installed, or installed since, with the way to set up the automation.
    private var withoutAppRow: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            ThemeRow(symbol: Self.instagramSymbol, title: Text("Instagram app"), isPadded: false) {
                if !redirect.isInstagramInstalled {
                    Text("Not installed")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondary)
                }
            }
            if redirect.isInstagramInstalled {
                Text("Instagram is installed now. Set up the automation so tapping it opens Unreel.")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    tap("Set up the automation") {
                        isSettingUpAutomation = true
                    }
                } label: {
                    Text("Set up the automation")
                }
                .buttonStyle(PrimaryButtonStyle())
            } else {
                Text("You don't have the Instagram app, so there's nothing to redirect. Unreel works on its own.")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(Theme.Space.m)
    }

    // Not working: the proof was skipped in onboarding, or the real Instagram was used with no run of
    // the action for 24 hours (build 86: on iOS 27.2 automations may not fire at all). The shield
    // still guards Instagram; "Test again" is onboarding's proof.
    @ViewBuilder
    private var automationRow: some View {
        if redirect.looksBroken {
            notWorkingRow(symbol: "arrow.uturn.backward", Text("Automation"),
                          text: "Instagram didn't send you back to Unreel. Screen Time still locks it after a minute.",
                          button: "Test again", log: "Test again") {
                isTestingAutomation = true
            }
        } else {
            statusRow(symbol: "arrow.uturn.backward", Text("Automation"),
                      okLabel: Text("The automation brings you back from Instagram."))
        }
    }

    // The monitor that shields the real Instagram: not working when iOS doesn't run its extension
    // (build 87). "Check again" starts it over and waits up to 15 s for the extension.
    @ViewBuilder
    private var screenTimeLockRow: some View {
        if protection.isCheckingMonitor {
            ThemeRow(symbol: "lock.fill", title: Text("Screen Time lock")) {
                ProgressView()
            }
        } else if protection.isMonitorWorking {
            statusRow(symbol: "lock.fill", Text("Screen Time lock"),
                      okLabel: Text("Screen Time locks the real Instagram after a minute."))
        } else {
            notWorkingRow(symbol: "lock.fill", Text("Screen Time lock"),
                          text: "iOS isn't running Unreel's Screen Time check. Make sure Settings → Screen Time → App & Website Activity is on, then restart the iPhone.",
                          button: "Check again", log: "Check again (Screen Time lock)") {
                protection.restartMonitoring()
            }
        }
    }

    private func notWorkingRow(symbol: String, _ title: Text, text: LocalizedStringKey,
                               button: LocalizedStringKey, log: String, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            ThemeRow(symbol: symbol, isPadded: false) {
                VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                    title
                    Label("Not working", systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.warning)
                }
            }
            Text(text)
                .font(.footnote)
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                tap(log, action)
            } label: {
                Text(button)
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(Theme.Space.m)
    }

    // One check mark for every row: same symbol, size and weight (build 78: they differed).
    private func statusRow(symbol: String, _ title: Text, okLabel: Text, showsChevron: Bool = false) -> some View {
        ThemeRow(symbol: symbol, title: title) {
            Image(systemName: "checkmark.circle.fill")
                .font(.title3)
                .foregroundStyle(Theme.mark)
                .frame(width: checkSize, height: checkSize)
                .accessibilityLabel(okLabel)
            if showsChevron {
                chevron()
            }
        }
        .contentShape(Rectangle())
    }

    private var selectionProblems: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            ThemeRow(symbol: Self.instagramSymbol, title: Text("Instagram app"), isPadded: false) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(Theme.warning)
                    .accessibilityHidden(true)
            }
            ForEach(Array(protection.selection.applicationTokens), id: \.self) { token in
                Label(token)
            }
            ForEach(Array(protection.selection.webDomainTokens), id: \.self) { token in
                Label(token)
            }
            ForEach(Array(protection.selection.categoryTokens), id: \.self) { token in
                Label(token)
            }
            if !protection.hasOneApp {
                problem("Select only one app, Instagram.")
            }
            if protection.hasCategories {
                problem("Don't select categories, only the Instagram app.")
            }
            Button {
                tap("Choose Instagram") {
                    isPickerPresented = true
                }
            } label: {
                Text("Choose Instagram")
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(Theme.Space.m)
    }

    // MARK: Stop

    // Quiet on purpose: plain red text at the bottom (red: a real, destructive action).
    private var stopSection: some View {
        VStack(spacing: Theme.Space.xs) {
            Button(role: .destructive) {
                tap("Stop protection") {
                    askForLessStrict(.stopProtection)
                }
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

    private func chevron() -> some View {
        Image(systemName: "chevron.right")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Theme.secondary)
            .accessibilityHidden(true)
    }

    // A less strict change: the PIN, or without one set, 48 hours. With a PIN set, the PIN screen's
    // "I don't have the PIN" leads to the 48 hours too.
    private func askForLessStrict(_ change: LessStrictChange) {
        if pinLock.isSet {
            HomeLog.write("less strict: \(change.logName), asking for the PIN")
            pinEntry = PINEntry(purpose: .allow(change))
        } else {
            HomeLog.write("less strict: \(change.logName), no PIN set, asking to start the 48 hours")
            withoutPIN = change
        }
    }

    private func problem(_ text: LocalizedStringKey) -> some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .font(.footnote)
            .foregroundStyle(Theme.warning)
    }

    // Debug tool (until Phase 7): every tap in Home's URL log with how long its action took (build 65:
    // taps that seemed to do nothing).
    private func tap(_ name: String, _ action: () -> Void) {
        let start = ContinuousClock.now
        action()
        logTap(name, since: start)
    }

    private func logTap(_ name: String, since start: ContinuousClock.Instant) {
        HomeLog.write("unreel tap: \(name) (\(Int((ContinuousClock.now - start) / .milliseconds(1))) ms)")
    }
}

// The share of a waiting change's 48 hours that has passed.
private struct ProgressRing: View {
    let progress: Double

    var body: some View {
        ZStack {
            Circle()
                .stroke(Theme.separator, lineWidth: Theme.Space.xxs + 1)
            Circle()
                .trim(from: 0, to: max(0.02, min(progress, 1)))
                .stroke(Theme.mark, style: StrokeStyle(lineWidth: Theme.Space.xxs + 1, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Image(systemName: "hourglass")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.mark)
        }
        .accessibilityHidden(true)
    }
}
