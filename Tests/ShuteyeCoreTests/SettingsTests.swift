import Foundation
import Testing

@testable import ShuteyeCore

@Suite struct SettingsTests {
    private func freshDefaults() -> UserDefaults {
        let name = "ShuteyeTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func missingValuesFallBackToDefaults() {
        let store = SettingsStore(defaults: freshDefaults())
        #expect(store.load() == .defaults)
        #expect(!store.holdsLid)
    }

    @Test func theDefaultLeavesTheMacAlone() {
        #expect(ShuteyeSettings.defaults.mode == .normal)
    }

    @Test func roundTripsEverySetting() {
        let store = SettingsStore(defaults: freshDefaults())
        for mode in SleepMode.allCases {
            for floor in BatteryFloor.allCases {
                let settings = ShuteyeSettings(mode: mode, batteryFloor: floor)
                store.save(settings)
                #expect(store.load() == settings)
            }
        }
        store.holdsLid = true
        #expect(store.holdsLid)
    }

    @Test func corruptValuesFallBackToDefaults() {
        let defaults = freshDefaults()
        defaults.set("bogus", forKey: "mode")
        defaults.set(7, forKey: "batteryFloor")
        #expect(SettingsStore(defaults: defaults).load() == .defaults)
    }
}
