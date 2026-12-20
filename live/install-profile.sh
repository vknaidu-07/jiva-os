#!/usr/bin/env bash
set -euo pipefail

target=${1:-}
if (( EUID != 0 )) || [[ $# != 1 || $target != /* || $target == / ]] ||
        [[ $(realpath -e -- "$target") != "$target" ]] ||
        ! findmnt --noheadings --mountpoint "$target" >/dev/null ||
        [[ ! -f $target/etc/os-release || ! -f $target/usr/share/wayland-sessions/plasma.desktop ]]; then
    printf '%s\n' 'Calamares must supply the mounted Kubuntu installation target.' >&2
    exit 1
fi

profile=(
    /usr/bin/jiva-import-lock-lyrics
    /usr/lib/jiva/pin
    /usr/share/plasma/plasmoids/local.jiva.desktop
    /usr/share/plasma/plasmoids/local.jiva.dock
    /usr/share/plasma/look-and-feel/local.jiva.splash
    /usr/share/plasma/shells/local.jiva.shell
    /usr/share/kwin/tabbox/local.jiva.switcher
    /usr/share/kwin/scripts/local.jiva.gestures
    /usr/share/kwin/scripts/local.jiva.snap
    /usr/share/kwin/scripts/local.jiva.edgereveal
    /usr/share/color-schemes/Jiva.colors
    /usr/share/plymouth/themes/jiva
    /usr/share/dbus-1/services/org.jiva.Audio1.service
    /usr/share/dbus-1/services/org.jiva.AlbumArt1.service
    /usr/share/dbus-1/services/org.jiva.Lyrics1.service
    /usr/share/dbus-1/services/org.jiva.GoogleQuotes1.service
    /usr/share/dbus-1/services/org.jiva.GitHubProjects1.service
    /usr/share/dbus-1/services/org.jiva.Gmail1.service
    /etc/xdg/kdeglobals
    /etc/xdg/ksplashrc
    /etc/xdg/kwinrc
    /etc/xdg/plasmashellrc
    /etc/xdg/plasma-welcomerc
)

greeter_assets=(
    /usr/lib/jiva/greeter/Main.qml
    /usr/lib/jiva/greeter/PinSupport.js
    /usr/lib/jiva/greeter/Michroma-Regular.ttf
    /usr/lib/jiva/greeter/VirtualKeys.qml
    /usr/lib/jiva/greeter/metadata.desktop
    /usr/lib/jiva/greeter/theme.conf
    /usr/lib/jiva/greeter/wallpaper.png
)

release=$(cat /etc/jiva-live-release)
if [[ $release != 'Jiva Live '* ]]; then
    printf '%s\n' 'The Jiva live profile is missing.' >&2
    exit 1
fi
for source in "${profile[@]}" "${greeter_assets[@]}"; do
    if [[ ! -e $source ]]; then
        printf 'Missing Jiva profile component: %s\n' "$source" >&2
        exit 1
    fi
done

for source in "${profile[@]}"; do
    destination="$target${source%/*}"
    install -d -- "$destination"
    cp -a -- "$source" "$destination/"
done

# The later Calamares initramfs job copies the selected theme into the installed image.
theme=/usr/share/plymouth/themes/jiva/jiva.plymouth
update-alternatives --root "$target" --install /usr/share/plymouth/themes/default.plymouth default.plymouth "$theme" 170
update-alternatives --root "$target" --set default.plymouth "$theme"

# Calamares creates the first user after this job and copies the system skeleton.
install -d -- "$target/etc/skel/.config"
kwriteconfig6 --file "$target/etc/skel/.config/kdeglobals" --group General --key ColorScheme Jiva
install -m 0644 "$target/etc/xdg/ksplashrc" "$target/etc/skel/.config/ksplashrc"
install -d -- "$target/usr/share/sddm/themes/jiva" "$target/etc/sddm.conf.d"
install -m 0644 -- "${greeter_assets[@]}" "$target/usr/share/sddm/themes/jiva/"
install -d -m 0755 "$target/etc/systemd/system" "$target/usr/bin"
install -m 0644 "$target/usr/lib/jiva/pin"/jiva-pin.{service,socket} "$target/etc/systemd/system/"
ln -sfn /usr/lib/jiva/pin/manage-pin.py "$target/usr/bin/jiva-device-pin"
kwriteconfig6 --file "$target/etc/sddm.conf.d/60-jiva-theme.conf" --group Theme --key Current jiva
# SDDM passes this environment to the greeter on Wayland. Keep Kubuntu's layer shell.
kwriteconfig6 --file "$target/etc/sddm.conf.d/60-jiva-theme.conf" --group General --key GreeterEnvironment \
    'QT_WAYLAND_SHELL_INTEGRATION=layer-shell,QT_IM_MODULE=qtvirtualkeyboard'
chmod 0644 "$target/etc/sddm.conf.d/60-jiva-theme.conf"
printf '%s\n' "${release/Jiva Live/Jiva}" > "$target/etc/jiva-release"
printf '%s\n' 'Jiva desktop, sign-in screen, dock, lock screen and integrations installed on the Linux target.'
