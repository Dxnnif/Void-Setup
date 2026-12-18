#!/bin/bash
set -Eeuo pipefail

# Installs Mango Wayland, LightDM, and Firefox on Void Linux.
# Audio packages and audio configuration are intentionally not included.

if [[ "$EUID" -eq 0 ]]; then
	printf 'Run this installer as a regular user, not as root.\n' >&2
	exit 1
fi

sudo -v

printf 'Installing Mango, LightDM, and Firefox...\n'
sudo xbps-install -S -y \
	mangowc xorg xorg-server-xwayland \
	lightdm lightdm-gtk-greeter dbus elogind \
	firefox xdg-utils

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

printf 'Enabling the system D-Bus service...\n'
sudo mkdir -p /var/service
enable_service dbus
printf 'Checking that D-Bus is running...\n'
if ! sudo sv check dbus >/dev/null; then
	printf 'D-Bus did not start successfully; LightDM was not enabled.\n' >&2
	exit 1
fi

enable_service lightdm

printf 'Setup complete. Reboot to start LightDM and select Mango.\n'
