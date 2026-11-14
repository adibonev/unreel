import SwiftUI

// D4.2, onboarding's one question (CLAUDE.md, owner 2026-11-10): the time spent in Instagram a day, one
// exact value per answer (no ranges), or "Not sure". The personal number is worked out from this answer
// only: the hours a day for a year, in whole days. Nothing else is computed from it.
enum DailyTime: String, CaseIterable, Identifiable {
    case halfHour
    case oneHour
    case twoHours
    case threeHours
    case fourHoursOrMore
    case notSure

    var id: Self { self }

    var hours: Double? {
        switch self {
        case .halfHour: 0.5
        case .oneHour: 1
        case .twoHours: 2
        case .threeHours: 3
        case .fourHoursOrMore: 4
        case .notSure: nil
        }
    }

    // Hours × 365 / 24, rounded to whole days (8, 15, 30, 46, 61); none for "Not sure".
    var daysPerYear: Int? {
        hours.map { Int(($0 * 365 / 24).rounded()) }
    }

    var label: Text {
        switch self {
        case .halfHour: Text("About 30 minutes")
        case .oneHour: Self.hoursText(1)
        case .twoHours: Self.hoursText(2)
        case .threeHours: Self.hoursText(3)
        case .fourHoursOrMore: Text("\(4) hours or more")
        case .notSure: Text("Not sure")
        }
    }

    // "%lld hours", with the String Catalog's plural forms.
    private static func hoursText(_ hours: Int) -> Text {
        Text("\(hours) hours")
    }
}
