# Void Setup: MangoWM on Void Linux

An installer script that gives a fresh Void Linux system a working graphical
login and a [MangoWM](https://github.com/mangowm/mango) Wayland session, with
no manual setup.

## Why this project exists

This project is meant for people who have just installed Void Linux and don't
have a graphical environment yet, but don't want to build one from scratch:
picking the right packages, enabling D-Bus, setting up a login manager, and
wiring it all together.

The script does that work for you. Run it once, log in, and MangoWM starts.

**Why MangoWM?** It is highly customizable, lightweight, and relatively simple.
(The project was formerly called MangoWC, and the package in the Void
repositories still uses that old name: `mangowc`. Upstream documentation is at
[mangowm.github.io](https://mangowm.github.io).)

**Roadmap.** In the future I plan to add other graphical environments, both
well-known and less common ones, along with an interactive selector (written in
Rust or C) so you can choose which one to install.

> **Note:** this script installs packages, writes `/etc/greetd/config.toml`
> and enables system services (`dbus`, `polkitd`, `greetd`). Read
> [What the script does](#what-the-script-does) before running it.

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
   `sddm`, `lxdm`, `lightdm`, `slim`, `ly`, `xdm`) is already enabled.
2. **Installs packages.** Checks that every required package exists before
   installing anything. Optional packages that are missing from the
   repositories are skipped with a warning.
3. **Finds the MangoWM start command.** Reads the `Exec=` line of the Wayland
   session file shipped by `mangowc`. If the package has no session file, the
   script stops before enabling any service.
4. **Configures greetd.** Writes `/etc/greetd/config.toml` so that the
   `tuigreet` login screen starts MangoWM through `dbus-run-session` (see
   [Login screen and D-Bus](#login-screen-and-d-bus)). The original file is
   kept once as `/etc/greetd/config.toml.orig`.
5. **Sets Firefox as the default browser** for the current user only.
6. **Enables the services.** Enables the system D-Bus and waits until it is
   running and its socket exists (aborting if not), then enables `polkitd`
   (only a warning if that fails), then enables greetd **without starting
   it**: the login screen starts by itself on the next boot.
7. **Tells you to reboot.**

The script does not update, stop, disable or uninstall existing services or
packages.

## Login screen and D-Bus

The login screen is [greetd](https://sr.ht/~kennylevinsen/greetd/) with the
text-mode `tuigreet` greeter. It runs on a console (VT 7) and needs no X
server. You type your username and password, and MangoWM starts. There is no
session menu: the start command is fixed in the configuration file.

D-Bus has two separate buses, and they come from different places:

- **System bus:** provided by the `dbus` runit service, which the script
  enables and checks.
- **Session bus:** per login, used by desktop apps and Flatpak. Void's `dbus`
  service does **not** provide it; it exists only when the session is started
  through `dbus-run-session`. That is why the greetd command is
  `tuigreet --cmd 'dbus-run-session <mango command>'`.

Inside MangoWM, `echo "$DBUS_SESSION_BUS_ADDRESS"` should print an address. If
it is empty, the session was not started through the login screen (for
example, you ran `mango` by hand from a console). Start it with
`dbus-run-session mango` instead.

## Packages

**Required** (the script aborts if any is missing):

| Package | Purpose |
| --- | --- |
| `mangowc` | MangoWM Wayland compositor (old package name), also provides the session file |
| `greetd`, `tuigreet` | Login manager and its text-mode login screen |
| `xorg-server-xwayland` | Runs X11 apps inside MangoWM |
| `dbus`, `elogind` | System bus and login/session management |
| `polkit` | Authorization daemon used by desktop apps and Flatpak (its `polkitd` service is enabled) |
| `firefox`, `xdg-utils` | Browser, and `xdg-mime` to set it as default |

**Optional** (skipped with a warning if not found):

| Package | Purpose |
| --- | --- |
| `foot` | Terminal emulator |
| `fuzzel` | Application launcher |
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

### Reading the output

The installer colors its messages so problems are easy to spot. Every message
also starts with a text label, so nothing depends on color alone:

| Color | Label | Meaning |
| --- | --- | --- |
| Blue | `==>` | A step is starting |
| Green | `[OK]` | The step worked |
| Yellow | `Note:` / `Warning:` | Read this: something needs your attention, but the script keeps going |
| Red | `Error:` | Something failed and the script stopped |
| Violet | (a command) | A command for you to type, such as `sudo reboot` |

Colors are turned off automatically when the output is not a terminal (for
example, when redirected to a file). To turn them off yourself, run
`NO_COLOR=1 ./install.sh`.

### What to expect at the end

The script does **not** start the graphical login by itself. Logging in right
after D-Bus and greetd were enabled fails (MangoWM closes with a "couldn't
create a backend" error), and it works after a restart, so the installer
leaves greetd stopped until then. The last lines of the output ask you to
reboot:

```sh
sudo reboot
```

After the reboot, the login screen appears on its own. Type your username
and password, and MangoWM starts.

Firefox is set as the default browser only for the user who ran the installer.

Re-running the script is safe: services that are already enabled are left
alone, and the greetd configuration is only rewritten if it differs. If
everything was already set up, the script says that no reboot is needed.

## Troubleshooting

**MangoWM closes right after login with "couldn't create a backend".**
Reboot first. This error appears when you log in before restarting the
system after the installer ran, and it goes away after a reboot.

**The login screen does not work, or you are locked out.**
greetd does not tolerate bad configurations well. Switching to another
console with `Ctrl+Alt+F2` does not always work. A way that does not depend
on it: at the login screen, press `F2` (tuigreet lets you change the command
that runs after login), type `bash` as the command and log in. You get a
normal shell inside the greetd session. There, disable greetd:

```sh
sudo rm /var/service/greetd
```

The package's original configuration is saved in
`/etc/greetd/config.toml.orig`. Void normally runs `agetty` on consoles 1 to 6
(check with `ls /var/service | grep agetty`), which is why greetd uses
console 7.

**The script says another display manager is enabled.**
greetd is deliberately not enabled in that case, and the final summary tells
you which display manager was found. Disable the other one
(`sudo rm /var/service/<name>`) and run the installer again.

**The script says D-Bus did not start.**
Inspect the service:

```sh
sudo sv status dbus
ls /var/service
ls -l /run/dbus/system_bus_socket
```

**The script cannot find the MangoWM session file.**
Check what the package installed:

```sh
xbps-query -f mangowc | grep -E 'wayland-sessions|bin/'
```

**An application complains about D-Bus inside MangoWM.**
Check the session bus and the runtime directory:

```sh
echo "$DBUS_SESSION_BUS_ADDRESS"
echo "$XDG_RUNTIME_DIR"
loginctl
```

and open an issue including the exact error message. If file dialogs or
screen sharing fail in desktop apps, the D-Bus activation environment may need
the display variables. Adding this command to MangoWM's startup commands is
the usual fix:

```sh
dbus-update-activation-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP
```

## Flatpak

Flatpak is not installed or configured by this script. If you use it:

- Apps need the session bus described above, so start them from the MangoWM
  session created by the login screen.
- A system-wide install run as a regular user asks `polkit` for authentication.
  The script enables the `polkitd` daemon, but this setup has no graphical
  authentication agent to show the password prompt. Installing per user avoids
  that:

```sh
flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak install --user flathub <app>
```

## Audio

Audio drivers and audio configuration are not included yet because of
unresolved technical issues. Void's documentation on PipeWire and
WirePlumber is the best starting point if you want to set it up manually.

## Uninstalling

The script does not provide an uninstaller. To undo it manually:

```sh
sudo rm /var/service/greetd
sudo cp /etc/greetd/config.toml.orig /etc/greetd/config.toml
sudo xbps-remove -R mangowc greetd tuigreet
```

Leave `dbus` enabled unless you know nothing else on your system needs it.

## Note on AI assistance

AI tools were used to help write the code in this project.
