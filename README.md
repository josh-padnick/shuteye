<p align="center">
  <img src="Resources/AppIcon.png" width="160" alt="Shuteye app icon: a closed golden eye on a night sky">
</p>

<h1 align="center">Shuteye</h1>

Shuteye is a menu bar app that sets when your Mac sleeps. Use it to keep agents, builds and downloads running with the laptop closed, then go back to normal sleep when they're done.

Click the eye in the menu bar and choose a mode:

- **Normal Sleep:** your Mac sleeps when it's idle or when you close the lid, as it does without Shuteye.
- **Awake While Open:** your Mac keeps running while the lid is open, even when it's idle. Closing the lid puts it to sleep.
- **Awake Even When Closed:** your Mac keeps running whether the lid is open or closed. It works on battery and doesn't need an external display.

In both awake modes, the screen can still dim, lock or show a screen saver.

The eye changes to show which mode is on. Shuteye remembers your choice the next time it opens, and quitting it returns your Mac to normal sleep.

## Install

Requires macOS 14 or later and Xcode with Swift 6. Shuteye asks for no permissions and no password.

```sh
make install     # tests, builds, copies to /Applications and launches
```

| Command | What it does |
|---|---|
| `make test` | Runs the unit tests (Swift Testing) |
| `make lint` / `make format` | Checks or applies `swift format` with the project's `.swift-format` |
| `make app` | Builds and signs `build/Shuteye.app` (ad-hoc, or with `SIGNING_IDENTITY`) |
| `make run` | Builds and launches from `build/` |
| `make uninstall` | Quits Shuteye and removes it from `/Applications` |
| `make icon` | Regenerates the app icon in `Resources/` from `scripts/make-icon.swift` |

## Good to know

- **Low battery.** On battery, both awake modes pause at 10% and resume when you plug in. Settings offers 5%, 20% or never.
- **Locking.** Shuteye doesn't lock your Mac itself. When the lid is shut with no external display, it turns the screen off, and macOS then locks on the schedule in System Settings > Lock Screen. If that's set to five minutes, the Mac can be opened without a password for five minutes. Set it to **Immediately**, or press Control-Command-Q before you walk away. With an external display connected, Shuteye leaves the screens alone.
- **Heat.** A Mac working hard with its lid closed needs air. Don't put it in a bag in this mode.
- **Unplugging while closed puts the Mac to sleep.** If you disconnect a dock, display or charger while the lid is already shut, macOS can reset the lid setting and sleep in the same instant, before Shuteye can set it again. The Mac then stays asleep, apart from brief wakes, until you open the lid. To avoid this, open the lid before you unplug, then close it again.

## How it works

**Idle sleep** is held off with a standard power assertion, the same thing `caffeinate -i` uses. macOS drops it by itself if Shuteye crashes.

**The lid** has no public equivalent. Shuteye uses `kPMSetClamshellSleepState`, the switch macOS's own power daemon uses when an external display is connected. It's declared in the macOS SDK but undocumented, so a future macOS could change it; if macOS refuses it, the menu says so. Unlike `sudo pmset disablesleep 1`, it needs no administrator access and doesn't block other sleep: the Apple menu, a critically low battery and overheating still work.

macOS can reset that switch when it wakes or when displays or power change, so Shuteye sets it again on each of those events and every two seconds. That can't prevent a sleep that starts at the moment of the reset, which is what happens when you unplug with the lid closed. The switch outlives the app, so Shuteye records that it's on. If Shuteye crashes, its next launch turns it off again unless the mode still calls for it. Restarting the Mac also clears it.

## Project layout

```
Sources/ShuteyeCore/   Pure logic, unit tested: modes, the low battery rule and settings
Sources/Shuteye/       The app: sleep and lid control, battery and lid watchers, and the menu
Tests/                 Swift Testing suites for ShuteyeCore
Resources/             Info.plist and the app icon
scripts/               App bundling and icon generation
```

## Troubleshooting

To check whether the Mac really stayed awake, ask macOS for its own record. `Clamshell Sleep` means it slept because of the lid:

```sh
pmset -g log | grep -E "Entering|Wake from" | tail -20
```

Shuteye logs mode changes and each time the lid opens or closes. Its `causes sleep` value is only what macOS reported at that moment, so `false` doesn't prove the Mac stayed awake:

```sh
/usr/bin/log show --last 1h --predicate 'subsystem == "app.shuteye.Shuteye"'
```

- **The Mac won't sleep in Normal Sleep:** something else is keeping it awake. `pmset -g assertions` lists what.
- **The eye is missing from the menu bar:** the menu bar may be too full. Quit a few other menu bar apps, or hold ⌘ and drag icons to reorder them.

## License

[MIT](LICENSE)
