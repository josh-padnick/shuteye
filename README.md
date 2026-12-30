# Shuteye

**Shut the lid. You decide whether your Mac gets any.** Shuteye is a menu bar eye that sets when your Mac sleeps, so agents, builds and downloads can keep running with the laptop closed, and closing it can go back to meaning sleep when they're done.

| | Mode | When idle | When you close the lid |
|---|---|---|---|
| Shut eye | **Normal Sleep** | Sleeps | Sleeps |
| Open eye | **Awake While Open** | Stays awake; the screen can still dim, lock or show a screen saver | Sleeps |
| Filled eye | **Awake Even When Closed** | Stays awake; the screen can still dim, lock or show a screen saver | Stays awake, on battery too, with no external display needed |

The eye in the menu bar shows the current mode. Your choice is remembered the next time Shuteye opens, and quitting Shuteye hands sleep back to macOS.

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
| `make icon` | Regenerates `Resources/AppIcon.icns` from `scripts/make-icon.swift` |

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
