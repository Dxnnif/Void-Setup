#!/bin/bash
set -Eeuo pipefail

# Installs a dwm desktop on Void Linux with SDDM for graphical login.
# Audio packages and audio configuration are intentionally not included.
#
# Packages installed: Xorg, dwm, dmenu, st, D-Bus, elogind, SDDM, and Firefox.
# Services enabled: D-Bus and SDDM; elogind unless it is already running.

sudo -v

printf 'Installing the graphical environment, SDDM, and Firefox...\n'
sudo xbps-install -S -y \
	xorg dwm dmenu st dbus elogind sddm firefox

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

# Avoid starting a second elogind instance when D-Bus has already activated it.
elogind_is_running() {
	local process_file
	local process_name

	for process_file in /proc/[0-9]*/comm; do
		[[ -r "$process_file" ]] || continue
		IFS= read -r process_name < "$process_file" || continue
		if [[ "$process_name" == "elogind" ]]; then
			return 0
		fi
	done

	return 1
}

# Avoid running two display managers at the same time.
disable_lightdm() {
	local source="/etc/sv/lightdm"
	local target="/var/service/lightdm"

	if [[ -L "$target" && "$(readlink -f "$target")" == "$(readlink -f "$source")" ]]; then
		sudo rm "$target"
		printf 'Disabled the LightDM service link.\n'
	fi
}

printf 'Enabling the system services required for graphical login...\n'
sudo mkdir -p /var/service
enable_service dbus
if [[ -e /var/service/elogind || -L /var/service/elogind ]]; then
	enable_service elogind
elif elogind_is_running; then
	printf 'elogind is already running; leaving the existing process in place.\n'
	printf 'D-Bus will activate elogind when needed after reboot.\n'
else
	enable_service elogind
fi
disable_lightdm
enable_service sddm

printf 'Setup complete. Reboot to start SDDM, then select dwm at the login screen.\n'
