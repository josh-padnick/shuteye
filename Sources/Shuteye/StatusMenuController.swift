import AppKit
import ShuteyeCore
import ShuteyeLid

/// The menu bar icon and its menu. The menu is rebuilt every time it opens.
@MainActor
final class StatusMenuController: NSObject, NSMenuDelegate {
    private let engine: ShuteyeEngine
    private let updates: UpdateChecker
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private let settingsWindow: SettingsWindowController
    /// The rows of the menu as last built, kept up to date while it's open.
    private var modeRows: [SleepMode: ModeMenuRow] = [:]
    private let problemSeparator = NSMenuItem.separator()
    private let problemNote = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let lockSeparator = NSMenuItem.separator()
    private let lockItem = NSMenuItem(title: "", action: #selector(openLockSettings), keyEquivalent: "")
    private lazy var lockRow = NoticeMenuRow(icon: NoticeMenuRow.warningIcon, detail: "Fix in Lock Screen settings…") { [weak self] in
        self?.menu.cancelTracking()
        self?.openLockSettings()
    }
    private lazy var lockMonitor = ScreenLockMonitor { [weak self] in self?.renderLockWarning() }

    private let updateSeparator = NSMenuItem.separator()
    private let updateItem = NSMenuItem(title: "", action: #selector(openUpdateInstructions), keyEquivalent: "")
    private lazy var updateRow = NoticeMenuRow(icon: NoticeMenuRow.updateIcon, detail: "See how to update…") { [weak self] in
        self?.menu.cancelTracking()
        self?.openUpdateInstructions()
    }

    init(engine: ShuteyeEngine, updates: UpdateChecker) {
        self.engine = engine
        self.updates = updates
        settingsWindow = SettingsWindowController(engine: engine, updates: updates)
        super.init()
        menu.delegate = self
        menu.autoenablesItems = false
        // The modes draw their own checkmark, so don't leave a gap for one.
        menu.showsStateColumn = false
        menu.minimumWidth = MenuMetrics.width
        problemNote.isEnabled = false
        lockItem.target = self
        lockItem.view = lockRow
        updateItem.target = self
        updateItem.view = updateRow
        statusItem.menu = menu
        engine.onChange = { [weak self] in self?.refresh() }
        updates.observe { [weak self] in self?.refresh() }
        renderIcon()
    }

    private func refresh() {
        renderIcon()
        for (mode, row) in modeRows {
            row.show(mode == engine.settings.mode)
        }
        renderProblem()
        renderLockWarning()
        renderUpdate()
        settingsWindow.refresh()
    }

    private func renderIcon() {
        guard let button = statusItem.button else { return }
        let mode = engine.settings.mode
        button.image = EyeIcon.image(for: effectiveMode)
        button.appearsDisabled = problem != nil
        button.toolTip = "Shuteye: \(problem ?? mode.title)"
    }

    private func renderProblem() {
        problemNote.title = problem ?? ""
        problemNote.isHidden = problem == nil
        problemSeparator.isHidden = problem == nil
    }

    /// A Mac that sleeps when shut has the same delay, but one that keeps running looks shut and
    /// safe for all of it, so this is where it's worth pointing out.
    private func renderLockWarning() {
        let warning = engine.settings.mode == .awakeWhenClosed ? lockMonitor.lock?.warning : nil
        if let warning {
            lockItem.title = warning
            lockRow.show(warning)
        }
        lockItem.isHidden = warning == nil
        lockSeparator.isHidden = warning == nil
    }

    private func renderUpdate() {
        let version = updates.available
        if let version {
            updateItem.title = "Version \(version) Is Available"
            updateRow.show(updateItem.title)
        }
        updateItem.isHidden = version == nil
        updateSeparator.isHidden = version == nil
    }

    /// What the Mac will actually do, which differs from the chosen mode if there's a problem.
    private var effectiveMode: SleepMode {
        if engine.isPaused {
            return .normal
        }
        if let hold = engine.lidHold, hold != .held {
            return .awakeWhileOpen
        }
        return engine.settings.mode
    }

    /// Why the chosen mode isn't fully in effect, if it isn't.
    private var problem: String? {
        if engine.isPaused {
            return engine.powerStatus.batteryPercent.map { "Paused: battery at \($0)%" } ?? "Paused: can't read the battery"
        }
        return switch engine.lidHold {
        case nil, .held: nil
        case .lowBattery: "Lid sleep is back on: low battery"
        case .tooHot: "Lid sleep is back on: Mac is too hot"
        case .otherUser: "Lid sleep is on: another user is active"
        case .failed: "Lid sleep is on: macOS refused"
        case .unavailable: "Lid sleep is on: helper isn't running"
        }
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        lockMonitor.refresh()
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

        menu.addItem(problemSeparator)
        menu.addItem(problemNote)
        renderProblem()

        menu.addItem(lockSeparator)
        menu.addItem(lockItem)
        renderLockWarning()

        menu.addItem(updateSeparator)
        menu.addItem(updateItem)
        renderUpdate()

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

    @objc private func openLockSettings() {
        ScreenLockMonitor.openSettings()
    }

    @objc private func openUpdateInstructions() {
        updates.openInstructions()
    }

    @objc private func showSettings() {
        settingsWindow.show()
    }
}
