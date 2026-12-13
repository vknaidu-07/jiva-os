# Jiva

Jiva is a touch-first Linux desktop built on Kubuntu and KDE Plasma. Tap the living wallpaper to reveal your dashboard. When the panels fade, the red and ash-gray particle sculpture stays on screen and responds to touch and music.

![Jiva dashboard with the particle wallpaper, tasks, projects, mail, watchlist, and music](screenshots/dashboard.png)

## What’s included

- A configurable dashboard for the clock, weather, tasks, allowed alerts, Gmail, GitHub projects, Google Finance quotes, and music.
- A categorized app launcher with original app icons, a hidden dock, workspace layouts, and touch and touchpad gestures.
- Window snap presets, playback visualization, and a lock screen with album artwork and timed lyrics.
- A branded boot splash and touch sign-in. Installed Jiva supports a Linux password and an optional TPM-backed device PIN.

## Get started

| What you want to do | Where to start |
| --- | --- |
| Try the animation and dashboard | [Run the Qt preview](docs/user-manual.md#run-the-native-qt-preview) |
| Try Jiva in a Kubuntu Plasma session | [Install the desktop in a test session](docs/user-manual.md#try-in-a-linux-test-session) |
| Set up gestures, music, Gmail, or the watchlist | [Read the user manual](docs/user-manual.md) |
| Test a built ISO on a laptop | [Follow the live USB guide](docs/live-usb.md) |

This repository contains the Jiva source, desktop assets, and live-image build inputs. The manual notes which features require an installed session or account authorization.

## Screenshots

[All 24 scenes in one image](screenshots/scenes.png) · [Album artwork and lyrics](screenshots/music-lock-screen.png) · [Lock-screen PIN keypad](screenshots/pin-keypad.png)

## Testing

Jiva 0.20 booted to its live desktop in a UEFI VM. Its installer preserved the four existing partitions and original boot entry on a synthetic Windows-style disk, then booted to the installed sign-in screen with the ISO removed. PIN sign-in and the lock-screen keypad were tested with a software TPM. Physical dual boot and hardware compatibility still need a live USB test.

Michroma and Inter include their [font license notices](plasma/contents/fonts).
