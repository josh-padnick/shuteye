import AppKit
import ShuteyeCore

/// The menu bar icon and its menu. The menu is rebuilt every time it opens.
@MainActor
final class StatusMenuController: NSObject, NSMenuDelegate {
    private let engine: ShuteyeEngine
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private let settingsWindow: SettingsWindowController
    /// The rows of the menu as last built, kept up to date while it's open.
    private var modeRows: [SleepMode: ModeMenuRow] = [:]

    init(engine: ShuteyeEngine) {
        self.engine = engine
        settingsWindow = SettingsWindowController(engine: engine)
        super.init()
        menu.delegate = self
        menu.autoenablesItems = false
        // The modes draw their own checkmark, so don't leave a gap for one.
        menu.showsStateColumn = false
        menu.minimumWidth = MenuMetrics.width
        statusItem.menu = menu
        engine.onChange = { [weak self] in self?.refresh() }
        renderIcon()
    }

    private func refresh() {
        renderIcon()
        for (mode, row) in modeRows {
            row.show(mode == engine.settings.mode)
        }
        settingsWindow.refresh()
    }

    private func renderIcon() {
        guard let button = statusItem.button else { return }
        let mode = engine.settings.mode
        // Shows what the Mac will actually do, so a mode that isn't in effect looks shut.
        button.image = EyeIcon.image(for: engine.isPaused ? .normal : mode)
        button.appearsDisabled = problem != nil
        button.toolTip = "Shuteye: \(problem ?? mode.title)"
    }

    /// Why the chosen mode isn't fully in effect, if it isn't.
    private var problem: String? {
        if engine.isPaused {
            return engine.powerStatus.batteryPercent.map { "Paused: battery at \($0)%" } ?? "Paused: can't read the battery"
        }
        if engine.lidControlFailed {
            return "macOS refused to ignore the lid"
        }
        return nil
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        modeRows.removeAll()
        for mode in SleepMode.allCases {
            let row = ModeMenuRow(mode: mode, isSelected: mode == engine.settings.mode) { [weak self] in
                self?.engine.update { $0.mode = mode }
            }
            modeRows[mode] = row
            // The action is for choosing the row from the keyboard; the row handles clicks.
            let item = item(mode.title, #selector(selectMode))
            item.representedObject = mode
            item.view = row
            menu.addItem(item)
        }

        if let problem {
            menu.addItem(.separator())
            let note = NSMenuItem(title: problem, action: nil, keyEquivalent: "")
            note.isEnabled = false
            menu.addItem(note)
        }

        menu.addItem(.separator())
        menu.addItem(item("Settings…", #selector(showSettings), key: ","))
        menu.addItem(NSMenuItem(title: "Quit Shuteye", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    // MARK: Actions

    @objc private func selectMode(_ sender: NSMenuItem) {
        guard let mode = sender.representedObject as? SleepMode else { return }
        engine.update { $0.mode = mode }
    }

    @objc private func showSettings() {
        settingsWindow.show()
    }
}
