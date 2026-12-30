#!/bin/bash
# Removes Shuteye's helper and makes sure sleep is back on. Run by `make uninstall`, through sudo.
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin

LABEL=app.shuteye.helper

if [[ $EUID -ne 0 ]]; then
	echo "usage: sudo $0" >&2
	exit 64
fi

launchctl bootout "system/$LABEL" 2>/dev/null || true
rm -f "/Library/LaunchDaemons/$LABEL.plist" "/Library/PrivilegedHelperTools/$LABEL"
pmset -a disablesleep 0
echo "Removed $LABEL"
