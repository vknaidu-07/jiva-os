#!/usr/bin/env bash
set -euo pipefail

if [[ $(uname -s) != Linux || -z ${DBUS_SESSION_BUS_ADDRESS:-} ]]; then
    printf '%s\n' 'Run this from your KDE Plasma desktop session.' >&2
    exit 1
fi

package_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../edge-reveal" && pwd)
if kpackagetool6 --type KWin/Script --show local.jiva.edgereveal >/dev/null 2>&1; then
    kpackagetool6 --type KWin/Script --upgrade "$package_dir"
else
    kpackagetool6 --type KWin/Script --install "$package_dir"
fi
kwriteconfig6 --file kwinrc --group Plugins --key local.jiva.edgerevealEnabled true
qdbus6 org.kde.KWin /KWin org.kde.KWin.reconfigure
qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start
printf '%s\n' 'Jiva taskbar edge reveal is enabled.'
