#!/bin/bash
# Installs the helper that lets Shuteye keep a shut Mac awake. Run by `make install`, through sudo.
# Usage: sudo scripts/install-helper.sh <helper> <sha256>
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
umask 022

LABEL=app.shuteye.helper
HELPER="/Library/PrivilegedHelperTools/$LABEL"
PLIST="/Library/LaunchDaemons/$LABEL.plist"

if [[ $EUID -ne 0 || $# -ne 2 || ! ${SUDO_UID:-} =~ ^[1-9][0-9]*$ ]]; then
	echo "usage: sudo $0 <helper> <sha256>, from the account that uses Shuteye" >&2
	exit 64
fi

# Copy first and check the copy: nobody but root can change it after that.
mkdir -p "${HELPER%/*}"
STAGED="$(mktemp "$HELPER.XXXXXX")"
trap 'rm -f "$STAGED"' EXIT
cat "$1" >"$STAGED"
if [[ "$(shasum -a 256 "$STAGED" | cut -d ' ' -f 1)" != "$2" ]]; then
	echo "The helper changed while it was being installed. Nothing was installed." >&2
	exit 1
fi
chown root:wheel "$STAGED"
chmod 755 "$STAGED"
codesign --verify --strict "$STAGED"

launchctl bootout "system/$LABEL" 2>/dev/null || true
mv -f "$STAGED" "$HELPER"

# The user ID is the only account the helper will answer to.
cat >"$PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key>
	<string>$LABEL</string>
	<key>ProgramArguments</key>
	<array>
		<string>$HELPER</string>
		<string>$SUDO_UID</string>
	</array>
	<key>MachServices</key>
	<dict>
		<key>$LABEL</key>
		<true/>
	</dict>
	<key>KeepAlive</key>
	<true/>
</dict>
</plist>
PLIST
chown root:wheel "$PLIST"
chmod 644 "$PLIST"

# launchd can take a moment to finish removing the previous version.
for _ in 1 2 3 4 5 6 7 8 9 10; do
	if launchctl bootstrap system "$PLIST" 2>/dev/null; then
		echo "Installed $HELPER"
		exit 0
	fi
	sleep 1
done
echo "launchd wouldn't start the helper" >&2
exit 1
