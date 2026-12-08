import CoreGraphics
import Foundation

@MainActor
struct FontSmoothingSettings {
    private let systemDomain: CFString
    private let settingsDomain: CFString
    private let fontKey = "AppleFontSmoothing"
    private let selectionKey = "QuietFacet.FontSmoothing.Enabled"
    private let recoveryKey = "QuietFacet.FontSmoothing.Recovery"

    init(systemDomain: CFString = kCFPreferencesAnyApplication,
         settingsDomain: CFString = "local.quietfacet.QuietFacet" as CFString) {
        self.systemDomain = systemDomain
        self.settingsDomain = settingsDomain
    }

    var selection: Bool? { read(selectionKey, in: settingsDomain) as? Bool }
    var canRestore: Bool { selection != nil || recovery != nil }
    var enabled: Bool { isEnabled(currentValue) }

    private var recovery: [String: Any]? { read(recoveryKey, in: settingsDomain) as? [String: Any] }
    private var currentValue: CFPropertyList? { read(fontKey, in: systemDomain) }

    static var hasOnlyExternalDisplays: Bool {
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(0, nil, &count) == .success, count > 0 else { return false }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetOnlineDisplayList(count, &displays, &count) == .success else { return false }
        let inUse = displays.prefix(Int(count)).filter {
            CGDisplayIsAsleep($0) == 0 && (CGDisplayIsActive($0) != 0 || CGDisplayIsInMirrorSet($0) != 0)
        }
        return !inUse.isEmpty && inUse.allSatisfy { CGDisplayIsBuiltin($0) == 0 }
    }

    func setEnabled(_ enabled: Bool, externalOnly: Bool) -> Bool {
        write(NSNumber(value: enabled), key: selectionKey, in: settingsDomain) && reconcile(externalOnly: externalOnly)
    }

    func restore() -> Bool {
        write(nil, key: selectionKey, in: settingsDomain) && restoreOverride()
    }

    func reconcile(externalOnly: Bool) -> Bool {
        guard externalOnly, let selection else { return restoreOverride() }
        guard CFPreferencesSynchronize(systemDomain, kCFPreferencesCurrentUser, kCFPreferencesCurrentHost) else { return false }
        let requested = NSNumber(value: selection ? 1 : 0)
        if let recovery {
            if let applied = recovery["applied"] as? NSNumber, applied == requested,
               currentValue as? NSNumber == requested {
                return true
            }
            guard restoreOverride() else { return false }
        }

        let previous = currentValue
        guard isEnabled(previous) != selection else { return true }
        var snapshot: [String: Any] = ["applied": requested]
        snapshot["original"] = previous
        guard write(snapshot as NSDictionary, key: recoveryKey, in: settingsDomain) else { return false }
        return write(requested, key: fontKey, in: systemDomain)
    }

    private func restoreOverride() -> Bool {
        guard let recovery else { return true }
        guard CFPreferencesSynchronize(systemDomain, kCFPreferencesCurrentUser, kCFPreferencesCurrentHost) else { return false }
        if let applied = recovery["applied"] as? NSNumber, currentValue as? NSNumber == applied {
            guard write(recovery["original"] as CFPropertyList?, key: fontKey, in: systemDomain) else { return false }
        }
        return write(nil, key: recoveryKey, in: settingsDomain)
    }

    private func isEnabled(_ value: CFPropertyList?) -> Bool {
        let effective = value ?? read(fontKey, in: systemDomain, host: kCFPreferencesAnyHost)
        return ((effective as? NSNumber)?.intValue ?? 1) > 0
    }

    private func read(_ key: String, in domain: CFString, host: CFString = kCFPreferencesCurrentHost) -> CFPropertyList? {
        CFPreferencesCopyValue(key as CFString, domain, kCFPreferencesCurrentUser, host)
    }

    private func write(_ value: CFPropertyList?, key: String, in domain: CFString) -> Bool {
        CFPreferencesSetValue(key as CFString, value, domain, kCFPreferencesCurrentUser, kCFPreferencesCurrentHost)
        guard CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesCurrentHost) else { return false }
        let actual = read(key, in: domain)
        if let value, let actual { return CFEqual(value, actual) }
        return value == nil && actual == nil
    }
}
