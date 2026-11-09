import FamilyControls
import SwiftUI
import UIKit

// Phase 6a: Unreel's own screen, the tab in the middle of the tab bar (where Instagram has Reels).
// A hero card (protection's status and the streak), "Post in Instagram" (iOS 26+), then cards: Home's
// feed, changes waiting 48 hours, the PIN toggles, the PIN, Screen Time and the Instagram selection
// (until Phase 6b's onboarding), and Stop protection / Turn back on. The shield's debug buttons are in
// the debug menu.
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .largeTitle) private var streakSize: CGFloat = 64
    @ScaledMetric(relativeTo: .title3) private var checkSize: CGFloat = 24
    // The same size as IconTile.
    @ScaledMetric(relativeTo: .body) private var tileSize: CGFloat = 30

    private var protection: Protection { Protection.shared }
    private var toggles: PINToggles { PINToggles.shared }
    private var pinLock: PINLock { PINLock.shared }
    private var pending: PendingChanges { PendingChanges.shared }
    private var redirect: Redirect { Redirect.shared }
    private var hiddenToday: HiddenToday { HiddenToday.shared }

    // After "Stop protection": also over Instagram when the 48 hours end while Unreel is closed.
    static var stoppedText: Text {
        Text("Unreel still hides Reels. To open the real Instagram again, delete the Unreel automation. In Shortcuts, tap Automation, swipe left on it and tap Delete.")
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
        }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                hero
                if protection.status == .stopped {
                    stoppedCard
                }
                // While Instagram is locked, the banner says how to get it back instead.
                if PostMode.isAvailable, protection.status == .on, !protection.isShielded {
                    PostWindowCard()
                }
                homeFeedSection
                if !pending.all.isEmpty {
                    waitingSection
                }
                togglesSection
                pinSection
                howItWorksRow
                setupSection
                if protection.status == .on, !pending.isPending(.stopProtection) {
                    stopSection
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            // Room for the floating tab bar.
            .padding(.bottom, 96)
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .tint(.unreelAccent)
        .sheet(isPresented: $isHowItWorksShown) {
            HowUnreelWorksView()
        }
        .sheet(isPresented: $isTestingAutomation) {
            AutomationTestView()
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
            Button("Cancel", role: .cancel) {}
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

    // MARK: Hero

    private var hero: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(.white.opacity(0.28))
                    .frame(width: 96, height: 96)
                    .blur(radius: 20)
                // Unreel's mark (the app icon's); the pill below says the status.
                UnreelMarkShape()
                    .fill(.white)
                    .frame(width: 56 * UnreelMarkShape.aspectRatio, height: 56)
                    .shadow(color: .white.opacity(0.45), radius: 12)
            }
            .accessibilityHidden(true)
            statusPill
            VStack(spacing: 2) {
                Text(protection.streakDays, format: .number)
                    .font(.system(size: streakSize, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .animation(reduceMotion ? nil : .snappy, value: protection.streakDays)
                    .sensoryFeedback(.increase, trigger: protection.streakDays) { old, new in new > old }
                Text("Days protected")
                    .font(.headline)
                if let hiddenTodayLine {
                    hiddenTodayLine
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.85))
                        .multilineTextAlignment(.center)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                        .minimumScaleFactor(0.8)
                        .contentTransition(.numericText())
                        .animation(reduceMotion ? nil : .snappy, value: [hiddenToday.counts.reels, hiddenToday.counts.suggested])
                        .padding(.top, 6)
                }
            }
            if let heroLine {
                heroLine
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.85))
                    .multilineTextAlignment(.center)
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 20)
        .background(LinearGradient.unreel, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: Color.unreelAccent.opacity(0.3), radius: 18, y: 8)
        .accessibilityElement(children: .combine)
    }

    // What Unreel hid in Home's feed today (owner, 2026-11-09): only once something was, without a zero part.
    private var hiddenTodayLine: Text? {
        switch (hiddenToday.counts.reels, hiddenToday.counts.suggested) {
        case (0, 0):
            nil
        case (let reels, 0):
            Text("Hidden today: \(reels) Reels")
        case (0, let suggested):
            Text("Hidden today: \(suggested) suggested posts")
        case (let reels, let suggested):
            Text("Hidden today: \(reels) Reels and \(suggested) suggested posts")
        }
    }

    private var heroLine: Text? {
        switch protection.status {
        case .on:
            if protection.streakDays <= 1 {
                return Text("Today counts as your first day.")
            }
            return Text("Days in a row with protection on.")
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

    // Green on, orange while a stop waits (with the time left), red off.
    private var statusPill: some View {
        TimelineView(.periodic(from: .now, by: 60)) { _ in
            HStack(spacing: 6) {
                if protection.status == .checking {
                    ProgressView()
                        .tint(.white)
                        .controlSize(.small)
                } else {
                    pillText
                        .font(.subheadline.weight(.semibold))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(pillColor, in: Capsule())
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

    private var pillColor: Color {
        switch protection.status {
        case .on: pending.isPending(.stopProtection) ? Color.orange : Color.green
        case .off: Color.red
        case .stopped, .checking, .notSetUp, .noEntitlement: Color.white.opacity(0.22)
        }
    }

    // Stopped: how to remove the automation, and the way back.
    private var stoppedCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Self.stoppedText
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                tap("Turn protection back on") {
                    protection.resume()
                }
            } label: {
                Text("Turn protection back on")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            Button {
                tap("Open Shortcuts") {
                    UIApplication.shared.open(URL(string: "shortcuts://")!)
                }
            } label: {
                Text("Open Shortcuts", tableName: "Penalty",
                     comment: "Banner in Unreel while the real Instagram app is blocked: button that opens Apple's Shortcuts app (use its name in this language).")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
        .padding(16)
        .unreelCard()
    }

    // MARK: Home feed

    // Equally strict both ways: no PIN, at once.
    private var homeFeedSection: some View {
        section("Home feed", footer: "Reels and suggested posts stay hidden either way.") {
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 12))
                : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
            layout {
                feedCard(.friendsFirst, symbol: "person.2.fill", "Friends first", "Instagram's own order, with friends' posts and stories first. You'll still see ads.")
                feedCard(.newestFirst, symbol: "clock.fill", "Newest first", "Accounts you follow, newest first, with no ads.")
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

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
            // Centered; the mark sits at the bottom of both cards, which keep one height.
            VStack(spacing: 10) {
                IconTile(symbol: symbol, color: .unreelAccent)
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(description)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Group {
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.white, Color.unreelAccent)
                    } else {
                        Image(systemName: "circle")
                            .foregroundStyle(.tertiary)
                    }
                }
                .font(.title2)
                .accessibilityHidden(true)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(14)
            .unreelCard()
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(isSelected ? Color.unreelAccent : Color.primary.opacity(0.08), lineWidth: isSelected ? 2 : 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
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
                        Divider().padding(.leading, 70)
                    }
                    waitingRow(item.change)
                }
            }
            .unreelCard()
        }
    }

    // What, a ring with the share of the 48 hours that has passed, the time left (trusted, read every
    // second) and Cancel.
    private func waitingRow(_ change: LessStrictChange) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let remaining = pending.remaining(change) ?? 0
            HStack(spacing: 14) {
                ProgressRing(progress: 1 - remaining / PendingChanges.delay)
                    .frame(width: 40, height: 40)
                VStack(alignment: .leading, spacing: 2) {
                    switch change {
                    case .turnOn(.reelsInDMs): Text("Turn on Reels sent in DMs")
                    case .turnOn(.stories): Text("Turn on Stories")
                    case .removePIN: Text("Remove the PIN")
                    case .stopProtection: Text("Stop protection")
                    }
                    Text("Happens in \(Duration.seconds(remaining).formatted(.time(pattern: .hourMinuteSecond)))")
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Button("Cancel") {
                    tap("Cancel \(change.logName)") {
                        withAnimation(reduceMotion ? nil : .smooth) {
                            pending.cancel(change)
                        }
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
    }

    // MARK: Toggles and PIN

    private var togglesSection: some View {
        section("Allowed", footer: "Turning something off works right away. Turning it back on needs the PIN, or takes 48 hours without it.") {
            VStack(spacing: 0) {
                toggleRow(.stories, symbol: "circle.dashed.inset.filled", color: .orange,
                          "Stories", "When it's off, Unreel hides stories and highlights.")
                Divider().padding(.leading, 58)
                toggleRow(.reelsInDMs, symbol: "paperplane.fill", color: .blue,
                          "Reels sent in DMs", "A reel someone sends you plays on its own, without the next ones.")
            }
            .unreelCard()
        }
    }

    // Turning a toggle off is stricter and always free; turning it on needs the PIN (the lock badge)
    // or, without one set, 48 hours.
    private func toggleRow(_ toggle: PINToggle, symbol: String, color: Color, _ title: LocalizedStringKey, _ description: LocalizedStringKey) -> some View {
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
            HStack(spacing: 12) {
                IconTile(symbol: symbol, color: color)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(title)
                        if !isOn, pinLock.isSet {
                            Image(systemName: "lock.fill")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .accessibilityLabel(Text("Needs the PIN"))
                        }
                    }
                    Text(description)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    // Onboarding's What changes and How it works again.
    private var howItWorksRow: some View {
        Button {
            tap("How Unreel works") {
                isHowItWorksShown = true
            }
        } label: {
            HStack(spacing: 12) {
                IconTile(symbol: "questionmark", color: .unreelAccent)
                Text("How Unreel works")
                    .foregroundStyle(.primary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .unreelCard()
    }

    private var pinSection: some View {
        section("PIN", footer: "It's optional. Someone you trust picks the PIN and keeps it.") {
            // The state, then centered buttons: side by side, stacked at accessibility text sizes.
            VStack(spacing: 14) {
                HStack(spacing: 12) {
                    IconTile(symbol: "lock.fill", color: .gray)
                    pinLock.isSet ? Text("PIN set") : Text("No PIN")
                    Spacer()
                }
                if pinLock.isSet {
                    let layout = dynamicTypeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(spacing: 10))
                        : AnyLayout(HStackLayout(spacing: 12))
                    layout {
                        pinButton("Change PIN", log: "Change PIN", tint: .unreelAccent) {
                            pinEntry = PINEntry(purpose: .change)
                        }
                        pinButton("Remove PIN", log: "Remove PIN", tint: .red, role: .destructive) {
                            pinEntry = PINEntry(purpose: .allow(.removePIN))
                        }
                    }
                } else {
                    pinButton("Set PIN", log: "Set PIN", tint: .unreelAccent) {
                        pinEntry = PINEntry(purpose: .choose)
                    }
                }
            }
            .padding(14)
            .unreelCard()
        }
    }

    private func pinButton(_ title: LocalizedStringKey, log: String, tint: Color, role: ButtonRole? = nil,
                           action: @escaping () -> Void) -> some View {
        Button(role: role) {
            tap(log) {
                action()
            }
        } label: {
            Text(title)
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .tint(tint)
    }

    // MARK: Setup

    // A checkmark when Screen Time access and the selection are fine; details only when they aren't.
    private var setupSection: some View {
        section("Setup", footer: "Unreel uses Screen Time only to notice when the real Instagram is used.") {
            VStack(spacing: 0) {
                if protection.authorization == .approved {
                    statusRow(symbol: "hourglass", color: .indigo, Text("Screen Time"), okLabel: Text("Screen Time access is allowed."))
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 12) {
                            IconTile(symbol: "hourglass", color: .indigo)
                            Text("Screen Time")
                            Spacer()
                        }
                        Button {
                            let start = ContinuousClock.now
                            logTap("Allow Screen Time access", since: start)
                            Task {
                                await protection.requestAuthorization()
                                logTap("Allow Screen Time access, answered", since: start)
                            }
                        } label: {
                            Text("Allow Screen Time access")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(protection.isRequestingAuthorization)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                }
                if protection.authorization == .approved {
                    Divider().padding(.leading, 58)
                    if protection.isSetUp {
                        Button {
                            tap("Choose Instagram") {
                                isPickerPresented = true
                            }
                        } label: {
                            statusRow(symbol: nil, color: .teal, Text("Instagram app"),
                                      okLabel: Text("The Instagram app is selected."), showsChevron: true)
                        }
                        .buttonStyle(.plain)
                    } else {
                        selectionProblems
                    }
                }
                Divider().padding(.leading, 58)
                automationRow
                if protection.status == .on {
                    Divider().padding(.leading, 58)
                    screenTimeLockRow
                }
            }
            .unreelCard()
        }
    }

    // Not working: the proof was skipped in onboarding, or the real Instagram was used with no run of
    // the action for 24 hours (build 86: on iOS 27.2 automations may not fire at all). The shield
    // still guards Instagram; "Test again" is onboarding's proof.
    @ViewBuilder
    private var automationRow: some View {
        if redirect.looksBroken {
            notWorkingRow(symbol: "arrow.uturn.backward", color: .blue, Text("Automation"),
                          text: "Instagram didn't send you back to Unreel. Screen Time still locks it after a minute.",
                          button: "Test again", log: "Test again") {
                isTestingAutomation = true
            }
        } else {
            statusRow(symbol: "arrow.uturn.backward", color: .blue, Text("Automation"),
                      okLabel: Text("The automation brings you back from Instagram."))
        }
    }

    // The monitor that shields the real Instagram: not working when iOS doesn't run its extension
    // (build 87). "Check again" starts it over and waits up to 15 s for the extension.
    @ViewBuilder
    private var screenTimeLockRow: some View {
        if protection.isCheckingMonitor {
            HStack(spacing: 12) {
                IconTile(symbol: "lock.fill", color: .purple)
                Text("Screen Time lock")
                Spacer(minLength: 8)
                ProgressView()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        } else if protection.isMonitorWorking {
            statusRow(symbol: "lock.fill", color: .purple, Text("Screen Time lock"),
                      okLabel: Text("Screen Time locks the real Instagram after a minute."))
        } else {
            notWorkingRow(symbol: "lock.fill", color: .purple, Text("Screen Time lock"),
                          text: "iOS isn't running Unreel's Screen Time check. Make sure Settings → Screen Time → App & Website Activity is on, then restart the iPhone.",
                          button: "Check again", log: "Check again (Screen Time lock)") {
                protection.restartMonitoring()
            }
        }
    }

    private func notWorkingRow(symbol: String, color: Color, _ title: Text, text: LocalizedStringKey,
                               button: LocalizedStringKey, log: String, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                IconTile(symbol: symbol, color: color)
                VStack(alignment: .leading, spacing: 2) {
                    title
                    Label("Not working", systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.orange)
                }
                Spacer()
            }
            Text(text)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                tap(log, action)
            } label: {
                Text(button)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    // One check mark for both rows: same symbol, size and weight (build 78: they differed).
    // A nil symbol is Instagram's own icon (Meta's glyph on its white tile, see InstagramAppIcon).
    private func statusRow(symbol: String?, color: Color, _ title: Text, okLabel: Text, showsChevron: Bool = false) -> some View {
        HStack(spacing: 12) {
            if let symbol {
                IconTile(symbol: symbol, color: color)
            } else {
                InstagramAppIcon(size: tileSize)
            }
            title
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 8)
            Image(systemName: "checkmark.circle.fill")
                .font(.title3.weight(.regular))
                .imageScale(.medium)
                .symbolRenderingMode(.palette)
                .foregroundStyle(.white, Color.green)
                .frame(width: checkSize, height: checkSize)
                .accessibilityLabel(okLabel)
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }

    private var selectionProblems: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                InstagramAppIcon(size: tileSize)
                Text("Instagram app")
                Spacer()
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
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
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    // MARK: Stop

    // Quiet on purpose: plain red text at the bottom.
    private var stopSection: some View {
        VStack(spacing: 6) {
            Button(role: .destructive) {
                tap("Stop protection") {
                    askForLessStrict(.stopProtection)
                }
            } label: {
                Text("Stop protection")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.red)
            }
            .buttonStyle(.plain)
            Text("With the PIN, protection stops at once. Without it, it stops 48 hours later.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    // MARK: Helpers

    private func section<Content: View>(_ title: LocalizedStringKey, footer: LocalizedStringKey,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.horizontal, 4)
            content()
            Text(footer)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 4)
        }
    }

    // A less strict change: the PIN, or without one set, 48 hours. With a PIN set, the PIN screen's
    // "I don't have the PIN" leads to the 48 hours too.
    private func askForLessStrict(_ change: LessStrictChange) {
        if pinLock.isSet {
            pinEntry = PINEntry(purpose: .allow(change))
        } else {
            withoutPIN = change
        }
    }

    private func problem(_ text: LocalizedStringKey) -> some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .font(.footnote)
            .foregroundStyle(.orange)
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
                .stroke(Color.unreelAccent.opacity(0.18), lineWidth: 5)
            Circle()
                .trim(from: 0, to: max(0.02, min(progress, 1)))
                .stroke(Color.unreelAccent, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Image(systemName: "hourglass")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.unreelAccent)
        }
        .accessibilityHidden(true)
    }
}
