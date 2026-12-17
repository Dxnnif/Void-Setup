#!/bin/bash
set -Eeuo pipefail

sudo -v

sudo xbps-install -S -y \
	xorg xinit i3 i3status i3lock dmenu xterm dbus elogind \
	pipewire wireplumber alsa-pipewire libjack-pipewire libspa-bluetooth \
	pulseaudio-utils pavucontrol

link_config() {
	local source="$1"
	local target="$2"

	if [[ ! -f "$source" ]]; then
		printf 'Required configuration file not found: %s\n' "$source" >&2
		return 1
	fi

	sudo ln -sfn "$source" "$target"
}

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
}

disable_lightdm() {
	local source="/etc/sv/lightdm"
	local target="/var/service/lightdm"

	if [[ -L "$target" && "$(readlink -f "$target")" == "$(readlink -f "$source")" ]]; then
		sudo rm "$target"
		printf 'Disabled LightDM service to prevent runit from restarting it.\n'
	fi
}

sudo mkdir -p /etc/pipewire/pipewire.conf.d /etc/alsa/conf.d /var/service

link_config /usr/share/examples/wireplumber/10-wireplumber.conf \
	/etc/pipewire/pipewire.conf.d/10-wireplumber.conf
link_config /usr/share/examples/pipewire/20-pipewire-pulse.conf \
	/etc/pipewire/pipewire.conf.d/20-pipewire-pulse.conf
link_config /usr/share/alsa/alsa.conf.d/50-pipewire.conf \
	/etc/alsa/conf.d/50-pipewire.conf
link_config /usr/share/alsa/alsa.conf.d/99-pipewire-default.conf \
	/etc/alsa/conf.d/99-pipewire-default.conf

enable_service dbus
enable_service elogind

disable_lightdm

xinitrc="$HOME/.xinitrc"
if [[ -e "$xinitrc" || -L "$xinitrc" ]]; then
	printf 'Existing %s was left unchanged. Add "exec dbus-run-session -- i3" to start i3 with startx.\n' "$xinitrc"
else
	printf '%s\n' 'exec dbus-run-session -- i3' > "$xinitrc"
	printf 'Created %s for starting i3 with startx.\n' "$xinitrc"
fi

printf 'Setup complete. Reboot, log in at the console, then run: startx\n'