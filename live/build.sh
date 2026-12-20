#!/usr/bin/env bash
set -euo pipefail

source_device=/dev/sr0
support=/mnt
stage_id=JIVA-LIVE-OUTPUT
output_capacity=6442450944

if [[ $(findmnt -n -o SOURCE --target /cdrom) != "$source_device" ]] ||
        ! grep -q '^Kubuntu 26\.04\.1 LTS' /cdrom/.disk/info ||
        [[ $(blkid -s LABEL -o value /dev/sr1) != JIVA_DEV ]]; then
    printf '%s\n' 'The builder requires the Kubuntu 26.04.1 live disc and Jiva build inputs.' >&2
    exit 1
fi

output_device=$(lsblk -dnpro NAME,SERIAL | awk -v id="$stage_id" '$2 == id { print $1 }')
if [[ ! -b $output_device || $output_device == "$source_device" ]] ||
        [[ $(blockdev --getsize64 "$output_device") != "$output_capacity" ]] ||
        [[ $(lsblk -dnro TRAN "$output_device") != usb ]] ||
        [[ -n $(lsblk -nro MOUNTPOINTS "$output_device") ]]; then
    printf '%s\n' 'The dedicated unmounted Jiva workspace staging device is missing.' >&2
    exit 1
fi

build=$(mktemp -d /tmp/jiva-live-build.XXXXXXXX)
trap 'rm -rf -- "$build"' EXIT
unzip -q "$support/jiva.zip" -d "$build"
source="$build/jiva-linux"
archive="$build/early-root"
layer="$archive/jiva-live-layer"
share="$layer/usr/share"
config="$layer/etc/xdg"
shell="$share/plasma/shells/local.jiva.shell"
plymouth="$share/plymouth/themes/jiva"
early_themes="$archive/usr/share/plymouth/themes"

mkdir -p -- "$archive/scripts/casper-bottom" "$share/plasma/plasmoids" "$share/plasma/shells" \
    "$share/kwin/tabbox" "$share/kwin/scripts" "$share/color-schemes" "$share/dbus-1/services" "$config"
install -m 0755 "$source/live/98jiva-live" "$archive/scripts/jiva-live-overlay"
cp /usr/share/initramfs-tools/scripts/casper-bottom/99casperboot "$archive/scripts/casper-bottom/99casperboot"
# The original initramfs already lists this hook in casper-bottom/ORDER.
printf '\n/scripts/jiva-live-overlay\n' >> "$archive/scripts/casper-bottom/99casperboot"
cp -a "$source/plasma" "$share/plasma/plasmoids/local.jiva.desktop"
cp -a "$source/dock" "$share/plasma/plasmoids/local.jiva.dock"
cp -a "$source/switcher" "$share/kwin/tabbox/local.jiva.switcher"
cp -a "$source/gestures" "$share/kwin/scripts/local.jiva.gestures"
cp -a "$source/snap" "$share/kwin/scripts/local.jiva.snap"
cp -a "$source/edge-reveal" "$share/kwin/scripts/local.jiva.edgereveal"
cp -a "$source/lock" "$shell"
cp "$source/linux/dock-layout.js" "$shell/contents/layout.js"
mkdir -p "$shell/contents/shared"
for component in Design.js JivaButton.qml KdeMedia.qml ParticleField.js Sculpture.qml; do
    cp "$source/plasma/contents/ui/$component" "$shell/contents/shared/"
done
cp -a "$source/plasma/contents/fonts" "$shell/contents/fonts"
bash "$source/linux/stage-session-splash.sh" "$share/plasma/look-and-feel/local.jiva.splash"
cp "$source/linux/Jiva.colors" "$share/color-schemes/Jiva.colors"
cp "$source/linux/Jiva.colors" "$config/kdeglobals"

# Plymouth starts before Casper mounts the desktop overlay.
install -d -m 0755 "$plymouth" "$early_themes" "$archive/etc/plymouth" "$layer/etc/plymouth"
install -m 0644 "$source/live/plymouth/jiva.plymouth" "$source/live/plymouth/frames/"throbber-*.png "$plymouth/"
for asset in bullet.png capslock.png entry.png entry-nolock.png keyboard.png keymap-render.png lock.png progress-00.png; do
    install -m 0644 "/usr/share/plymouth/themes/kubuntu-logo/$asset" "$plymouth/"
done
cp -a "$plymouth" "$early_themes/"
printf '%s\n' '[Daemon]' 'Theme=jiva' > "$archive/etc/plymouth/plymouthd.conf"
install -m 0644 "$archive/etc/plymouth/plymouthd.conf" "$layer/etc/plymouth/plymouthd.conf"

printf '%s\n' '[D-BUS Service]' 'Name=org.jiva.Audio1' \
    'Exec=/usr/bin/python3 /usr/share/plasma/plasmoids/local.jiva.desktop/contents/code/audio-spectrum.py' \
    > "$share/dbus-1/services/org.jiva.Audio1.service"
printf '%s\n' '[D-BUS Service]' 'Name=org.jiva.AlbumArt1' \
    'Exec=/usr/bin/python3 /usr/share/plasma/plasmoids/local.jiva.desktop/contents/code/album-art-service.py' \
    > "$share/dbus-1/services/org.jiva.AlbumArt1.service"
printf '%s\n' '[D-BUS Service]' 'Name=org.jiva.Lyrics1' \
    'Exec=/usr/bin/python3 /usr/share/plasma/plasmoids/local.jiva.desktop/contents/code/lyrics-service.py' \
    > "$share/dbus-1/services/org.jiva.Lyrics1.service"
printf '%s\n' '[D-BUS Service]' 'Name=org.jiva.GoogleQuotes1' \
    'Exec=/usr/bin/python3 /usr/share/plasma/plasmoids/local.jiva.desktop/contents/code/google-quote-service.py' \
    > "$share/dbus-1/services/org.jiva.GoogleQuotes1.service"
printf '%s\n' '[D-BUS Service]' 'Name=org.jiva.GitHubProjects1' \
    'Exec=/usr/bin/python3 /usr/share/plasma/plasmoids/local.jiva.desktop/contents/code/github-project-service.py' \
    > "$share/dbus-1/services/org.jiva.GitHubProjects1.service"
printf '%s\n' '[D-BUS Service]' 'Name=org.jiva.Gmail1' \
    'Exec=/usr/bin/python3 /usr/share/plasma/plasmoids/local.jiva.desktop/contents/code/gmail-service.py' \
    > "$share/dbus-1/services/org.jiva.Gmail1.service"

kwriteconfig6 --file "$config/kdeglobals" --group General --key ColorScheme Jiva
kwriteconfig6 --file "$config/ksplashrc" --group KSplash --key Theme local.jiva.splash
kwriteconfig6 --file "$config/plasmashellrc" --group Shell --key ShellPackage local.jiva.shell
kwriteconfig6 --file "$config/kwinrc" --group TabBox --key LayoutName local.jiva.switcher
kwriteconfig6 --file "$config/kwinrc" --group Plugins --key overviewEnabled true
kwriteconfig6 --file "$config/kwinrc" --group Plugins --key local.jiva.gesturesEnabled true
kwriteconfig6 --file "$config/kwinrc" --group Plugins --key local.jiva.snapEnabled true
kwriteconfig6 --file "$config/kwinrc" --group Plugins --key local.jiva.edgerevealEnabled true
kwriteconfig6 --file "$config/kwinrc" --group Effect-overview --key TouchBorderActivate 4
welcome_version=$(dpkg-query -W -f='${Version}' plasma-welcome)
welcome_version=${welcome_version##*:}
kwriteconfig6 --file "$config/plasma-welcomerc" --group General --key LastSeenVersion "${welcome_version%-*}"
printf '%s\n' 'Jiva Live 0.21 / Kubuntu 26.04.1 LTS' > "$layer/etc/jiva-live-release"
find "$layer" -type d -exec chmod 0755 {} +
find "$layer" -type f -exec chmod 0644 {} +
install -D -m 0755 "$source/live/jiva-import-lock-lyrics" "$layer/usr/bin/jiva-import-lock-lyrics"

installer="$layer/usr/lib/jiva"
install -D -m 0755 "$source/live/install-profile.sh" "$installer/install-profile"
install -m 0644 "$source/live/calamares-jiva.conf" "$installer/calamares-jiva.conf"
install -m 0644 "$source/live/install-jiva.desktop" "$installer/install-jiva.desktop"
cp -a "$source/live/branding" "$installer/branding"
install -d -m 0755 "$installer/greeter"
cp -a "$source/live/greeter/." "$installer/greeter/"
install -m 0644 "$source/live/branding/wallpaper.png" "$installer/greeter/wallpaper.png"
install -m 0644 "$source/plasma/contents/fonts/Michroma-Regular.ttf" "$installer/greeter/Michroma-Regular.ttf"
install -d -m 0755 "$installer/pin"
install -m 0644 "$source/pin"/jiva_pin_*.py "$source/pin"/jiva-pin.{service,socket} "$installer/pin/"
install -m 0755 "$source/pin"/{pam-pin,manage-pin,enable-pam}.py "$installer/pin/"
settings=/etc/calamares/settings.conf
if [[ $(grep -cx 'instances:' "$settings") != 1 || $(grep -cx '  - unpackfs' "$settings") != 1 ||
      $(grep -cx '  - initramfs' "$settings") != 1 ||
      $(grep -n -x '  - unpackfs' "$settings" | cut -d: -f1) -ge $(grep -n -x '  - initramfs' "$settings" | cut -d: -f1) ]]; then
    printf '%s\n' 'The Kubuntu installer job order is unfamiliar.' >&2
    exit 1
fi
sed -e '/^instances:$/a\- id: jiva-profile\n  module: shellprocess\n  config: shellprocess_jiva_profile.conf' \
    -e '/^  - unpackfs$/a\  - shellprocess@jiva-profile' \
    -e 's/^branding: kubuntu$/branding: jiva/' "$settings" > "$installer/calamares-settings.conf"

cp /cdrom/casper/initrd "$build/initrd"
(
    cd "$archive"
    find . -mindepth 1 -print0 | LC_ALL=C sort -z | cpio --null --create --format=newc --owner=0:0 --quiet
) >> "$build/initrd"

cat > "$build/grub.cfg" <<'EOF'
set timeout=5
loadfont unicode
set menu_color_normal=light-gray/black
set menu_color_highlight=white/red

menuentry 'Try Jiva Live 0.21' {
    set gfxpayload=keep
    linux /casper/vmlinuz --- quiet splash
    initrd /casper/initrd
}

menuentry 'Try Jiva Live 0.21 (safe graphics)' {
    set gfxpayload=keep
    linux /casper/vmlinuz nomodeset --- quiet
    initrd /casper/initrd
}

menuentry 'Start Jiva installer' {
    set gfxpayload=keep
    linux /casper/vmlinuz jiva.install --- quiet splash
    initrd /casper/initrd
}

if [ "$grub_platform" = efi ]; then
    menuentry 'UEFI Firmware Settings' {
        fwsetup
    }
fi
EOF

awk '$2 != "./casper/initrd" && $2 != "./boot/grub/grub.cfg"' /cdrom/md5sum.txt > "$build/md5sum.txt"
printf '%s  ./casper/initrd\n' "$(md5sum "$build/initrd" | cut -d ' ' -f 1)" >> "$build/md5sum.txt"
printf '%s  ./boot/grub/grub.cfg\n' "$(md5sum "$build/grub.cfg" | cut -d ' ' -f 1)" >> "$build/md5sum.txt"

xorriso -indev "stdio:$source_device" -outdev "stdio:$output_device" -volid JIVA_LIVE_21 \
    -overwrite on -map "$build/initrd" /casper/initrd -map "$build/grub.cfg" /boot/grub/grub.cfg \
    -map "$build/md5sum.txt" /md5sum.txt -boot_image any replay -commit -end
sync
xorriso -indev "stdio:$output_device" -report_el_torito plain -report_system_area plain -end
