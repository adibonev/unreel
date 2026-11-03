import CommonCrypto
import Foundation
import Observation
import Security

// Phase 5: the optional 4-digit PIN, chosen by another person. Only a salted PBKDF2 hash is kept,
// with the wrong attempts: 5 wrong → PIN entry locked for 1 hour (then 5 attempts again), on trusted
// time (5b), so changing the device clock doesn't shorten it. Pure, so the rules are tested with
// injected clock readings; PINLock keeps it in the Keychain.
struct PINRecord: Codable, Equatable {
    enum Check: Equatable {
        case correct
        case wrong(attemptsLeft: Int)
        case locked(remaining: TimeInterval)
    }

    static let length = 4
    static let maxAttempts = 5
    static let lockout: TimeInterval = 60 * 60

    private(set) var salt: Data
    private(set) var hash: Data
    // Kept with the hash, so a later change of the default still checks older PINs.
    private(set) var rounds: UInt32
    private(set) var failures = 0
    private(set) var lock: TrustedCountdown?

    init(pin: String) {
        salt = Data((0..<16).map { _ in UInt8.random(in: .min ... .max) })
        rounds = 200_000
        hash = Self.derivedKey(pin, salt: salt, rounds: rounds)
    }

    // Nil when not locked.
    func lockRemaining(at reading: ClockReading) -> TimeInterval? {
        guard let remaining = lock?.remaining(at: reading), remaining > 0 else { return nil }
        return remaining
    }

    // Locked: the PIN isn't even checked.
    mutating func check(_ pin: String, at reading: ClockReading) -> Check {
        if let remaining = lockRemaining(at: reading) {
            lock?.checkpoint(at: reading)
            return .locked(remaining: remaining)
        }
        lock = nil
        if Self.derivedKey(pin, salt: salt, rounds: rounds) == hash {
            failures = 0
            return .correct
        }
        failures += 1
        guard failures >= Self.maxAttempts else {
            return .wrong(attemptsLeft: Self.maxAttempts - failures)
        }
        failures = 0
        lock = TrustedCountdown(duration: Self.lockout, at: reading)
        return .locked(remaining: Self.lockout)
    }

    private static func derivedKey(_ pin: String, salt: Data, rounds: UInt32) -> Data {
        var key = Data(count: 32)
        let keyLength = key.count
        let status = key.withUnsafeMutableBytes { keyBytes in
            salt.withUnsafeBytes { saltBytes in
                CCKeyDerivationPBKDF(
                    CCPBKDFAlgorithm(kCCPBKDF2), pin, pin.utf8.count,
                    saltBytes.bindMemory(to: UInt8.self).baseAddress, salt.count,
                    CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), rounds,
                    keyBytes.bindMemory(to: UInt8.self).baseAddress, keyLength
                )
            }
        }
        precondition(status == Int32(kCCSuccess), "PBKDF2 failed: \(status)")
        return key
    }
}

@MainActor
@Observable
final class PINLock {
    static let shared = PINLock()

    // In the App Group, which goes with the app.
    private static let installedKey = "installed"

    private(set) var record: PINRecord?

    var isSet: Bool { record != nil }

    // Created at launch (AppDelegate). A reinstall starts over with full onboarding (owner,
    // 2026-11-03), so a PIN and attempts the Keychain kept from an earlier install are deleted.
    private init() {
        if let defaults = Penalty.defaults, !defaults.bool(forKey: Self.installedKey) {
            let hadPIN = Keychain.read() != nil
            _ = Keychain.write(nil)
            defaults.set(true, forKey: Self.installedKey)
            HomeLog.write("pin: fresh install" + (hadPIN ? ", PIN and attempts left by an earlier install deleted" : ""))
        }
        record = Keychain.read()
    }

    // Free when there's no PIN yet (stricter); changing one asks for the old PIN first. The hash
    // takes a moment, so it's made off the main thread.
    func set(_ pin: String) async {
        let record = await Task.detached { PINRecord(pin: pin) }.value
        save(record)
        HomeLog.write("pin: set")
    }

    // Never correct without a PIN: then a less strict change takes 48 hours.
    func check(_ pin: String) async -> PINRecord.Check {
        guard let current = record else { return .wrong(attemptsLeft: 0) }
        let reading = TrustedClock.shared.reading
        let (result, checked) = await Task.detached {
            var checked = current
            let result = checked.check(pin, at: reading)
            return (result, checked)
        }.value
        save(checked)
        let line = switch result {
        case .correct: "correct"
        case .wrong(let attemptsLeft): "wrong, \(attemptsLeft) attempt(s) left"
        case .locked(let remaining): "locked for \(Int(remaining / 60)) more min"
        }
        HomeLog.write("pin: " + line)
        return result
    }

    func remove() {
        save(nil)
        HomeLog.write("pin: removed")
    }

    private func save(_ newRecord: PINRecord?) {
        record = newRecord
        let status = Keychain.write(newRecord)
        if status != errSecSuccess, !(newRecord == nil && status == errSecItemNotFound) {
            HomeLog.write("pin: Keychain error \(status)")
        }
    }

    // One generic password item, on this device only. The Keychain usually keeps it across a
    // reinstall, but nothing relies on that.
    private enum Keychain {
        private static var item: [String: Any] {
            [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: "com.adi.unreel.pin",
                kSecAttrAccount as String: "pin",
            ]
        }

        static func read() -> PINRecord? {
            var query = item
            query[kSecReturnData as String] = true
            query[kSecMatchLimit as String] = kSecMatchLimitOne
            var result: CFTypeRef?
            guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
            return try? JSONDecoder().decode(PINRecord.self, from: data)
        }

        static func write(_ record: PINRecord?) -> OSStatus {
            guard let record, let data = try? JSONEncoder().encode(record) else {
                return SecItemDelete(item as CFDictionary)
            }
            let status = SecItemUpdate(item as CFDictionary, [kSecValueData as String: data] as CFDictionary)
            guard status == errSecItemNotFound else { return status }
            var query = item
            query[kSecValueData as String] = data
            query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            return SecItemAdd(query as CFDictionary, nil)
        }
    }
}
