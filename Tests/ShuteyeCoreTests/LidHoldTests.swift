import Foundation
import Testing

@testable import ShuteyeCore

@Suite struct LidLeaseTests {
    private let app = UUID()

    @Test func startsInactive() {
        #expect(!LidLease().isActive(at: 0))
    }

    @Test func runsOutUnlessRenewed() {
        var lease = LidLease()
        lease.renew(by: app, sleepsIfShut: true, at: 100)
        #expect(lease.isActive(at: 100 + LidLease.duration - 1))
        #expect(!lease.isActive(at: 100 + LidLease.duration))
        lease.renew(by: app, sleepsIfShut: true, at: 120)
        #expect(lease.isActive(at: 100 + LidLease.duration))
    }

    @Test func outlastsItsHolderOnlyLongEnoughForAHandoff() {
        var lease = LidLease()
        lease.renew(by: app, sleepsIfShut: true, at: 0)
        lease.end(by: app, at: 1)
        #expect(lease.isActive(at: LidLease.handoff))
        #expect(!lease.isActive(at: 1 + LidLease.handoff))
        // Still known, so the helper can tell whether to put a shut Mac to sleep.
        #expect(lease.sleepsIfShut)
    }

    @Test func endingNeverExtendsALease() {
        var lease = LidLease()
        lease.renew(by: app, sleepsIfShut: true, at: 0)
        lease.end(by: app, at: LidLease.duration - 1)
        #expect(!lease.isActive(at: LidLease.duration))
        lease.end(by: UUID(), at: 100)
        #expect(!lease.isActive(at: 100))
    }

    @Test func oneClientEndingDoesNotEndAnothers() {
        var lease = LidLease()
        let other = UUID()
        lease.renew(by: app, sleepsIfShut: true, at: 0)
        lease.renew(by: other, sleepsIfShut: true, at: 0)
        lease.end(by: other, at: 1)
        #expect(lease.isActive(at: LidLease.duration - 1))
    }

    @Test func anAdoptedHoldLastsOnlyForTheHandoff() {
        var lease = LidLease()
        lease.adopt(at: 0)
        #expect(lease.isActive(at: LidLease.handoff - 1))
        #expect(!lease.isActive(at: LidLease.handoff))
        // Nothing is known about it, so a docked Mac isn't put to sleep.
        #expect(!lease.sleepsIfShut)
    }

    @Test func ignoresMoreClientsThanItNeeds() {
        var lease = LidLease()
        for _ in 0..<LidLease.maximumClients {
            lease.renew(by: UUID(), sleepsIfShut: false, at: 0)
        }
        lease.renew(by: app, sleepsIfShut: true, at: 1)
        #expect(!lease.sleepsIfShut)
        // Expired clients make room.
        lease.renew(by: app, sleepsIfShut: true, at: LidLease.duration)
        #expect(lease.sleepsIfShut)
    }
}

@Suite struct LidSafetyTests {
    private func refusal(_ power: PowerStatus, isTooHot: Bool = false, isOwnerPresent: Bool = true) -> LidHold? {
        LidSafety.refusal(power: power, isTooHot: isTooHot, isOwnerPresent: isOwnerPresent)
    }

    @Test func allowsAHealthyMac() {
        #expect(refusal(.pluggedIn) == nil)
        #expect(refusal(PowerStatus(isOnBattery: true, batteryPercent: 6)) == nil)
        #expect(refusal(PowerStatus(isOnBattery: false, batteryPercent: 1)) == nil)
    }

    @Test func refusesALowOrUnreadableBattery() {
        #expect(refusal(PowerStatus(isOnBattery: true, batteryPercent: 5)) == .lowBattery)
        #expect(refusal(.unknown) == .lowBattery)
    }

    @Test func refusesHeatEvenWhenPluggedIn() {
        #expect(refusal(.pluggedIn, isTooHot: true) == .tooHot)
    }

    @Test func refusesWhileSomeoneElseIsUsingTheMac() {
        #expect(refusal(.pluggedIn, isOwnerPresent: false) == .otherUser)
    }
}
