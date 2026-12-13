#!/usr/bin/env bash
set -euo pipefail

if [[ $(uname -s) != Linux || -z ${DBUS_SESSION_BUS_ADDRESS:-} ]] || (( EUID == 0 )); then
    printf '%s\n' 'Run this as your desktop user in the KDE Plasma test session.' >&2
    exit 1
fi

shell_config=(--file plasmashellrc --group Shell --key ShellPackage)
backup=(--file jivarc --group LockScreen --key PreviousShell)
jiva_shell=local.jiva.shell
current=$(kreadconfig6 "${shell_config[@]}")

case ${1:-} in
    --restore)
        if [[ $current != "$jiva_shell" ]]; then
            printf '%s\n' 'The Jiva lock screen is already disabled.'
            exit 0
        fi
        previous=$(kreadconfig6 "${backup[@]}")
        if [[ -n $previous ]]; then
            kwriteconfig6 "${shell_config[@]}" "$previous"
        else
            kwriteconfig6 "${shell_config[@]}" --delete
        fi
        kwriteconfig6 "${backup[@]}" --delete
        printf '%s\n' 'The previous lock screen will load the next time you lock the session.'
        ;;
    '')
        kpackagetool6 --type Plasma/Shell --show "$jiva_shell" >/dev/null
        if [[ $current != "$jiva_shell" ]]; then
            config_dir=${XDG_CONFIG_HOME:-"$HOME/.config"}
            source_shell=${current:-${PLASMA_DEFAULT_SHELL:-org.kde.plasma.desktop}}
            destination="$config_dir/plasma-$jiva_shell-appletsrc"
            if [[ $source_shell =~ ^[a-zA-Z0-9_.-]+$ ]]; then
                source_layout="$config_dir/plasma-$source_shell-appletsrc"
                if [[ -f $source_layout && ! -e $destination ]]; then
                    cp --update=none -- "$source_layout" "$destination"
                fi
            fi
            kwriteconfig6 "${backup[@]}" "$current"
            kwriteconfig6 "${shell_config[@]}" "$jiva_shell"
        fi
        printf '%s\n' 'Jiva will appear the next time you lock the session.'
        ;;
    *)
        printf '%s\n' 'Use this command without arguments to enable Jiva or pass --restore.' >&2
        exit 2
        ;;
esac
