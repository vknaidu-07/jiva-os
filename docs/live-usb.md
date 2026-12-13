# Jiva live USB test

This test starts Jiva from a USB drive so you can check the hardware before planning the dual boot.

The Jiva 0.20 installer completed a rehearsal on a virtual GPT disk with four Windows-style partitions. Their contents, sizes, starting sectors, partition IDs, and original UEFI entry matched before and after. Jiva used two new partitions in unallocated space, booted from the virtual disk with the installer ISO removed, and accepted the Linux password.

## Before you restart

1. Save your work and check **Settings → Privacy & security → Device encryption** in Windows. If Windows is encrypted, confirm you can retrieve its recovery key from another device. Keep the key private. [Microsoft Device Encryption guide](https://support.microsoft.com/en-us/windows/security/encryption/device-encryption-in-windows) · [Microsoft recovery key guide](https://support.microsoft.com/en-us/windows/security/encryption/find-your-bitlocker-recovery-key)
2. Use a spare USB flash drive with at least 8 GB of capacity. The image write erases the selected USB drive. Select `Jiva-Live-0.20-amd64.iso` in Rufus, confirm the USB by its size and name, then use **DD Image mode** if Rufus offers a choice. If you have the built ISO, verify its SHA-256 checksum before writing the image. [Rufus](https://rufus.ie/) · [Rufus image mode documentation](https://github.com/pbatard/rufus/wiki/FAQ)
3. Restart with Secure Boot enabled. Open your computer’s one-time boot menu and select the UEFI USB entry. On HP consumer laptops the Startup Menu typically opens with **Esc**, followed by **F9** for boot options. At the Jiva menu choose **Try Jiva Live**. [HP Startup Menu and boot device instructions](https://support.hp.com/in-en/document/ish_6930187-6931079-16)

## Check the things you use

- Tap the wallpaper to reveal your dashboard. Drag across the particles and swipe up from the bottom of the touchscreen to open Overview.
- Swipe up with three fingers on the touchpad. Open two windows and drag one by its title bar into a snap preset.
- Connect to Wi-Fi, play audio through the speakers, and try brightness and volume controls.
- Close and reopen the lid to check sleep and wake. Lock the screen and check the wake animation. Device PIN enrollment is for an installed session.
- Shut down the live session, remove the USB, and start Windows normally.
