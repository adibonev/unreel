import Foundation
import Testing
@testable import Unreel

// Phase 5: the PIN's salted hash and its lockout (5 wrong → locked for 1 hour), with injected clock
// readings (uptime, server time): the device clock isn't an input, so changing it can't shorten the lock.
struct PINTests {
    private let start = ClockReading(uptime: 1_000, server: nil)

    private func later(_ seconds: TimeInterval) -> ClockReading {
        ClockReading(uptime: start.uptime + seconds, server: nil)
    }

    @Test func rightAndWrongPIN() {
        var record = PINRecord(pin: "1234")
        #expect(record.check("1234", at: start) == .correct)
        #expect(record.check("4321", at: start) == .wrong(attemptsLeft: 4))
        #expect(record.check("0000", at: start) == .wrong(attemptsLeft: 3))
        // The right PIN starts the count again.
        #expect(record.check("1234", at: start) == .correct)
        #expect(record.check("0000", at: start) == .wrong(attemptsLeft: 4))
    }

    @Test func lockoutAfterFiveWrong() {
        var record = PINRecord(pin: "1234")
        for attemptsLeft in [4, 3, 2, 1] {
            #expect(record.check("0000", at: start) == .wrong(attemptsLeft: attemptsLeft))
        }
        #expect(record.check("0000", at: start) == .locked(remaining: PINRecord.lockout))
        // While locked even the right PIN isn't checked.
        #expect(record.check("1234", at: later(PINRecord.lockout - 1)) == .locked(remaining: 1))
        #expect(record.lockRemaining(at: later(PINRecord.lockout - 1)) == 1)
        // After the hour: 5 attempts again.
        #expect(record.lockRemaining(at: later(PINRecord.lockout)) == nil)
        #expect(record.check("0000", at: later(PINRecord.lockout)) == .wrong(attemptsLeft: 4))
        #expect(record.check("1234", at: later(PINRecord.lockout)) == .correct)
    }

    // Force-quitting doesn't reset it: the record (with its attempts and lock) is what the Keychain keeps.
    @Test func lockoutSurvivesStorage() throws {
        var record = PINRecord(pin: "1234")
        for _ in 0..<PINRecord.maxAttempts {
            _ = record.check("0000", at: start)
        }
        var stored = try JSONDecoder().decode(PINRecord.self, from: JSONEncoder().encode(record))
        #expect(stored == record)
        #expect(stored.check("1234", at: later(60)) == .locked(remaining: PINRecord.lockout - 60))
    }

    @Test func saltedHash() {
        let first = PINRecord(pin: "1234")
        let second = PINRecord(pin: "1234")
        #expect(first.salt != second.salt)
        #expect(first.hash != second.hash)
    }
}
