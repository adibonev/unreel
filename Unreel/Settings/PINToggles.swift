import Foundation
import Observation

// Phase 5: what the PIN guards. Each toggle lifts the filters.json rules marked with its name
// ("pinToggle") while it's on. Turning one off is stricter and always free; turning one on needs the
// PIN, or without it takes 48 hours (5b). Reels everywhere else have no toggle.
enum PINToggle: String, CaseIterable, Codable {
    // A reel someone sends in a DM plays in Instagram's player as that one reel; the suggested reels
    // after it stay hidden, so there's nothing to swipe to.
    case reelsInDMs
    // Off: no story tray, no profile highlights, and the story viewer is blocked (posting a story
    // still works).
    case stories

    static let onByDefault: Set<PINToggle> = [.stories]
}

@MainActor
@Observable
final class PINToggles {
    static let shared = PINToggles()

    // The toggles that are on, by name.
    private static let key = "pinTogglesOn"

    private(set) var on: Set<PINToggle>
    // The browser loads its filters again.
    @ObservationIgnored var onChange: (() -> Void)?

    private init() {
        on = UserDefaults.standard.stringArray(forKey: Self.key).map { Set($0.compactMap(PINToggle.init(rawValue:))) } ?? PINToggle.onByDefault
    }

    // The PIN (or the 48 hours) is checked before a toggle is turned on, by the screen that asks.
    func set(_ toggle: PINToggle, isOn: Bool) {
        guard on.contains(toggle) != isOn else { return }
        if isOn {
            on.insert(toggle)
        } else {
            on.remove(toggle)
        }
        UserDefaults.standard.set(on.map(\.rawValue).sorted(), forKey: Self.key)
        HomeLog.write("pin toggle: \(toggle.rawValue) \(isOn ? "on" : "off")")
        onChange?()
    }
}
