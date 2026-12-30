import AppKit
import ShuteyeCore
import os

/// Compares this copy's version with the one on GitHub's main branch, which is what someone who
/// builds Shuteye from source would get by updating. It only says so; it never installs anything.
@MainActor
final class UpdateChecker {
    enum Status: Equatable {
        case notChecked, checking, upToDate, failed
        case available(AppVersion)
    }

    private static let log = Logger(subsystem: "app.shuteye.Shuteye", category: "updates")
    private static let source = URL(string: "https://raw.githubusercontent.com/josh-padnick/shuteye/main/Resources/Info.plist")!
    private static let instructions = URL(string: "https://github.com/josh-padnick/shuteye#updating")!
    private static let interval: TimeInterval = 24 * 60 * 60

    /// This copy's version. Nil when it's run outside its app bundle.
    static let current = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String).flatMap(AppVersion.init)

    private(set) var status = Status.notChecked {
        didSet {
            if status != oldValue {
                observers.forEach { $0() }
            }
        }
    }
    private var observers: [() -> Void] = []
    private var timer: Timer?
    private let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 30
        configuration.httpCookieStorage = nil
        return URLSession(configuration: configuration)
    }()

    var available: AppVersion? {
        if case .available(let version) = status { version } else { nil }
    }

    func observe(_ observer: @escaping () -> Void) {
        observers.append(observer)
    }

    /// Checks now and then daily, or stops.
    func setAutomatic(_ isAutomatic: Bool) {
        timer?.invalidate()
        timer = nil
        guard isAutomatic else { return }
        let timer = Timer.scheduledTimer(withTimeInterval: Self.interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
        timer.tolerance = Self.interval / 24
        self.timer = timer
        check()
    }

    func check() {
        guard status != .checking else { return }
        // An update that's already known stays on show if this check fails, such as when offline.
        let known = available
        status = .checking
        Task {
            do {
                status = try await Self.compare(with: latest())
            } catch {
                Self.log.notice("couldn't check for updates: \(error.localizedDescription, privacy: .public)")
                status = known.map(Status.available) ?? .failed
            }
        }
    }

    func openInstructions() {
        NSWorkspace.shared.open(Self.instructions)
    }

    private func latest() async throws -> AppVersion {
        let (data, response) = try await session.data(from: Self.source)
        guard (response as? HTTPURLResponse)?.statusCode == 200, let version = AppVersion(infoPlist: data) else {
            throw URLError(.badServerResponse)
        }
        return version
    }

    private static func compare(with latest: AppVersion) -> Status {
        guard let current else { return .failed }
        log.notice("this is \(current, privacy: .public), the latest is \(latest, privacy: .public)")
        return latest > current ? .available(latest) : .upToDate
    }
}
