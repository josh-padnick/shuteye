APP := build/Shuteye.app
INSTALL_DIR ?= /Applications

HELPER := /Library/PrivilegedHelperTools/app.shuteye.helper
HELPER_PLIST := /Library/LaunchDaemons/app.shuteye.helper.plist

.PHONY: all app test lint format run install install-helper uninstall icon clean

SWIFT_SOURCES := Sources Tests scripts Package.swift

all: lint test app

app:
	./scripts/build-app.sh

test:
	swift test

lint:
	swift format lint --strict -r $(SWIFT_SOURCES)

format:
	swift format format -i -r $(SWIFT_SOURCES)

# Quit any running copy, then launch the freshly built app.
run: app
	-osascript -e 'quit app id "app.shuteye.Shuteye"' 2>/dev/null
	open "$(APP)"

install: test app install-helper
	-osascript -e 'quit app id "app.shuteye.Shuteye"' 2>/dev/null
	rm -rf "$(INSTALL_DIR)/Shuteye.app"
	ditto "$(APP)" "$(INSTALL_DIR)/Shuteye.app"
	open "$(INSTALL_DIR)/Shuteye.app"

# Asks for an administrator password, but only when the helper is missing, changed, stopped or
# set up for another account.
install-helper: app
	@{ cmp -s build/ShuteyeHelper "$(HELPER)" \
		&& grep -qs "<string>$$(id -u)</string>" "$(HELPER_PLIST)" \
		&& launchctl print system/app.shuteye.helper >/dev/null 2>&1; } \
		|| sudo ./scripts/install-helper.sh build/ShuteyeHelper "$$(shasum -a 256 build/ShuteyeHelper | cut -d ' ' -f 1)"

uninstall:
	-osascript -e 'quit app id "app.shuteye.Shuteye"' 2>/dev/null
	rm -rf "$(INSTALL_DIR)/Shuteye.app"
	@test ! -e "$(HELPER)" -a ! -e "$(HELPER_PLIST)" || sudo ./scripts/uninstall-helper.sh

# Regenerates the app icon, and the copy the README shows, from scripts/make-icon.swift.
icon:
	rm -rf build/AppIcon.iconset
	swift scripts/make-icon.swift build/AppIcon.iconset
	iconutil -c icns build/AppIcon.iconset -o Resources/AppIcon.icns
	cp build/AppIcon.iconset/icon_256x256@2x.png Resources/AppIcon.png

clean:
	rm -rf .build build
