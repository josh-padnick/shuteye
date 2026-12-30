/// Where the Mac's power is coming from.
public struct PowerStatus: Equatable, Sendable {
    public var isOnBattery: Bool
    /// Charge from 0 to 100, or nil when there's no battery or its charge can't be read.
    public var batteryPercent: Int?

    public init(isOnBattery: Bool, batteryPercent: Int?) {
        self.isOnBattery = isOnBattery
        self.batteryPercent = batteryPercent
    }

    public static let pluggedIn = PowerStatus(isOnBattery: false, batteryPercent: nil)
    /// Assumes the worst, so a battery that can't be read isn't run flat.
    public static let unknown = PowerStatus(isOnBattery: true, batteryPercent: nil)
}
