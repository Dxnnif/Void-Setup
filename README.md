# Void Linux Mango Setup

A setup script for Mango Wayland with LightDM on Void Linux.

## What the Script Installs

- `mangowc`, the Mango Wayland compositor
- `xorg` for LightDM's graphical greeter and `xorg-server-xwayland` for X11 apps
- `lightdm` with `lightdm-gtk-greeter` for the login screen
- `dbus` and `elogind` for system and login-session services
- `firefox` and `xdg-utils` to set Firefox as the current user's default browser

The script enables the system D-Bus and LightDM runit services. LightDM uses
the GTK greeter packaged for Void, and Mango's Wayland session is supplied by
the `mangowc` package. The installer does not create custom session or
LightDM configuration files.

The script does not stop, disable, or uninstall existing services or packages.
If another display manager is already enabled, it may conflict with LightDM;
resolve that separately if needed.

Audio drivers and audio configuration are not included yet because of
unresolved technical issues.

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

Install the default terminal and launcher in Mango WM (I don't still applied this in script):
```sh
sudo xbps-install -S foot rofi
```

Reboot when the installer completes:

```sh
sudo reboot
```

After reboot, LightDM displays the graphical login screen. Choose Mango from
the available sessions. Firefox is set as the default browser for the user
who ran the installer; other user accounts are not changed.

Start the terminal with: Alt + return
and open a app with the application lancher: Alt + backspace 

‼️Important note for this project: 

This project was created almost entirely using AI; it generated the code, which I then reviewed. With each new commit, I performed a fresh installation of the Void Linux operating system on a separate machine and tested everything to ensure it was working as expected.

The goal of this project was to solve a recurring problem I faced: having to set up a graphical environment every time I installed Void Linux. This is not a professional-grade solution—it was simply a way to address a personal need, and I decided to make it available to others who might find themselves in the same situation.
