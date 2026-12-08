import Foundation
import Testing
@testable import DisplayPanel

@MainActor
private struct FontSmoothingFixture {
    private let system = UUID().uuidString as CFString
    private let app = UUID().uuidString as CFString
    private let key = "AppleFontSmoothing" as CFString

    var settings: FontSmoothingSettings { FontSmoothingSettings(systemDomain: system, settingsDomain: app) }
    var value: Int? {
        (CFPreferencesCopyValue(key, system, kCFPreferencesCurrentUser, kCFPreferencesCurrentHost) as? NSNumber)?.intValue
    }

    func set(_ value: Int?, host: CFString = kCFPreferencesCurrentHost) {
        CFPreferencesSetValue(key, value.map { NSNumber(value: $0) }, system, kCFPreferencesCurrentUser, host)
        #expect(CFPreferencesSynchronize(system, kCFPreferencesCurrentUser, host))
    }

    func cleanUp() {
        _ = settings.restore()
        set(nil)
        set(nil, host: kCFPreferencesAnyHost)
    }
}

@MainActor
@Test func fontSmoothingFollowsSystemUntilUserChooses() {
    let fixture = FontSmoothingFixture()
    defer { fixture.cleanUp() }
    fixture.set(3)
    #expect(fixture.settings.reconcile(externalOnly: true))
    #expect(fixture.settings.enabled)
    #expect(fixture.settings.selection == nil)
    #expect(!fixture.settings.canRestore)
    #expect(fixture.value == 3)
}

@MainActor
@Test func fontSmoothingAppliesOnExternalOnlyStartupAndRestoresWhenInternalDisplayReturns() {
    let fixture = FontSmoothingFixture()
    defer { fixture.cleanUp() }
    fixture.set(3)

    #expect(fixture.settings.setEnabled(false, externalOnly: false))
    #expect(fixture.value == 3)
    let relaunched = fixture.settings
    #expect(relaunched.reconcile(externalOnly: true))
    #expect(fixture.value == 0)
    #expect(relaunched.reconcile(externalOnly: false))
    #expect(fixture.value == 3)
    #expect(relaunched.selection == false)
    #expect(relaunched.reconcile(externalOnly: true))
    #expect(fixture.value == 0)
    #expect(relaunched.restore())
    #expect(fixture.value == 3)
    #expect(relaunched.reconcile(externalOnly: true))
    #expect(fixture.value == 3)
    #expect(!relaunched.canRestore)
}

@MainActor
@Test func fontSmoothingRestoreRemovesAHostOverrideAndPreservesUnrelatedChanges() {
    let fixture = FontSmoothingFixture()
    defer { fixture.cleanUp() }
    fixture.set(0, host: kCFPreferencesAnyHost)
    #expect(!fixture.settings.enabled)
    #expect(fixture.settings.setEnabled(true, externalOnly: true))
    #expect(fixture.value == 1)
    #expect(fixture.settings.restore())
    #expect(fixture.value == nil)
    #expect(!fixture.settings.enabled)

    #expect(fixture.settings.setEnabled(true, externalOnly: true))
    fixture.set(2)
    #expect(fixture.settings.reconcile(externalOnly: false))
    #expect(fixture.value == 2)
}
