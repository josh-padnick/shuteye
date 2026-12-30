import Foundation

/// A version such as 1.10.2, compared number by number.
public struct AppVersion: Comparable, Sendable, CustomStringConvertible {
    private let numbers: [Int]

    /// Nil for anything but one to four short numbers, so text from the internet can't end up in
    /// the menu.
    public init?(_ text: String) {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...4).contains(parts.count) else { return nil }
        var numbers: [Int] = []
        for part in parts {
            guard (1...6).contains(part.count), part.allSatisfy({ $0.isASCII && $0.isNumber }), let number = Int(part) else { return nil }
            numbers.append(number)
        }
        self.numbers = numbers
    }

    /// Reads the version from an app's Info.plist.
    public init?(infoPlist data: Data) {
        guard let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
            let text = plist["CFBundleShortVersionString"] as? String
        else { return nil }
        self.init(text)
    }

    public var description: String { numbers.map(String.init).joined(separator: ".") }

    public static func < (left: Self, right: Self) -> Bool {
        left.padded.lexicographicallyPrecedes(right.padded)
    }

    public static func == (left: Self, right: Self) -> Bool {
        left.padded == right.padded
    }

    /// 1.2 and 1.2.0 are the same version.
    private var padded: [Int] { numbers + Array(repeating: 0, count: 4 - numbers.count) }
}
