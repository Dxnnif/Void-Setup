#!/bin/bash
set -Eeuo pipefail

# Installs Mango Wayland, greetd/tuigreet, and Firefox on Void Linux.
# Audio packages and audio configuration are intentionally not included.

if [[ "$EUID" -eq 0 ]]; then
	printf 'Run this installer as a regular user, not as root.\n' >&2
	exit 1
fi

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

sudo -v

printf 'Installing Mango, greetd, tuigreet, and Firefox...\n'
sudo xbps-install -S -y \
	mangowc xorg-server-xwayland \
	greetd tuigreet dbus elogind \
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

# Preserve an existing greetd config once, and do not overwrite later edits.
install_greetd_config() {
	local source="$script_dir/greetd-config.toml"
	local target="/etc/greetd/config.toml"
	local backup="${target}.void-setup.bak"

	if [[ -L "$target" || ( -e "$target" && ! -f "$target" ) ]]; then
		printf 'Refusing to replace non-regular greetd config path: %s\n' "$target" >&2
		return 1
	fi

	if [[ -f "$target" ]] && ! cmp -s "$source" "$target"; then
		if [[ -e "$backup" || -L "$backup" ]]; then
			printf 'Existing greetd config differs and backup already exists: %s\n' "$target" >&2
			return 1
		fi
		sudo cp -a "$target" "$backup"
		printf 'Backed up the previous greetd config to %s.\n' "$backup"
	fi

	sudo install -Dm644 "$source" "$target"
}

printf 'Configuring greetd and system services...\n'
install_greetd_config
sudo mkdir -p /var/service
enable_service dbus
if ! sudo sv check dbus >/dev/null; then
	printf 'D-Bus did not start successfully; greetd was not enabled.\n' >&2
	exit 1
fi

# greetd uses VT 1; stop services that would compete for that terminal.
disable_service_link sddm
disable_service_link lightdm
disable_service_link agetty-tty1

# Keep elogind available through D-Bus without a duplicate runit instance.
disable_service_link elogind
sudo dbus-send --system --print-reply --dest=org.freedesktop.DBus \
	/org/freedesktop/DBus org.freedesktop.DBus.StartServiceByName \
	string:org.freedesktop.login1 uint32:0 >/dev/null

enable_service greetd

printf 'Setup complete. Reboot to log in with tuigreet and start Mango.\n'
