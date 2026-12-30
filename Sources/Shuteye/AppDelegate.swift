import AppKit
import ShuteyeCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var engine: ShuteyeEngine?
    private var statusMenu: StatusMenuController?
    private var signalSources: [DispatchSourceSignal] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = Self.makeMainMenu()
        quitOnSignals()
        let engine = ShuteyeEngine(store: SettingsStore())
        let updates = UpdateChecker()
        statusMenu = StatusMenuController(engine: engine, updates: updates)
        engine.start()
        updates.setAutomatic(engine.settings.checksForUpdates)
        self.engine = engine
    }

    func applicationWillTerminate(_ notification: Notification) {
        engine?.stop()
    }

    /// Quits normally when killed from a terminal, so the lid goes back to working as usual.
    private func quitOnSignals() {
        for number in [SIGTERM, SIGINT, SIGHUP] {
            signal(number, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
            source.setEventHandler {
                MainActor.assumeIsolated { NSApp.terminate(nil) }
            }
            source.resume()
            signalSources.append(source)
        }
    }

    /// A menu bar app never shows its main menu, but the menu still supplies the standard
    /// keyboard shortcuts while the Settings window is in front.
    private static func makeMainMenu() -> NSMenu {
        let shortcuts = NSMenu()
        shortcuts.addItem(NSMenuItem(title: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))
        shortcuts.addItem(NSMenuItem(title: "Quit Shuteye", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        let item = NSMenuItem()
        item.submenu = shortcuts
        let main = NSMenu()
        main.addItem(item)
        return main
    }
}
