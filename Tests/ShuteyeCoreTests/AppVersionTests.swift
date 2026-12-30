import Foundation
import Testing

@testable import ShuteyeCore

@Suite struct AppVersionTests {
    @Test func comparesNumbersRatherThanText() throws {
        #expect(try #require(AppVersion("1.9.0")) < #require(AppVersion("1.10.0")))
        #expect(try #require(AppVersion("1.2")) < #require(AppVersion("1.2.1")))
        #expect(try #require(AppVersion("2")) > #require(AppVersion("1.99.99")))
        #expect(AppVersion("1.2") == AppVersion("1.2.0"))
    }

    @Test(arguments: ["", "1.", ".1", "1..2", "v1.2", "1.2-beta", "1.2.3.4.5", "1.-2", "1234567", "١.٢", "1.2\nClick here"])
    func rejectsAnythingElse(text: String) {
        #expect(AppVersion(text) == nil)
    }

    @Test func readsAnInfoPlist() throws {
        let data = try PropertyListSerialization.data(fromPropertyList: ["CFBundleShortVersionString": "1.4.2"], format: .xml, options: 0)
        #expect(AppVersion(infoPlist: data)?.description == "1.4.2")
        #expect(AppVersion(infoPlist: Data("<html>Not found</html>".utf8)) == nil)
        #expect(AppVersion(infoPlist: Data()) == nil)
    }
}
