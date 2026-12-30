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

Requires macOS 14 or later and Xcode with Swift 6.

```sh
make install     # tests, builds, copies to /Applications and launches
```

The first install asks for an administrator password, to add the small helper that **Awake Even When Closed** needs. Later installs ask again only if the helper changed.

| Command | What it does |
|---|---|
| `make test` | Runs the unit tests (Swift Testing) |
| `make lint` / `make format` | Checks or applies `swift format` with the project's `.swift-format` |
| `make app` | Builds and signs the app and helper in `build/` (ad-hoc, or with `SIGNING_IDENTITY`) |
| `make run` | Builds and launches from `build/` |
| `make uninstall` | Quits Shuteye, then removes it and its helper |
| `make icon` | Regenerates the app icon in `Resources/` from `scripts/make-icon.swift` |

## Updating

Shuteye checks once a day whether there's a newer version, and says so in its menu. You can also check from Settings, or turn the daily check off there. To update, run this in your copy of this repository:

```sh
git pull
make install
```

Shuteye doesn't install updates itself. The check downloads [`Info.plist`](Resources/Info.plist) from GitHub to read the version number. It's Shuteye's only network connection, and it sends nothing about you or your Mac beyond what any web request does.

## Good to know

- **Low battery.** On battery, both awake modes pause at 10% and resume when you plug in. Settings offers 5% or 20% instead.
- **Locking.** Shuteye doesn't lock your Mac itself. When the lid is shut with no external display, it turns the screen off, and macOS then locks on the schedule in System Settings > Lock Screen. If that's set to five minutes, the Mac can be opened without a password for five minutes. While Awake Even When Closed is on, the menu warns you about any delay over five seconds. Click the warning and set the delay to **Immediately**, or press Control-Command-Q before you walk away. With an external display connected, including AirPlay and Sidecar, Shuteye leaves the screens on, so lock the Mac yourself.
- **Heat.** A Mac working hard with its lid closed needs air. Don't put it in a bag in this mode. Shuteye lets the Mac sleep if macOS reports a critical temperature, but that's a last resort.
- **Sleep in the Apple menu** does nothing while Awake Even When Closed is on. Switch to another mode first.

## How it works

**Idle sleep** is held off with a standard power assertion, the same thing `caffeinate -i` uses. macOS drops it by itself if Shuteye crashes.

**The lid** has no public equivalent. In Awake Even When Closed, Shuteye turns on `pmset disablesleep`, which is the only setting that survives unplugging a charger or dock while the lid is shut. It needs root, blocks every kind of sleep, and stays on until something turns it off, so a separate helper looks after it:

- **It can only do one thing.** The helper accepts a single request, "keep this Mac awake for a little longer", and only from programs run by the account that installed it, while that account is the one using the Mac. The request carries one yes or no: whether a shut Mac should sleep afterwards. There are no commands or paths to pass.
- **It turns itself off.** Each request lasts 30 seconds, and Shuteye repeats it every two. If Shuteye quits or crashes, the helper turns sleep back on within 15 seconds, which leaves time to update or reopen it. If Shuteye hangs, it takes up to 35. If the lid is shut by then, the helper puts the Mac to sleep, unless it's plugged in with an external display and would stay awake anyway. It also clears any leftover setting when the Mac starts.
- **It protects the Mac.** `disablesleep` also blocks macOS's own low battery and overheating sleep, so the helper refuses to keep the Mac awake on battery at 5% or below, or at a critical temperature, whatever the app asks.

The helper is `/Library/PrivilegedHelperTools/app.shuteye.helper`, started by `/Library/LaunchDaemons/app.shuteye.helper.plist`. Because it owns `disablesleep`, it turns off that setting if you turned it on yourself. Without the helper, Awake Even When Closed behaves like Awake While Open and the menu says so.

## Project layout

```
Sources/ShuteyeCore/     The app's pure logic, unit tested: modes, the low battery rule, versions and settings
Sources/ShuteyeLid/      The helper's pure logic, unit tested: the lid lease and when it's unsafe
Sources/ShuteyeSystem/   What the app and helper share: battery and lid state, and the helper's interface
Sources/Shuteye/         The app: idle sleep, the display, battery and lid watchers, and the menu
Sources/ShuteyeHelper/   The root helper that turns `pmset disablesleep` on and off
Tests/                   Swift Testing suites for ShuteyeCore
Resources/               Info.plist and the app icon
scripts/                 App bundling, helper installation and icon generation
```

## Troubleshooting

To check whether the Mac really stayed awake, ask macOS for its own record. `Clamshell Sleep` means it slept because of the lid:

```sh
pmset -g log | grep -E "Entering|Wake from" | tail -20
```

Shuteye and its helper log each change to the lid and to what's holding off sleep:

```sh
/usr/bin/log show --last 1h --predicate 'subsystem == "app.shuteye.Shuteye"'
```

- **The Mac won't sleep in Normal Sleep:** something else is keeping it awake. `pmset -g assertions` lists what.
- **The eye is missing from the menu bar:** the menu bar may be too full. Quit a few other menu bar apps, or hold ⌘ and drag icons to reorder them.

## License

[MIT](LICENSE)
