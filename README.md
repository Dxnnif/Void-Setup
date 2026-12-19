# Void Setup: MangoWM on Void Linux

An installer script that gives a fresh Void Linux system a working graphical
login and a [MangoWM](https://github.com/mangowm/mango) Wayland session, with
no manual setup.

## Why this project exists

This project is meant for people who have just installed Void Linux and don't
have a graphical environment yet, but don't want to build one from scratch:
picking the right packages, enabling D-Bus, setting up a login manager, and
wiring it all together.

The script does that work for you. Run it once, and you get a login screen
where you can pick a MangoWM session.

**Why MangoWM?** It is highly customizable, lightweight, and relatively simple.
(The project was formerly called MangoWC, and the package in the Void
repositories still uses that old name: `mangowc`. Upstream documentation is at
[mangowm.github.io](https://mangowm.github.io).)

**Roadmap.** In the future I plan to add other graphical environments, both
well-known and less common ones, along with an interactive selector (written in
Rust or C) so you can choose which one to install.

> **Note:** this script installs packages and enables system services
> (`dbus`, `lightdm`). Read [What the script does](#what-the-script-does)
> before running it.

## Update your system first

The script does **not** update your system. Before running it, update Void
yourself:

```sh
sudo xbps-install -Syu
```

Void does not support installing new packages on top of an outdated system.
If `xbps` itself was updated, run the command again until it reports nothing
left to update.

## What the script does

In order:

1. **Pre-flight checks.** Refuses to run as root, checks that `xbps-install`
   and `sudo` exist, and detects whether another display manager (`gdm`,
   `sddm`, `lxdm`, `greetd`, `slim`, `ly`, `xdm`) is already enabled.
2. **Installs packages.** Checks that every required package exists before
   installing anything. Optional packages that are missing from the
   repositories are skipped with a warning.
3. **Verifies the MangoWM session.** Confirms that `mangowc` installed a
   Wayland session file. If not, the script stops before enabling any
   service, because LightDM would not list MangoWM.
4. **Sets Firefox as the default browser** for the current user only.
5. **Enables the services.** Enables the system D-Bus and waits until it is
   running (aborting if it does not start), then enables LightDM.

The script does not create custom session or LightDM configuration files, and
it does not update, stop, disable or uninstall existing services or packages.

## Packages

**Required** (the script aborts if any is missing):

| Package | Purpose |
| --- | --- |
| `mangowc` | MangoWM Wayland compositor (old package name), also provides the session file |
| `xorg` | X server used by LightDM's greeter |
| `xorg-server-xwayland` | Runs X11 apps inside MangoWM |
| `lightdm`, `lightdm-gtk-greeter` | Login screen |
| `dbus`, `elogind` | System bus and login/session management |
| `firefox`, `xdg-utils` | Browser, and `xdg-mime` to set it as default |

**Optional** (skipped with a warning if not found):

| Package | Purpose |
| --- | --- |
| `foot` | Terminal emulator |
| `rofi` | Application launcher |
| `polkit` | Privilege escalation for desktop apps |
| `mesa-dri` | Graphics drivers used by the compositor |
| `xdg-desktop-portal`, `-gtk`, `-wlr` | File dialogs and screen sharing |

Without a terminal or launcher you would land in an empty session, which is
why they are included. MangoWM's default launcher is `rofi`, which this script
does **not** install, so the default launcher keybinding will not work until
you install `rofi` or point the keybinding to another launcher. Check
MangoWM's default configuration for the terminal it expects as well.

## Requirements

- A working Void Linux installation, updated as described above
- An internet connection
- `git` to clone this repository
- A regular user account with `sudo` access

Package availability on musl systems has not been checked.

Run the installer as your regular user, not as root. It requests `sudo` when
administrative access is needed.

## Installation

If `git` is not already installed:

```sh
sudo xbps-install -S git
```

Update the system:

```sh
sudo xbps-install -Syu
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

### What to expect at the end

The script prints a summary and then starts a 5-second countdown before
enabling LightDM. Once enabled, runit starts LightDM within seconds and the
graphical login screen takes over the display. Press `Ctrl+C` during the
countdown if you want to stay in the terminal.

- If the summary says D-Bus was **enabled for the first time**, reboot once
  afterwards (`sudo reboot`). The Void handbook notes that this change may
  require a reboot.
- If it says D-Bus was **already enabled**, no reboot is needed.

At the login screen, choose the **MangoWM** session from the session list.
Firefox is set as the default browser only for the user who ran the installer.

Re-running the script is safe: services that are already enabled are left
alone.

## Troubleshooting

**The script says another display manager is enabled.**
LightDM is deliberately not enabled in that case, and the final summary
tells you which display manager was found. Disable the other one
(`sudo rm /var/service/<name>`) and run the installer again.

**The script says D-Bus did not start.**
Inspect the service:

```sh
sudo sv status dbus
ls /var/service
```

**MangoWM does not appear in the session list.**
Check that the package installed a session file:

```sh
xbps-query -f mangowc | grep wayland-sessions
```

**An application complains about D-Bus inside MangoWM.**
D-Bus has two separate buses: the system bus (enabled by this installer) and
the per-user session bus. If the error is about the session bus, check:

```sh
echo "$DBUS_SESSION_BUS_ADDRESS"
loginctl
```

and open an issue including the exact error message.

## Audio

Audio drivers and audio configuration are not included yet because of
unresolved technical issues. Void's documentation on PipeWire and
WirePlumber is the best starting point if you want to set it up manually.

## Uninstalling

The script does not provide an uninstaller. To undo it manually:

```sh
sudo rm /var/service/lightdm
sudo xbps-remove -R mangowc lightdm lightdm-gtk-greeter
```

Leave `dbus` enabled unless you know nothing else on your system needs it.

## Note on AI assistance

AI tools were used to help write the code in this project.
