import Testing

@testable import ShuteyeCore

@Suite struct ScreenLockTests {
    private let prefix = "2026-12-30 00:24:20.090 sysadminctl[26682:24830550] "

    @Test func readsEveryStatusMacOSPrints() {
        #expect(ScreenLock(status: prefix + "screenLock delay is 300 seconds\n") == .after(seconds: 300))
        #expect(ScreenLock(status: prefix + "screenLock delay is immediate\n") == .immediate)
        #expect(ScreenLock(status: prefix + "screenLock is off\n") == .never)
        #expect(ScreenLock(status: prefix + "screenLock delay is 0 seconds\n") == .immediate)
    }

    @Test func saysNothingAboutAnUnfamiliarStatus() {
        #expect(ScreenLock(status: "") == nil)
        #expect(ScreenLock(status: prefix + "Unknown state for screenLock (3)\n") == nil)
    }

    @Test func warnsOnlyWhenTheMacStaysOpenLongEnoughToMatter() {
        #expect(ScreenLock.immediate.warning == nil)
        #expect(ScreenLock.after(seconds: 5).warning == nil)
        #expect(ScreenLock.never.warning == "Opens Without a Password")
    }

    @Test(arguments: [(30, "30 Seconds"), (60, "1 Minute"), (300, "5 Minutes"), (3600, "1 Hour"), (28800, "8 Hours")])
    func describesTheDelay(seconds: Int, text: String) {
        #expect(ScreenLock.after(seconds: seconds).warning == "Unlocked for \(text) Once Shut")
    }
}
