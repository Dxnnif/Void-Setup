# Void Linux dwm Setup

A simple setup script for installing and configuring the dwm desktop on Void Linux.

## What It Installs

The script installs Xorg, dwm, dmenu, st, and the packages needed to build and run a graphical session. For audio, it installs PipeWire, WirePlumber, PipeWire-Pulse, ALSA compatibility files, ALSA tools, and PulseAudio utilities. It enables D-Bus and elogind and starts the user audio services inside the `startx` session.

The script does not install or enable a display manager. It disables an existing LightDM service link to prevent runit from restarting LightDM, but it does not uninstall the LightDM package.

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

After rebooting, log in at the text console with your regular user account and start dwm:

```sh
startx
```

The script creates `~/.xinitrc` with this audio and desktop startup command:

```sh
exec dbus-run-session -- sh -c 'pipewire >/dev/null 2>&1 & pipewire-pulse >/dev/null 2>&1 & wireplumber >/dev/null 2>&1 & exec dwm'
```

If `~/.xinitrc` already exists, the script does not overwrite it. Add the command above manually.

## Audio

PipeWire and WirePlumber start as your normal user, not as system services. You can check their status and available audio tools with:

```sh
pactl info
alsamixer
pavucontrol
```

If the audio device is muted or redirected, open `alsamixer` or `pavucontrol` after `startx` has launched dwm.
