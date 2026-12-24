import Foundation
import CryptoKit

enum ParentalControl {
    private static let pinHashKey = "lumentv.parental.pinHash"
    private static let salt = "LumenTV.Parental.Salt.v1"

    static func hashPIN(_ pin: String) -> String {
        let data = Data("\(salt)::\(pin)".utf8)
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    static func hasPIN(defaults: UserDefaults = .standard) -> Bool {
        defaults.string(forKey: pinHashKey) != nil
    }

    static func setPIN(_ pin: String, defaults: UserDefaults = .standard) {
        defaults.set(hashPIN(pin), forKey: pinHashKey)
    }

    static func clearPIN(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: pinHashKey)
    }

    static func verify(pin: String, defaults: UserDefaults = .standard) -> Bool {
        guard let stored = defaults.string(forKey: pinHashKey) else { return true }
        return hashPIN(pin) == stored
    }
}
