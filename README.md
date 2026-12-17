# Void Linux Desktop Setup

A simple setup script for installing and configuring an XFCE desktop on Void Linux.

## What It Installs

The script installs XFCE, LightDM, and PipeWire with WirePlumber and ALSA support. It also creates the configuration links needed for PipeWire and enables the D-Bus, elogind, and LightDM services.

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

When the script has finished, reboot the system to start using the new desktop setup:

```sh
sudo reboot
```
