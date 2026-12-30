import Foundation
import Testing

@testable import ShuteyeCore

@Suite struct LidLeaseTests {
    private let app = UUID()

    @Test func startsInactiveAndSafe() {
        let lease = LidLease()
        #expect(!lease.isActive(at: 0))
        #expect(lease.sleepsIfShut)
    }

    @Test func runsOutUnlessRenewed() {
        var lease = LidLease()
        lease.renew(by: app, sleepsIfShut: true, at: 100)
        #expect(lease.isActive(at: 100 + LidLease.duration - 1))
        #expect(!lease.isActive(at: 100 + LidLease.duration))
        lease.renew(by: app, sleepsIfShut: true, at: 120)
        #expect(lease.isActive(at: 100 + LidLease.duration))
    }

    @Test func endsWhenItsHolderGoesAway() {
        var lease = LidLease()
        lease.renew(by: app, sleepsIfShut: false, at: 0)
        lease.end(by: app)
        #expect(!lease.isActive(at: 1))
        // Still known, so the helper can tell whether to put a shut Mac to sleep.
        #expect(!lease.sleepsIfShut)
    }

    @Test func aRestartedAppKeepsItsNewLeaseWhenTheOldOneEnds() {
        var lease = LidLease()
        let restarted = UUID()
        lease.renew(by: app, sleepsIfShut: true, at: 0)
        lease.renew(by: restarted, sleepsIfShut: true, at: 1)
        lease.end(by: app)
        #expect(lease.isActive(at: 2))
    }
}

@Suite struct LidSafetyTests {
    @Test func allowsAHealthyMac() {
        #expect(LidSafety.refusal(power: .pluggedIn, isTooHot: false) == nil)
        #expect(LidSafety.refusal(power: PowerStatus(isOnBattery: true, batteryPercent: 6), isTooHot: false) == nil)
        #expect(LidSafety.refusal(power: PowerStatus(isOnBattery: false, batteryPercent: 1), isTooHot: false) == nil)
    }

    @Test func refusesALowOrUnreadableBattery() {
        #expect(LidSafety.refusal(power: PowerStatus(isOnBattery: true, batteryPercent: 5), isTooHot: false) == .lowBattery)
        #expect(LidSafety.refusal(power: .unknown, isTooHot: false) == .lowBattery)
    }

    @Test func refusesHeatEvenWhenPluggedIn() {
        #expect(LidSafety.refusal(power: .pluggedIn, isTooHot: true) == .tooHot)
    }
}
