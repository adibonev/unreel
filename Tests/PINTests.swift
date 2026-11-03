import Foundation
import Testing
@testable import Unreel

// Phase 5: the PIN's salted hash and its lockout (5 wrong → locked for 1 hour), with an injected now.
struct PINTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func rightAndWrongPIN() {
        var record = PINRecord(pin: "1234")
        #expect(record.check("1234", now: now) == .correct)
        #expect(record.check("4321", now: now) == .wrong(attemptsLeft: 4))
        #expect(record.check("0000", now: now) == .wrong(attemptsLeft: 3))
        // The right PIN starts the count again.
        #expect(record.check("1234", now: now) == .correct)
        #expect(record.check("0000", now: now) == .wrong(attemptsLeft: 4))
    }

    @Test func lockoutAfterFiveWrong() {
        var record = PINRecord(pin: "1234")
        for attemptsLeft in [4, 3, 2, 1] {
            #expect(record.check("0000", now: now) == .wrong(attemptsLeft: attemptsLeft))
        }
        let until = now.addingTimeInterval(PINRecord.lockout)
        #expect(record.check("0000", now: now) == .locked(until: until))
        // While locked even the right PIN isn't checked.
        #expect(record.check("1234", now: until.addingTimeInterval(-1)) == .locked(until: until))
        // After the hour: 5 attempts again.
        #expect(record.check("0000", now: until) == .wrong(attemptsLeft: 4))
        #expect(record.check("1234", now: until) == .correct)
    }

    // Force-quitting doesn't reset it: the record (with its attempts) is what the Keychain keeps.
    @Test func lockoutSurvivesStorage() throws {
        var record = PINRecord(pin: "1234")
        for _ in 0..<PINRecord.maxAttempts {
            _ = record.check("0000", now: now)
        }
        var stored = try JSONDecoder().decode(PINRecord.self, from: JSONEncoder().encode(record))
        #expect(stored == record)
        #expect(stored.check("1234", now: now.addingTimeInterval(60)) == .locked(until: now.addingTimeInterval(PINRecord.lockout)))
    }

    @Test func saltedHash() {
        let first = PINRecord(pin: "1234")
        let second = PINRecord(pin: "1234")
        #expect(first.salt != second.salt)
        #expect(first.hash != second.hash)
    }
}
