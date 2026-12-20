# Jiva user manual

Jiva starts with a native Qt Quick desktop for KDE Plasma 6 on Kubuntu 26.04 LTS. Black and ash-grey surfaces frame a touch-responsive grey and red sculpture that sheds particles in a gentle wind.

Tap or click the wallpaper to reveal the home panels. Drag across the sculpture to move the particles. The panels fade out after 15 seconds of inactivity, or sooner with **Hide** or **Escape**. **Edit layout** unlocks the widget headers and lower-right resize grips. **Lock layout** saves the arrangement, and **Preferences** contains the timeout, density, reduced-motion and reset controls.

The clock uses your system time. Plasma stores your tasks and project list locally. The weather panel shows current conditions from Open-Meteo after you select a city. In Plasma the music panel uses the system media session for track details, cover art, and playback controls.

Open **Set up Gmail** and select your Google desktop OAuth JSON or use the file already imported for Watchlist. Enable the Gmail API in the corresponding Google Cloud project. In Testing, add your Google account as a test user. **Connect Gmail** takes you through separate browser consent and stores authorization in the Linux wallet. **Connect for this session** keeps authorization in memory until you log out. The home panel shows the inbox unread count. **View inbox** shows recent senders and subjects and opens full messages in Gmail. Jiva uses Google’s read-only `gmail.metadata` scope and keeps fetched mail headers in memory. [Gmail API scopes](https://developers.google.com/workspace/gmail/api/auth/scopes) · [Google desktop authorization](https://developers.google.com/identity/protocols/oauth2/native-app)

Open **My Projects → Add project** to track milestones manually or paste a GitHub link. A repository link shows closed issues out of the total issues assigned to its milestones, including closed milestones. A numbered milestone link limits the count to that milestone. Jiva refreshes linked projects while the home panels or project list are open. Clear the link to return to your saved manual count. Public repositories require no token. For a private repository, open **GitHub access** and add a fine-grained token with read-only access to Issues for that repository. **Save in wallet** requires a configured Linux Secret Service. **Use for this session** keeps the token in memory until you log out or remove it. [GitHub milestone API](https://docs.github.com/en/rest/issues/milestones) · [GitHub token setup](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/managing-your-personal-access-tokens)

Drag an individual Google Finance quote link onto the wallpaper, or open **Watchlist** and paste its URL. The ticker stays on the local watchlist, and selecting it opens the quote in your browser.

On the Jiva Linux desktop, open **Watchlist → Price settings → Import Google OAuth file** and choose your Google **Desktop app** OAuth JSON. Enable the Google Sheets API in the Cloud project that owns that client. If the OAuth app is in Testing, add the Google account you plan to use as a test user. Select **Connect Google** and approve access in your browser. Jiva creates a private **Jiva Quote Watchlist** spreadsheet in that account when you add a ticker. It requests Google’s per-file `drive.file` scope and refreshes prices while the watchlist or desktop panels are open. Google may delay quotes or omit data for some tickers. **Disconnect Google** clears the local authorization and leaves your saved tickers and private spreadsheet available to you. A live session without persistence forgets local settings on reboot. [Google desktop authorization](https://developers.google.com/identity/protocols/oauth2/native-app) · [Sheets API scopes](https://developers.google.com/workspace/sheets/api/scopes) · [Google Finance data coverage](https://support.google.com/docs/answer/3093281)

Select **Visualizer** on the Music panel to open track controls and the live spectrum. When a player reports active playback, the spectrum follows the default PipeWire output and the sculpture pulses with its bass, including while the home panels are hidden. Turn off **React to playback audio** in the Music view or enable **Reduced motion** to return the sculpture to its regular wallpaper behavior. Audio processing runs in the desktop session using `python3-gi`, PipeWire and WirePlumber. It reads the selected playback device's monitor, retains only the latest spectrum, and stops when playback pauses or the session locks.

Open **Alerts → Manage sources** to choose which apps and services appear in Jiva. Sources start blocked. Jiva displays new alerts from allowed sources and honors KDE’s notification history settings. Blocking a source removes its alerts from Jiva. **Mute chime** silences Jiva’s short alert sound. The chime also stays quiet during KDE’s Do Not Disturb and while the screen is locked. The home panel shows only an alert count. **System notification settings** opens KDE’s controls for system-wide notification behavior.

Tap the wallpaper and open **Controls** for Wi-Fi, Bluetooth, Do Not Disturb, output volume, per-display brightness, power mode, and screen lock. The dock’s Jiva launcher also offers **Quick controls** in its right-click menu. Jiva follows the default Linux audio output and shows the power modes reported by the system. Wi-Fi, Bluetooth, display brightness, and battery status depend on the hardware that Linux detects. **Network settings** and **Sound settings** open the full KDE controls.

Open **Apps** from the revealed desktop or press **Ctrl+Space** while the desktop has focus. Jiva lists the applications registered with KDE and uses their installed icons. Use **New category** or **Rename category** to organize the rail. Drag an app to a category to add it, or use the app's long-press or right-click menu to change several memberships. Each app appears once in **All Apps**.

Search shows matching apps and local projects alongside the files and settings returned by Plasma Search. File results depend on which locations KDE indexes. Select a result to open it.

The floating taskbar appears when the pointer approaches the bottom of the screen. The Jiva launcher is on the left, open and pinned apps are in the middle, and **Overview** and **Quick controls** are on the right. A red underline marks the active app, and an ash dot marks other open apps. Click the active app to minimize it. Click a grouped app to choose a window. Right-click or press and hold an app for pinning, reordering, and window actions. **Super+Space** opens the launcher over the current app. **Super** alone uses Jiva when Jiva is the session’s primary launcher.

Hold **Alt** and press **Tab** for live previews of recent windows. Swipe up from the bottom of the touchscreen or swipe up with three fingers on the touchpad to open Overview. Overview shows open windows, lets you switch workspaces, and has a **+** control to add another. Workspace names, counts, and rows are configurable in **System Settings → Virtual Desktops**. KWin also assigns three-finger vertical swipes to row navigation when workspaces have multiple rows. A single row gives Jiva’s Overview gesture the full swipe.

In the Plasma Wayland session, switch to a workspace and open **Preferences → Custom layout for this workspace** to arrange its home panels. The first custom layout starts with your shared arrangement. Open **Edit layout** on the home screen, move or resize the panels, and choose **Lock layout** when finished. You can switch back to the shared layout and re-enable your custom arrangement later. **Reset this workspace’s layout** resets the current workspace. Workspace names can change without affecting its saved layout.

Hold and drag the middle of an app’s title bar on the touchscreen. Jiva dims the original window and shows a compact live preview as it moves. Guide the title bar over a card at the top of the screen and lift your finger when the destination is outlined. Jiva offers left and right halves, upper quarters, and maximize. The tray also works with a mouse. Release outside the tray to leave the window where you moved it, or press **Escape** to cancel the drag. **Jiva Snap Layouts** has its own switch under **System Settings → Window Management → KWin Scripts**.

The lock screen shows the clock and particle wallpaper when idle. While music plays, Jiva uses the player’s local cover or a Spotify cover reported by the player. It keeps Spotify covers in a temporary session cache and passes a local image to the lock screen. Pause brings back the quiet wallpaper. The current track and playback controls remain available. **Unlock** opens KDE’s credential prompt. The lock scene fades out after successful authentication.

## Jiva Live ISO

The x86-64 live build uses Kubuntu 26.04.1 LTS and starts with Jiva’s desktop, dock, window controls, and lock screen configured. The startup splash uses red and ash-gray particles on black. Plymouth provides the native boot messages and password prompt. Press **Esc** on the splash to see startup messages. The **Safe graphics** entry opens Jiva with the text startup screen.

**Try Jiva Live** starts the live desktop. **Start Jiva installer** adds **Install Jiva** to the app launcher. Calamares shows the disk and partition choices for review. During installation a Jiva job copies the desktop packages, integration services, sign-in theme, and system defaults to the Linux filesystem Calamares has mounted.

The installed Jiva sign-in screen uses your Linux username and password. Tap **Keyboard** to enter your password on the display. Jiva keeps the sign-in controls above the keys and clears the password field when it submits. The form fades after SDDM accepts the password. SDDM handles Linux authentication and starts the selected session. [SDDM theme interface](https://github.com/sddm/sddm/wiki/Theming)

### Set up an optional device PIN

On installed Jiva with a compatible TPM 2.0 and a local administrator account, run the following from the account you want to enroll.

```sh
sudo apt install python3-tpm2-pytss
sudo -k jiva-device-pin enroll
```

Choose a PIN of 6 to 12 digits. Restart or sign out for the sign-in screen to load **Use device PIN**. The lock screen shows the same option and provides an on-screen keypad. After five failed PIN attempts, use your Linux password and run enrollment again. Run `jiva-device-pin status` to check enrollment and `sudo -k jiva-device-pin remove` to remove it. A Linux password change requires fresh PIN enrollment. The PIN authenticates to Jiva. Use your wallet password if KDE prompts to open a password-protected wallet. The device setup was tested with a software TPM in an installed VM.

The 0.20 installer was tested on a UEFI virtual disk with a Windows-style GPT layout. It created a separate 512 MiB Jiva EFI partition and a Linux root partition in existing unallocated space. All four original partitions kept their contents, starting sectors, sizes, IDs, and original UEFI boot entry. The installed system booted from the virtual disk, accepted the Linux password, and opened the desktop. The fixture used synthetic EFI and NTFS files. Physical dual boot remains unverified.

## Try in a Linux test session

Start with a Kubuntu 26.04 LTS virtual machine or a Kubuntu live session. Inside the Linux session, extract the source bundle, open a terminal in its folder, and run:

```sh
bash linux/install-desktop.sh
```

In Plasma, open **Desktop and Wallpaper Settings** and choose **Jiva Desktop** under **Layout**. Apply **Jiva** in **System Settings → Colors** for grey-and-red system controls. Move any existing bottom panel to another edge if you want the dock to have the bottom edge to itself. Run the profile scripts from the extracted folder.

To show the Jiva particle animation while Plasma starts after sign-in, select **Jiva** in **System Settings → Splash Screen**. Starting with Jiva 0.21, the live installer selects it by default.

```sh
bash linux/add-dock.sh
bash linux/enable-edge-reveal.sh
bash linux/enable-window-controls.sh
bash linux/enable-lock-screen.sh
```

Plasma loads the lock screen from its shell package. When you enable Jiva’s lock screen, your current desktop layout initializes the Jiva shell layout on the first switch.

Move the pointer within 72 pixels of the bottom of the primary screen to reveal the Jiva taskbar. It stays open while the pointer is near the bottom and hides shortly after you move away. Press **Meta+Space** to open Jiva Apps directly. To disable proximity reveal, disable **Jiva Taskbar Edge Reveal** in KDE System Settings → Window Management → KWin Scripts.

To revert, use **Desktop and Wallpaper Settings** to choose your previous layout, **Colors** to choose your previous color scheme, and Plasma’s edit mode to remove the Jiva dock. The task switcher, touchscreen edge, and **Jiva Touchpad Gestures** each have controls in KDE System Settings. Run `bash linux/enable-lock-screen.sh --restore` to restore your previous lock screen.

## Import your lock-screen lyrics

Import a UTF-8 `.lrc` file you have permission to use. Enter the title and artist as the media player reports them. Jiva keeps the full line visible and highlights the current word when the file contains word timestamps. Saved lyrics still work after an upgrade. Reimport enhanced files saved with earlier versions to restore their full lines.

```sh
jiva-import-lock-lyrics ./track.lrc --title 'Track title' --artist 'Artist name'
```

From the source archive, use `python3 linux/import-lock-lyrics.py` in place of `jiva-import-lock-lyrics`.

Open **Music → Online lyrics on the lock screen** to enable automatic lookup. Add a public project URL or dedicated support email, as required by LRCLIB. The service receives this contact and the title, artist, album, and duration of the playing track only when Jiva is locked and there is no imported match. Jiva displays timed lines when it finds a matching recording. Unavailable, offline, or instrumental tracks fall back to the cover and playback controls. Fetched lyrics stay in memory. **Disable lookup** turns it off. [LRCLIB API documentation](https://lrclib.net/docs)

## Run the native Qt preview

The preview loads the same QML as the Plasma desktop. In a Python environment with `PySide6-Essentials==6.10.2` installed, run `python preview/preview.py --reveal`. Omit `--reveal` to start with just the living wallpaper, or add `--fullscreen` to fill the display. The preview keeps its own settings.

## Release work

Desktop, gesture, and authentication checks run first in disposable Linux virtual machines. Check live hardware compatibility and Windows recovery access before attempting a physical dual boot. See the [live USB guide](live-usb.md).

Michroma and Inter are included under their respective SIL Open Font Licenses in `plasma/contents/fonts`. [Kubuntu 26.04 LTS](https://www.kubuntu.com/news/kubuntu-26-04-release-notes/) · [KDE desktop extensions](https://develop.kde.org/docs/plasma/) · [Open-Meteo forecast and attribution](https://open-meteo.com/en/docs)
