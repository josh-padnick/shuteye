/// How soon macOS asks for a password once the display is off.
public enum ScreenLock: Equatable, Sendable {
    case immediate
    case after(seconds: Int)
    case never

    /// Reads what `sysadminctl -screenLock status` prints. Nil if it's anything unfamiliar, since
    /// a wrong warning would be worse than none.
    public init?(status: String) {
        if status.contains("screenLock delay is immediate") {
            self = .immediate
        } else if status.contains("screenLock is off") {
            self = .never
        } else if let match = status.firstMatch(of: /screenLock delay is (\d+) seconds/), let seconds = Int(match.1) {
            self = seconds == 0 ? .immediate : .after(seconds: seconds)
        } else {
            return nil
        }
    }

    /// What to tell someone about to leave their Mac running shut, or nil if it locks soon enough.
    /// Five seconds, the shortest delay macOS offers, is over before anyone could open the lid.
    public var warning: String? {
        switch self {
        case .immediate: nil
        case .never: "Opens Without a Password"
        case .after(let seconds) where seconds <= 5: nil
        case .after(let seconds): "Unlocked for \(Self.describe(seconds)) Once Shut"
        }
    }

    private static func describe(_ seconds: Int) -> String {
        let (count, unit) =
            switch seconds {
            case ..<60: (seconds, "Second")
            case ..<3600: (seconds / 60, "Minute")
            default: (seconds / 3600, "Hour")
            }
        return "\(count) \(unit)\(count == 1 ? "" : "s")"
    }
}
