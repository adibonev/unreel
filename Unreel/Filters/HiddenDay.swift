import Foundation

// One local day of "Hidden today": the Reels and suggested posts hidden in Home's feed, each post id
// counted once (a reload or a re-render sends it again).
struct HiddenDay: Codable, Equatable {
    enum Kind: String, Codable {
        case reel
        case suggested
    }

    // The local date, e.g. "2026-11-09".
    var day: String
    var reels = 0
    var suggested = 0
    var ids: Set<String> = []

    static func key(for date: Date, calendar: Calendar) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", components.year ?? 0, components.month ?? 0, components.day ?? 0)
    }

    // A new day starts at 0. False for a post already counted today.
    mutating func record(_ kind: Kind, id: String, today: String) -> Bool {
        if day != today {
            self = HiddenDay(day: today)
        }
        guard ids.insert(id).inserted else { return false }
        switch kind {
        case .reel: reels += 1
        case .suggested: suggested += 1
        }
        return true
    }
}
