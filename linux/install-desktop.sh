#!/usr/bin/env bash
set -euo pipefail

if [[ $(uname -s) != Linux ]]; then
    printf '%s\n' 'Run this in a Linux KDE Plasma 6 session.' >&2
    exit 1
fi
if (( EUID == 0 )); then
    printf '%s\n' 'Run this as your desktop user.' >&2
    exit 1
fi
if ! command -v kpackagetool6 >/dev/null; then
    printf '%s\n' 'Install or start a Plasma 6 desktop first. Jiva targets Kubuntu 26.04 LTS.' >&2
    exit 1
fi

project_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
data_dir=${XDG_DATA_HOME:-"${HOME}/.local/share"}
if [[ $data_dir != /* ]]; then
    printf '%s\n' 'XDG_DATA_HOME must be an absolute path.' >&2
    exit 1
fi

install_package() {
    local type=$1 plugin_path=$2 package=$3
    if [[ -d "$data_dir/$plugin_path" ]]; then
        kpackagetool6 --type "$type" --upgrade "$package"
    else
        kpackagetool6 --type "$type" --install "$package"
    fi
}

install_package Plasma/Applet plasma/plasmoids/local.jiva.desktop "$project_dir/plasma"
install_package Plasma/Applet plasma/plasmoids/local.jiva.dock "$project_dir/dock"
install_package KWin/WindowSwitcher kwin/tabbox/local.jiva.switcher "$project_dir/switcher"
install_package KWin/Script kwin/scripts/local.jiva.gestures "$project_dir/gestures"
install_package KWin/Script kwin/scripts/local.jiva.snap "$project_dir/snap"
install_package KWin/Script kwin/scripts/local.jiva.edgereveal "$project_dir/edge-reveal"

stage=$(mktemp -d "${TMPDIR:-/tmp}/jiva-package.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
bash "$project_dir/linux/stage-session-splash.sh" "$stage/local.jiva.splash"
install_package Plasma/LookAndFeel plasma/look-and-feel/local.jiva.splash "$stage/local.jiva.splash"

lock_stage="$stage/local.jiva.shell"
mkdir -- "$lock_stage"
cp -R -- "$project_dir/lock/." "$lock_stage/"
cp -- "$project_dir/linux/dock-layout.js" "$lock_stage/contents/layout.js"
mkdir -p -- "$lock_stage/contents/shared" "$lock_stage/contents/fonts"
for component in Design.js JivaButton.qml KdeMedia.qml ParticleField.js Sculpture.qml; do
    cp -- "$project_dir/plasma/contents/ui/$component" "$lock_stage/contents/shared/"
done
cp -- "$project_dir/plasma/contents/fonts/"* "$lock_stage/contents/fonts/"
install_package Plasma/Shell plasma/shells/local.jiva.shell "$lock_stage"

install -D -m 0644 -- "$project_dir/linux/Jiva.colors" "$data_dir/color-schemes/Jiva.colors"
service_dir="$data_dir/plasma/plasmoids/local.jiva.desktop/contents/code"
service_dir=${service_dir//\\/\\\\}
service_dir=${service_dir//\"/\\\"}
mkdir -p -- "$data_dir/dbus-1/services"
printf '[D-BUS Service]\nName=org.jiva.Audio1\nExec=/usr/bin/python3 "%s/audio-spectrum.py"\n' "$service_dir" \
    > "$data_dir/dbus-1/services/org.jiva.Audio1.service"
printf '[D-BUS Service]\nName=org.jiva.AlbumArt1\nExec=/usr/bin/python3 "%s/album-art-service.py"\n' "$service_dir" \
    > "$data_dir/dbus-1/services/org.jiva.AlbumArt1.service"
printf '[D-BUS Service]\nName=org.jiva.Lyrics1\nExec=/usr/bin/python3 "%s/lyrics-service.py"\n' "$service_dir" \
    > "$data_dir/dbus-1/services/org.jiva.Lyrics1.service"
printf '[D-BUS Service]\nName=org.jiva.GoogleQuotes1\nExec=/usr/bin/python3 "%s/google-quote-service.py"\n' "$service_dir" \
    > "$data_dir/dbus-1/services/org.jiva.GoogleQuotes1.service"
printf '[D-BUS Service]\nName=org.jiva.GitHubProjects1\nExec=/usr/bin/python3 "%s/github-project-service.py"\n' "$service_dir" \
    > "$data_dir/dbus-1/services/org.jiva.GitHubProjects1.service"
printf '[D-BUS Service]\nName=org.jiva.Gmail1\nExec=/usr/bin/python3 "%s/gmail-service.py"\n' "$service_dir" \
    > "$data_dir/dbus-1/services/org.jiva.Gmail1.service"
printf '%s\n' \
    'Jiva Desktop and its color scheme are available in your Plasma session.' \
    'Desktop and Wallpaper Settings → Layout → Jiva Desktop' \
    'System Settings → Colors → Jiva'
