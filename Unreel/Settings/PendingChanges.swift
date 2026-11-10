import Foundation
import Observation

// Phase 5b: a less strict change made without the PIN waits 48 hours (trusted time, see
// TrustedCountdown), shows its countdown and can be cancelled until then. It's made the next time
// Unreel is open after that: iOS gives an app no reliable time in the background for it.
enum LessStrictChange: Hashable, Codable {
    case turnOn(PINToggle)
    // Also the way out of a forgotten PIN: once it's removed, a new one can be set (free).
    case removePIN
    case stopProtection

    var logName: String {
        switch self {
        case .turnOn(let toggle): "\(toggle.rawValue) on"
        case .removePIN: "remove the PIN"
        case .stopProtection: "stop protection"
        }
    }
}

@MainActor
@Observable
final class PendingChanges {
    struct Pending: Codable, Identifiable {
        let change: LessStrictChange
        var countdown: TrustedCountdown

        var id: LessStrictChange { change }
    }

    // Shown over Instagram on open.
    enum Notice {
        // On every open while a stop waits.
        case stillStop
        // A stop's 48 hours ended: how to remove the automation.
        case stopped
    }

    static let shared = PendingChanges()
    static let delay: TimeInterval = 48 * 60 * 60

    private static let key = "pendingChanges"

    private(set) var all: [Pending]
    var notice: Notice?

    private init() {
        all = UserDefaults.standard.data(forKey: Self.key).flatMap { try? JSONDecoder().decode([Pending].self, from: $0) } ?? []
        // A change whose time ends while Unreel is open.
        Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.update()
            }
        }
    }

    func isPending(_ change: LessStrictChange) -> Bool {
        all.contains { $0.change == change }
    }

    func remaining(_ change: LessStrictChange) -> TimeInterval? {
        all.first { $0.change == change }?.countdown.remaining(at: TrustedClock.shared.reading)
    }

    func start(_ change: LessStrictChange) {
        guard !isPending(change) else { return }
        all.append(Pending(change: change, countdown: TrustedCountdown(duration: Self.delay, at: TrustedClock.shared.reading)))
        save()
        HomeLog.write("pending: \(change.logName) in 48 h")
    }

    func cancel(_ change: LessStrictChange) {
        guard isPending(change) else { return }
        all.removeAll { $0.change == change }
        save()
        HomeLog.write("pending: \(change.logName) cancelled")
    }

    // With the PIN (a waiting copy of it goes), or once its 48 hours are over.
    func apply(_ change: LessStrictChange) {
        if isPending(change) {
            all.removeAll { $0.change == change }
            save()
        }
        switch change {
        case .turnOn(let toggle): PINToggles.shared.set(toggle, isOn: true)
        case .removePIN: PINLock.shared.remove()
        case .stopProtection: Protection.shared.stop()
        }
    }

    // On every open: the changes whose time is over are made; a stop that's still waiting asks again.
    func appDidOpen() {
        update()
        if isPending(.stopProtection) {
            notice = .stillStop
        }
    }

    // Also once the server's time is known and every minute while open.
    func update() {
        guard !all.isEmpty else { return }
        let reading = TrustedClock.shared.reading
        for index in all.indices {
            all[index].countdown.checkpoint(at: reading)
        }
        save()
        for pending in all where pending.countdown.remaining(at: reading) == 0 {
            HomeLog.write("pending: \(pending.change.logName) after 48 h")
            apply(pending.change)
            if pending.change == .stopProtection {
                notice = .stopped
            }
        }
    }

    #if DEBUG
    // Screenshot tests only (Tests/ScreenSnapshotTests.swift). Debug builds only: TestFlight archives
    // Release, so testers never get it. Waiting changes at any point of their 48 hours (each with a real
    // TrustedCountdown), in memory; nil puts the real list back and saves it, in case the minute's
    // update saved the test's list meanwhile.
    @ObservationIgnored private var beforeSnapshot: [Pending]?

    func setForSnapshots(_ pending: [Pending]?) {
        if let pending {
            if beforeSnapshot == nil {
                beforeSnapshot = all
            }
            all = pending
        } else if let beforeSnapshot {
            all = beforeSnapshot
            self.beforeSnapshot = nil
            save()
        }
    }
    #endif

    // Debug tool (until Phase 7): Reset onboarding starts over like a fresh install.
    func cancelAll() {
        guard !all.isEmpty else { return }
        HomeLog.write("pending: \(all.count) change(s) cancelled (reset onboarding)")
        all = []
        save()
    }

    private func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(all), forKey: Self.key)
    }
}
