# Void Linux dwm Setup

A setup script for installing a dwm desktop environment on Void Linux.

## What the Script Does

The script installs these packages:

- `xorg` for the graphical display server
- `dwm`, `dmenu`, and `st` for the desktop environment
- `dbus` and `elogind` for graphical-session services
- `sddm` for a graphical login screen
- `firefox` and `xdg-utils` to set Firefox as the current user's default browser

It enables the system D-Bus service and waits for it to be available before
enabling SDDM. There is no conflict between these services: Void's SDDM
service checks that system D-Bus is running and requests elogind through it.
The installer removes a standard elogind runit link left by an earlier
version, then asks D-Bus to start elogind. This avoids a second, competing
elogind instance while keeping session management available.

The script installs a **dwm (D-Bus session)** entry for SDDM. Choose this
session at login so dwm and its applications have their own session bus.

If LightDM is already enabled as a runit service, the script disables its
service link to avoid conflicting display managers; it does not uninstall the
LightDM package.

Firefox becomes the default browser for the user who runs the script. Other
user accounts are not changed.

The script does not configure audio. Audio drivers and related packages are
not yet available in the script because of technical issues that have not
been resolved.

## Requirements

- A working Void Linux installation
- An internet connection
- `git` to clone this repository
- A user account with `sudo` access

The script uses Bash and Void Linux's `xbps-install` package manager, which are available on a standard Void Linux installation. You do not need to run the script itself with `sudo`; it requests `sudo` for the commands that need administrative access.

## Installation

If `git` is not already installed, install it first:

```sh
sudo xbps-install -S git
```

Clone the repository and enter its directory:

```sh
git clone https://github.com/Dxnnif/Void-Setup
cd Void-Setup
```

Make the script executable and run it:

```sh
chmod +x install.sh
./install.sh
```

When the script has finished, reboot the system:

```sh
sudo reboot
```

After rebooting, SDDM displays the graphical login screen. Log in with your
regular user account and select **dwm (D-Bus session)**. Firefox is installed
and can be launched from a terminal or dmenu; it is configured as the default
browser for the user who ran the installer.
