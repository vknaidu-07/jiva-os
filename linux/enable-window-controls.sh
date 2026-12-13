#!/usr/bin/env bash
set -euo pipefail

if [[ $(uname -s) != Linux || -z ${DBUS_SESSION_BUS_ADDRESS:-} ]] || ! command -v qdbus6 >/dev/null; then
    printf '%s\n' 'Run this from your KDE Plasma 6 desktop session.' >&2
    exit 1
fi

kpackagetool6 --type KWin/WindowSwitcher --show local.jiva.switcher >/dev/null
kpackagetool6 --type KWin/Script --show local.jiva.gestures >/dev/null
kpackagetool6 --type KWin/Script --show local.jiva.snap >/dev/null

# KWin stores a comma-separated list of electric edges. 4 is the bottom edge.
edges=$(kreadconfig6 --file kwinrc --group Effect-overview --key TouchBorderActivate)
case ,$edges, in
    *,4,*) ;;
    *) kwriteconfig6 --file kwinrc --group Effect-overview --key TouchBorderActivate "${edges:+$edges,}4" ;;
esac
kwriteconfig6 --file kwinrc --group TabBox --key LayoutName local.jiva.switcher
kwriteconfig6 --file kwinrc --group Plugins --key overviewEnabled true
kwriteconfig6 --file kwinrc --group Plugins --key local.jiva.gesturesEnabled true
kwriteconfig6 --file kwinrc --group Plugins --key local.jiva.snapEnabled true
qdbus6 org.kde.KWin /KWin org.kde.KWin.reconfigure
qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start
qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.reconfigureEffect overview
printf '%s\n' 'Jiva window controls are enabled.'
