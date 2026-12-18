# Void Linux dwm Setup

A setup script for installing a dwm desktop environment on Void Linux.

## What the Script Does

The script installs these packages:

- `xorg` for the graphical display server
- `dwm`, `dmenu`, and `st` for the desktop environment
- `dbus` and `elogind` for graphical-session services
- `sddm` for a graphical login screen
- `firefox` as the default web browser

It enables the D-Bus and SDDM runit services. It also enables elogind unless
an elogind process is already running; in that case, it leaves the existing
process alone to avoid starting a duplicate, and relies on D-Bus activation
when elogind is needed. If LightDM is already enabled as a runit service, the
script disables its service link to avoid conflicting display managers; it
does not uninstall the LightDM package.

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
regular user account and select **dwm** as the session if it is not already
selected. Firefox is installed and can be launched from a terminal or dmenu.
