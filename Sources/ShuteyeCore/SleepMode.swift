/// What the Mac should do when it's idle and when its lid closes.
public enum SleepMode: String, CaseIterable, Sendable {
    /// macOS decides, as if Shuteye weren't running.
    case normal
    /// Never sleeps from being idle. Closing the lid still sleeps.
    case awakeWhileOpen
    /// Never sleeps from being idle or from closing the lid.
    case awakeWhenClosed

    public var title: String {
        switch self {
        case .normal: "Normal Sleep"
        case .awakeWhileOpen: "Awake While Open"
        case .awakeWhenClosed: "Awake Even When Closed"
        }
    }

    public var detail: String {
        switch self {
        case .normal: "Sleeps when idle or closed"
        case .awakeWhileOpen: "Screen can dim; closing the lid sleeps"
        case .awakeWhenClosed: "Keeps running with the lid shut"
        }
    }
}
