#!/bin/bash
set -Eeuo pipefail

# Installs a dwm desktop on Void Linux with SDDM for graphical login.
# Audio packages and audio configuration are intentionally not included.
#
# Packages installed: Xorg, dwm, dmenu, st, D-Bus, elogind, SDDM, Firefox,
# and xdg-utils.
# Services enabled: D-Bus and SDDM. SDDM starts elogind through D-Bus.

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

sudo -v

printf 'Installing the graphical environment, SDDM, and Firefox...\n'
sudo xbps-install -S -y \
	xorg dwm dmenu st dbus elogind sddm firefox xdg-utils

printf 'Setting Firefox as the default browser for this user...\n'
for mime_type in \
	application/xhtml+xml \
	text/html \
	x-scheme-handler/http \
	x-scheme-handler/https; do
	xdg-mime default firefox.desktop "$mime_type"
done

# Enable a runit service after confirming its definition is installed.
enable_service() {
	local service="$1"
	local source="/etc/sv/$service"
	local target="/var/service/$service"

	if [[ ! -d "$source" ]]; then
		printf 'Required runit service not found: %s\n' "$source" >&2
		return 1
	fi

	if [[ -L "$target" ]]; then
		if [[ "$(readlink -f "$target")" == "$(readlink -f "$source")" ]]; then
			printf '%s is already enabled.\n' "$service"
			return 0
		fi
		printf 'Service link exists but points elsewhere: %s\n' "$target" >&2
		return 1
	fi

	if [[ -e "$target" ]]; then
		printf 'Service path already exists and is not a symlink: %s\n' "$target" >&2
		return 1
	fi

	sudo ln -s "$source" "$target"
	printf 'Enabled %s.\n' "$service"
}

# Stop and remove only a known service link; never touch an unrelated path.
disable_service_link() {
	local service="$1"
	local source="/etc/sv/$service"
	local target="/var/service/$service"

	if [[ -L "$target" ]]; then
		if [[ "$(readlink -f "$target")" != "$(readlink -f "$source")" ]]; then
			printf 'Service link exists but points elsewhere: %s\n' "$target" >&2
			return 1
		fi
		if [[ -d "$source" ]]; then
			sudo sv stop "$service" >/dev/null
		fi
		sudo rm "$target"
		printf 'Disabled %s.\n' "$service"
	elif [[ -e "$target" ]]; then
		printf 'Service path exists and is not a symlink: %s\n' "$target" >&2
		return 1
	fi
}

printf 'Enabling the system services required for graphical login...\n'
sudo mkdir -p /var/service
enable_service dbus
if ! sudo sv check dbus >/dev/null; then
	printf 'D-Bus did not start successfully; SDDM was not enabled.\n' >&2
	exit 1
fi

# Install a dwm session with its own D-Bus session bus.
sudo install -Dm644 "$script_dir/dwm-dbus.desktop" \
	/usr/share/xsessions/dwm-dbus.desktop

# Void's SDDM service requests elogind through the system D-Bus. Remove the
# old standalone elogind link, then let D-Bus own its activation.
disable_service_link elogind
sudo dbus-send --system --print-reply --dest=org.freedesktop.DBus \
	/org/freedesktop/DBus org.freedesktop.DBus.StartServiceByName \
	string:org.freedesktop.login1 uint32:0 >/dev/null

disable_service_link lightdm
enable_service sddm

printf 'Setup complete. Reboot to start SDDM, then select dwm (D-Bus session).\n'
