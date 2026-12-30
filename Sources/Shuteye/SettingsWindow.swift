import AppKit
import ServiceManagement
import ShuteyeCore
import SwiftUI

/// Shows the Settings window, creating it the first time.
@MainActor
final class SettingsWindowController {
    private let model: SettingsModel
    private var window: NSWindow?

    init(engine: ShuteyeEngine) {
        model = SettingsModel(engine: engine)
    }

    func show() {
        model.refresh()
        let window = window ?? makeWindow()
        self.window = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    /// Call when settings changed outside the window.
    func refresh() {
        if window?.isVisible == true {
            model.refresh()
        }
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(model: model)))
        window.title = "Shuteye Settings"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }
}

/// Presents the engine's settings to SwiftUI. The engine stays the only copy of them.
@MainActor
final class SettingsModel: ObservableObject {
    private let engine: ShuteyeEngine

    init(engine: ShuteyeEngine) {
        self.engine = engine
    }

    var launchesAtLogin: Bool { SMAppService.mainApp.status == .enabled }

    func refresh() {
        objectWillChange.send()
    }

    func binding<Value>(_ keyPath: WritableKeyPath<ShuteyeSettings, Value>) -> Binding<Value> {
        Binding(
            get: { self.engine.settings[keyPath: keyPath] },
            set: { value in
                self.engine.update { $0[keyPath: keyPath] = value }
                self.refresh()
            })
    }

    func setLaunchesAtLogin(_ enabled: Bool) {
        let service = SMAppService.mainApp
        do {
            if enabled {
                try service.register()
            } else {
                try service.unregister()
            }
        } catch {
            if service.status == .requiresApproval {
                SMAppService.openSystemSettingsLoginItems()
            } else {
                let alert = NSAlert()
                alert.messageText = "Couldn't change Launch at Login"
                alert.informativeText = error.localizedDescription
                alert.runModal()
            }
        }
        refresh()
    }
}

struct SettingsView: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Allow sleep when the battery reaches")
                    Picker("Allow sleep when the battery reaches", selection: model.binding(\.batteryFloor)) {
                        ForEach(BatteryFloor.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
            } footer: {
                Text("Pauses the awake modes until you plug in, so a closed Mac doesn't run its battery flat.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Section {
                Toggle("Launch at login", isOn: Binding(get: { model.launchesAtLogin }, set: { model.setLaunchesAtLogin($0) }))
                LabeledContent("Version \(version)") {
                    Link("View on GitHub", destination: URL(string: "https://github.com/josh-padnick/shut-eye")!)
                }
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .frame(width: 420)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "-"
    }
}
