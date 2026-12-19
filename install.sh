#!/bin/bash
#
# install.sh - MangoWM (Wayland) + LightDM + Firefox installer for Void Linux
#
# IMPORTANT: update your system BEFORE running this script:
#
#     sudo xbps-install -Syu
#
# Void does not support installing new packages on top of an outdated system,
# and this script deliberately does NOT update anything by itself.
#
# What it does, in order:
#   1. Pre-flight checks (not root, Void tools present, no conflicting
#      display manager).
#   2. Installs the required packages, plus a list of optional extras.
#      Optional packages that do not exist in the repositories are skipped
#      with a warning instead of aborting the whole install.
#   3. Confirms that the MangoWM package really ships a Wayland session file,
#      otherwise LightDM would have nothing to show.
#   4. Sets Firefox as the default browser for the current user.
#   5. Enables the runit services: D-Bus first (and verifies it is running),
#      then LightDM.
#
# Naming note: the project is called MangoWM (formerly MangoWC), but the
# package in the Void repositories is still named "mangowc".
#
# Not included on purpose: audio packages and audio configuration.
#
# Usage: ./install.sh   (as a regular user with sudo access, NOT as root)

set -Eeuo pipefail

# With "set -E" this trap also fires inside functions, so a failure always
# reports the line that caused it.
trap 'printf "\nError: install.sh failed at line %s (exit code %s).\n" "$LINENO" "$?" >&2' ERR

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------

# runit layout on Void: service definitions live in /etc/sv, and a service is
# "enabled" by symlinking its definition into /var/service.
readonly SV_SOURCE_DIR="/etc/sv"
readonly SV_ENABLED_DIR="/var/service"

# Required: the installer aborts if any of these is missing from the repos.
readonly CORE_PACKAGES=(
	mangowc                  # MangoWM Wayland compositor (package keeps the old name; ships the session file)
	xorg                     # X server needed by LightDM's greeter
	xorg-server-xwayland     # lets X11 apps run inside MangoWM
	lightdm                  # display manager
	lightdm-gtk-greeter      # login screen used by LightDM
	dbus                     # system message bus
	elogind                  # login/seat/session management
	firefox                  # web browser
	xdg-utils                # provides xdg-mime, used below
)

# Optional: a session with only a compositor is hard to use. If a package
# name does not exist in your repositories it is skipped with a warning.
readonly EXTRA_PACKAGES=(
	foot                     # terminal emulator
	rofi                   # application launcher
	polkit                   # privilege-escalation framework for desktop apps
	mesa-dri                 # OpenGL/Vulkan drivers needed by the compositor
	xdg-desktop-portal       # portal framework (file dialogs, screen sharing)
	xdg-desktop-portal-gtk   # portal backend: file chooser and friends
	xdg-desktop-portal-wlr   # portal backend: screen capture on wlroots
)

# Display managers that would fight LightDM for the screen if already enabled.
readonly OTHER_DISPLAY_MANAGERS=(gdm sddm lxdm greetd slim ly xdm)

# Set by enable_service(): 1 if it created a new link, 0 otherwise.
SERVICE_LINK_CREATED=0

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

info() { printf '%s\n' "$*"; }
warn() { printf 'Warning: %s\n' "$*" >&2; }
die()  { printf 'Error: %s\n' "$*" >&2; exit 1; }

# Returns 0 if the package exists in the synced xbps repositories.
package_exists() {
	xbps-query -R "$1" >/dev/null 2>&1
}

# Enables a runit service by linking it into /var/service.
# Safe to run repeatedly. Sets SERVICE_LINK_CREATED (1 = new link, 0 = none).
# Returns non-zero if the service is missing or the target path is unusable.
enable_service() {
	local service="$1"
	local src="$SV_SOURCE_DIR/$service"
	local target="$SV_ENABLED_DIR/$service"

	SERVICE_LINK_CREATED=0

	if [[ ! -d "$src" ]]; then
		warn "required runit service not found: $src"
		return 1
	fi

	if [[ -L "$target" ]]; then
		if [[ "$(readlink -f "$target")" == "$(readlink -f "$src")" ]]; then
			info "$service is already enabled."
			return 0
		fi
		warn "service link exists but points elsewhere: $target"
		return 1
	fi

	if [[ -e "$target" ]]; then
		warn "service path already exists and is not a symlink: $target"
		return 1
	fi

	sudo ln -s "$src" "$target"
	SERVICE_LINK_CREATED=1
	info "Enabled $service."
}

# runsvdir only rescans /var/service every ~5 seconds, so right after
# creating a link there is no supervisor yet and "sv up" would fail with
# "runsv not running". Poll until the supervisor's control pipe exists.
# Returns non-zero after ~15 seconds without a supervisor.
wait_for_supervisor() {
	local service="$1"
	local tries=0

	until sudo test -p "$SV_ENABLED_DIR/$service/supervise/ok"; do
		if (( ++tries > 30 )); then
			return 1
		fi
		sleep 0.5
	done
}

# ---------------------------------------------------------------------------
# Steps
# ---------------------------------------------------------------------------

preflight_checks() {
	if [[ "$EUID" -eq 0 ]]; then
		die "run this installer as a regular user, not as root."
	fi

	command -v xbps-install >/dev/null 2>&1 || die "xbps-install not found; this installer is for Void Linux."
	command -v sudo >/dev/null 2>&1 || die "sudo is required but not installed."

	# Ask for the password once, up front, instead of in the middle of the run.
	sudo -v
}

# Sets OTHER_DM_ENABLED to the name of an already-enabled display manager,
# or leaves it empty if there is none. Read by print_summary() and
# enable_lightdm().
detect_other_display_manager() {
	OTHER_DM_ENABLED=""
	local dm
	for dm in "${OTHER_DISPLAY_MANAGERS[@]}"; do
		if [[ -e "$SV_ENABLED_DIR/$dm" ]]; then
			OTHER_DM_ENABLED="$dm"
			return 0
		fi
	done
}

install_packages() {
	local pkg
	local missing=()
	local extras=()

	# Fail early, before changing anything, if a required package is gone.
	for pkg in "${CORE_PACKAGES[@]}"; do
		package_exists "$pkg" || missing+=("$pkg")
	done
	if (( ${#missing[@]} > 0 )); then
		die "required packages not found in the repositories: ${missing[*]}"
	fi

	# Optional packages: keep the ones that exist, warn about the rest.
	for pkg in "${EXTRA_PACKAGES[@]}"; do
		if package_exists "$pkg"; then
			extras+=("$pkg")
		else
			warn "optional package not found, skipping: $pkg"
		fi
	done

	info "Installing MangoWM, LightDM, Firefox and extras..."
	sudo xbps-install -y "${CORE_PACKAGES[@]}" "${extras[@]}"
}

# The README promises that MangoWM appears in LightDM. That only works if the
# mangowc package installs a .desktop file under wayland-sessions.
verify_mango_session() {
	local files
	files="$(xbps-query -f mangowc || true)"

	if ! grep -q '/wayland-sessions/.*\.desktop' <<<"$files"; then
		die "mangowc did not install a Wayland session file, so LightDM would not list MangoWM. Check the package contents with: xbps-query -f mangowc"
	fi
}

set_default_browser() {
	local mime_type

	if [[ ! -f /usr/share/applications/firefox.desktop ]]; then
		warn "firefox.desktop not found; skipping default browser setup."
		return 0
	fi

	info "Setting Firefox as the default browser for this user..."
	for mime_type in \
		application/xhtml+xml \
		text/html \
		x-scheme-handler/http \
		x-scheme-handler/https; do
		xdg-mime default firefox.desktop "$mime_type"
	done
}

# Enables D-Bus and confirms it is actually running. LightDM and elogind
# depend on it, so we refuse to continue if it does not come up.
# Sets DBUS_LINK_CREATED (1 if this run enabled it for the first time).
enable_dbus() {
	info "Enabling the system D-Bus service..."
	sudo mkdir -p "$SV_ENABLED_DIR"
	# "|| die" keeps the generic ERR trap quiet: enable_service already printed
	# the specific reason, so one clear stop message is enough.
	enable_service dbus || die "could not enable the dbus service; see the message above."
	DBUS_LINK_CREATED="$SERVICE_LINK_CREATED"

	info "Waiting for D-Bus to start..."
	if ! wait_for_supervisor dbus; then
		die "runit did not pick up the dbus service within 15 seconds; LightDM was not enabled."
	fi
	if ! sudo sv -w 10 up dbus || ! sudo sv check dbus >/dev/null; then
		die "D-Bus did not start successfully; LightDM was not enabled."
	fi
	info "D-Bus is running."
}

# Enables LightDM. Once linked, runit starts it within seconds and the
# graphical login takes over the screen, so the summary is printed BEFORE
# this step and a short countdown gives the user a chance to read it.
enable_lightdm() {
	local second

	# Another display manager is enabled: leave LightDM alone. The reason is
	# explained in print_summary(), which runs before this function.
	if [[ -n "$OTHER_DM_ENABLED" ]]; then
		return 0
	fi

	if [[ ! -e "$SV_ENABLED_DIR/lightdm" ]]; then
		info "LightDM will start in a few seconds and take over this screen."
		info "Press Ctrl+C within 5 seconds to cancel."
		for second in 5 4 3 2 1; do
			printf '%s ' "$second"
			sleep 1
		done
		printf '\n'
	fi

	enable_service lightdm || die "could not enable the lightdm service; see the message above."
}

print_summary() {
	info ""
	info "Setup complete."
	if [[ "$DBUS_LINK_CREATED" -eq 1 ]]; then
		info "D-Bus was enabled for the first time. The Void handbook notes this may"
		info "require a reboot, so reboot once after the setup finishes."
	else
		info "D-Bus was already enabled; no reboot is needed."
	fi

	if [[ -n "$OTHER_DM_ENABLED" ]]; then
		warn "another display manager is already enabled ($OTHER_DM_ENABLED), so LightDM was NOT enabled."
		info "To switch: sudo rm $SV_ENABLED_DIR/$OTHER_DM_ENABLED, then run this installer again."
	else
		info "At the login screen, choose the MangoWM session."
	fi
	info ""
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

main() {
	preflight_checks
	detect_other_display_manager

	install_packages
	verify_mango_session
	set_default_browser

	enable_dbus
	print_summary
	enable_lightdm
}

main "$@"
