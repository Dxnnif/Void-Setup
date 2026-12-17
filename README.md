# Void Linux i3 Setup

A simple setup script for installing and configuring an i3 desktop on Void Linux.

## What It Installs

The script installs Xorg, i3, and PipeWire with WirePlumber and ALSA support. It enables the D-Bus and elogind services and creates the configuration links needed for PipeWire. It does not install or enable a display manager; i3 is started from a console with `startx`. If a LightDM service link is already enabled, the script removes that link to stop runit from restarting LightDM, but it does not uninstall the LightDM package.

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
git clone https://github.com/Dxnnif/void_script.git
cd void_script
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

After rebooting, log in at the text console with your regular user account and start i3:

```sh
startx
```

The script creates `~/.xinitrc` to start i3. If you already have that file, it is left unchanged; add `exec dbus-run-session -- i3` to it if you want `startx` to launch i3.
