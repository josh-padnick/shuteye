import Testing

@testable import ShuteyeCore

@Suite struct SleepPolicyTests {
    private func hold(_ mode: SleepMode, floor: BatteryFloor = .ten, _ power: PowerStatus = .pluggedIn) -> SleepHold {
        SleepPolicy.hold(settings: ShuteyeSettings(mode: mode, batteryFloor: floor), power: power)
    }

    @Test func eachModeHoldsOffOnlyItsOwnKindsOfSleep() {
        #expect(hold(.normal) == .none)
        #expect(hold(.awakeWhileOpen) == SleepHold(idle: true, lid: false))
        #expect(hold(.awakeWhenClosed) == SleepHold(idle: true, lid: true))
    }

    @Test func staysAwakeOnBatteryAboveTheFloor() {
        #expect(hold(.awakeWhenClosed, PowerStatus(isOnBattery: true, batteryPercent: 11)) == SleepHold(idle: true, lid: true))
    }

    @Test(arguments: [SleepMode.awakeWhileOpen, .awakeWhenClosed])
    func letsTheMacSleepAtTheFloor(mode: SleepMode) {
        #expect(hold(mode, PowerStatus(isOnBattery: true, batteryPercent: 10)) == .none)
        #expect(hold(mode, PowerStatus(isOnBattery: true, batteryPercent: 3)) == .none)
    }

    @Test func chargingResumesALowBattery() {
        #expect(hold(.awakeWhenClosed, PowerStatus(isOnBattery: false, batteryPercent: 3)) == SleepHold(idle: true, lid: true))
    }

    @Test func neverIgnoresTheBattery() {
        #expect(
            hold(.awakeWhenClosed, floor: .never, PowerStatus(isOnBattery: true, batteryPercent: 0)) == SleepHold(idle: true, lid: true))
    }

    @Test func anUnreadableBatteryPausesUnlessTheFloorIsNever() {
        #expect(hold(.awakeWhenClosed, .unknown) == .none)
        #expect(hold(.awakeWhenClosed, floor: .never, .unknown) == SleepHold(idle: true, lid: true))
    }

    @Test func aMacWithoutABatteryStaysAwake() {
        #expect(hold(.awakeWhileOpen, .pluggedIn) == SleepHold(idle: true, lid: false))
    }

    @Test func normalSleepIsNeverReportedAsPaused() {
        let settings = ShuteyeSettings(mode: .normal, batteryFloor: .twenty)
        #expect(!SleepPolicy.isPaused(settings: settings, power: PowerStatus(isOnBattery: true, batteryPercent: 5)))
    }
}
