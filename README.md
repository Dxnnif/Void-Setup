# Void Linux Mango Setup

A setup script for Mango Wayland with greetd/tuigreet on Void Linux.

## What the Script Installs and Configures

The script installs:

- `mangowc` (the Mango Wayland compositor)
- `xorg-server-xwayland` for compatibility with X11 applications
- `greetd` and `tuigreet` for a terminal-based login prompt
- `dbus` and `elogind` for system and login-session services
- `firefox` and `xdg-utils` to set Firefox as the current user's default browser

It configures greetd to use VT 1 and start Mango inside a D-Bus session. The
script disables the `agetty-tty1` service so it does not compete with greetd.
It enables the system D-Bus service and uses D-Bus activation for elogind,
avoiding a second elogind runit instance.

Audio drivers and audio configuration are not included yet because of
unresolved technical issues.

If SDDM or LightDM is enabled as a runit service, the script stops and disables
that service before enabling greetd. It does not uninstall those packages or
other packages installed by earlier versions of this script.

## Requirements

- A working Void Linux installation
- An internet connection
- `git` to clone this repository
- A regular user account with `sudo` access

Run the installer as your regular user, not as root. It requests `sudo` when
administrative access is needed.

## Installation

If `git` is not already installed:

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

The installer backs up an existing, different `/etc/greetd/config.toml` to
`/etc/greetd/config.toml.void-setup.bak` before installing its configuration.
If that backup already exists and the current config differs from the
installer's version, the installer stops rather than overwrite it.

Reboot when the installer completes:

```sh
sudo reboot
```

After reboot, tuigreet appears on VT 1. Log in with your regular user account;
Mango starts by default. Press **F3** in tuigreet to choose another installed
Wayland session.

Firefox is configured as the default browser for the user who ran the
installer. Other user accounts are not changed.
