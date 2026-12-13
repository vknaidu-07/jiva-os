#!/usr/bin/env bash
set -euo pipefail

if [[ $(uname -s) != Linux || -z ${DBUS_SESSION_BUS_ADDRESS:-} ]] || ! command -v qdbus6 >/dev/null; then
    printf '%s\n' 'Run this from your KDE Plasma 6 desktop session.' >&2
    exit 1
fi

if ! kpackagetool6 --type Plasma/Applet --show local.jiva.dock >/dev/null; then
    printf '%s\n' 'Install the Jiva desktop bundle before adding its dock.' >&2
    exit 1
fi

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$(cat "$script_dir/dock-layout.js")"
