#!/bin/bash
set -Eeuo pipefail

# - 1. Package installation -------------------------------------------------
# Xorg provides the display server, dwm/dmenu/st form the desktop, and
# dbus/elogind provide a complete graphical user session.
# PipeWire is the audio server; WirePlumber manages audio routing, while
# alsa-pipewire connects ALSA applications and alsa-utils provides alsamixer.
sudo -v

sudo xbps-install -S -y \
	xorg xinit dwm dmenu st dbus elogind \
	pipewire wireplumber alsa-pipewire libjack-pipewire libspa-bluetooth \
	alsa-utils pulseaudio-utils pavucontrol

# - 2. Helper: create configuration links safely ----------------------------
# Checks that the example file exists before replacing the destination link.
link_config() {
	local source="$1"
	local target="$2"

	if [[ ! -f "$source" ]]; then
		printf 'Required configuration file not found: %s\n' "$source" >&2
		return 1
	fi

	sudo ln -sfn "$source" "$target"
}

# - 3. Helper: enable a runit system service --------------------------------
# Adds a service to /var/service only after validating the runit definition.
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

# - 4. Remove an old display manager link ----------------------------------
# Keeping this block prevents runit from repeatedly restarting LightDM.
# It removes only the service link, not the installed package.
disable_lightdm() {
	local source="/etc/sv/lightdm"
	local target="/var/service/lightdm"

	if [[ -L "$target" && "$(readlink -f "$target")" == "$(readlink -f "$source")" ]]; then
		sudo rm "$target"
		printf 'Disabled LightDM service to prevent runit from restarting it.\n'
	fi
}

# - 5. PipeWire and ALSA configuration --------------------------------------
# These links tell PipeWire and ALSA which compatibility configuration to load.
sudo mkdir -p /etc/pipewire/pipewire.conf.d /etc/alsa/conf.d /var/service

link_config /usr/share/examples/wireplumber/10-wireplumber.conf \
	/etc/pipewire/pipewire.conf.d/10-wireplumber.conf
link_config /usr/share/examples/pipewire/20-pipewire-pulse.conf \
	/etc/pipewire/pipewire.conf.d/20-pipewire-pulse.conf
link_config /usr/share/alsa/alsa.conf.d/50-pipewire.conf \
	/etc/alsa/conf.d/50-pipewire.conf
link_config /usr/share/alsa/alsa.conf.d/99-pipewire-default.conf \
	/etc/alsa/conf.d/99-pipewire-default.conf

# - 6. Session and display-manager services --------------------------------
# dbus and elogind must run system-wide for D-Bus and desktop login sessions.
enable_service dbus
enable_service elogind

disable_lightdm

# - 7. Start PipeWire and dwm from startx -----------------------------------
# PipeWire, PipeWire-Pulse, and WirePlumber start as the logged-in user.
# Starting them inside dbus-run-session gives desktop applications access to
# the audio session instead of starting a system-wide audio daemon.
xinitrc="$HOME/.xinitrc"
if [[ -e "$xinitrc" || -L "$xinitrc" ]]; then
	printf 'Existing %s was left unchanged. Add this dwm/Audio block manually:\n' "$xinitrc"
	printf '%s\n' "exec dbus-run-session -- sh -c 'pipewire >/dev/null 2>&1 & pipewire-pulse >/dev/null 2>&1 & wireplumber >/dev/null 2>&1 & exec dwm'"
else
	cat > "$xinitrc" <<'XINIT'
exec dbus-run-session -- sh -c 'pipewire >/dev/null 2>&1 & pipewire-pulse >/dev/null 2>&1 & wireplumber >/dev/null 2>&1 & exec dwm'
XINIT
	printf 'Created %s to start PipeWire and dwm with startx.\n' "$xinitrc"
fi

# - 8. Completion -----------------------------------------------------------
printf 'Setup complete. Reboot, log in at the console, then run: startx\n'
