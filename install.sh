#!/bin/bash
#
# install.sh - MangoWM (Wayland) + greetd/tuigreet + Firefox installer for Void Linux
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
#   3. Reads how the MangoWM package starts its session (the Exec= line of
#      its Wayland session file).
#   4. Writes /etc/greetd/config.toml so the tuigreet login screen starts
#      MangoWM wrapped in dbus-run-session. That wrapper is what gives the
#      session its own D-Bus *session bus*, which Flatpak and desktop apps
#      need and which the "dbus" runit service does NOT provide.
#   5. Sets Firefox as the default browser for the current user.
#   6. Enables the runit services: D-Bus first (and verifies it is running),
#      then polkitd, then greetd. greetd is enabled but NOT started: it
#      starts by itself on the next boot (see enable_greetd() for why).
#   7. Tells you to reboot.
#
# Naming note: the project is called MangoWM (formerly MangoWC), but the
# package in the Void repositories is still named "mangowc".
#
# Not included on purpose: audio packages and audio configuration.
#
# Usage: ./install.sh   (as a regular user with sudo access, NOT as root)
#
# Output colors: blue "==>" = a step is starting, green [OK] = it worked,
# yellow = warning or something you should read, red = error (the script
# stops), violet = a command for you to type. The text labels are always
# printed, so nothing depends on color.
# Colors are disabled automatically when the output is not a terminal, and
# you can turn them off yourself with: NO_COLOR=1 ./install.sh

set -Eeuo pipefail

# ---------------------------------------------------------------------------
# Output (colors and message helpers)
# ---------------------------------------------------------------------------

# Colors are used only when the stream is a terminal, TERM is not "dumb" and
# the NO_COLOR variable (https://no-color.org) is not set. This is decided once
# here, because "-t" would give the wrong answer inside $(...) later on.
# stdout and stderr are checked separately (messages may be redirected).
COLOR_OUT=0
COLOR_ERR=0
if [[ -z "${NO_COLOR:-}" && "${TERM:-dumb}" != "dumb" ]]; then
	if [[ -t 1 ]]; then COLOR_OUT=1; fi
	if [[ -t 2 ]]; then COLOR_ERR=1; fi
fi

# paint ENABLED ANSI_CODE TEXT...  ->  prints TEXT, colored if ENABLED is 1.
paint() {
	local enabled="$1" code="$2"
	shift 2

	if [[ "$enabled" -eq 1 ]]; then
		printf '\033[%sm%s\033[0m' "$code" "$*"
	else
		printf '%s' "$*"
	fi
}

info() { printf '%s\n' "$*"; }                                          # plain text
step() { printf '%s\n' "$(paint "$COLOR_OUT" '1;34' "==> $*")"; }       # blue:   a step is starting
ok()   { printf '%s\n' "$(paint "$COLOR_OUT" '1;32' "[OK] $*")"; }      # green:  it worked
note() { printf '%s\n' "$(paint "$COLOR_OUT" '1;33' "Note: $*")"; }     # yellow: please read this
warn() { printf '%s\n' "$(paint "$COLOR_ERR" '1;33' "Warning: $*")" >&2; }   # yellow: something is off, continuing
die()  { printf '%s\n' "$(paint "$COLOR_ERR" '1;31' "Error: $*")" >&2; exit 1; }  # red: fatal, stops the script

blue()   { printf '%s\n' "$(paint "$COLOR_OUT" '1;34' "$*")"; }   # blue text, no label (used around commands)
violet() { printf '%s\n' "$(paint "$COLOR_OUT" '1;35' "$*")"; }   # violet text: a command for the user to type

# Called by the ERR trap for failures that no message above explains.
on_error() {
	printf '\n' >&2
	printf '%s\n' "$(paint "$COLOR_ERR" '1;31' "Error: install.sh failed at line $1 (exit code $2).")" >&2
}

# With "set -E" this trap also fires inside functions, so a failure always
# reports the line that caused it.
trap 'on_error "$LINENO" "$?"' ERR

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
	xorg-server-xwayland     # lets X11 apps run inside MangoWM
	greetd                   # login manager daemon (also provides its runit service)
	tuigreet                 # text-mode login screen (greeter) for greetd
	dbus                     # system message bus
	polkit                   # privilege authorization daemon (its polkitd service is enabled below)
	elogind                  # login/seat/session management
	firefox                  # web browser
	xdg-utils                # provides xdg-mime, used below
)

# Optional: a session with only a compositor is hard to use. If a package
# name does not exist in your repositories it is skipped with a warning.
readonly EXTRA_PACKAGES=(
	foot                     # terminal emulator
	rofi                     # application launcher (the one MangoWM's default config expects)
	mesa-dri                 # OpenGL/Vulkan drivers needed by the compositor
	xdg-desktop-portal       # portal framework (file dialogs, screen sharing)
	xdg-desktop-portal-gtk   # portal backend: file chooser and friends
	xdg-desktop-portal-wlr   # portal backend: screen capture on wlroots
)

# Display managers that would fight greetd for the screen if already enabled.
readonly OTHER_DISPLAY_MANAGERS=(gdm sddm lxdm lightdm slim ly xdm)

# greetd settings. VT 7 is used because Void normally runs agetty on VT 1-6
# (check with: ls /var/service | grep agetty), so greetd does not compete
# with a text login for the same console.
readonly GREETD_CONFIG="/etc/greetd/config.toml"
readonly GREETD_VT=7
readonly GREETER_USER="_greeter"      # account created by the greetd package

# Set by enable_service(): 1 if it created a new link, 0 otherwise.
SERVICE_LINK_CREATED=0

# Set by resolve_mango_command(): the command that starts MangoWM.
MANGO_EXEC=""

# Set by enable_greetd(): 1 if this run created the greetd service link.
GREETD_LINK_CREATED=0

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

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
			ok "$service is already enabled."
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
	ok "Enabled $service."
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

# "sv check" only says that runit considers the service up. Also wait for the
# system bus socket itself, which is what programs actually connect to.
# Returns non-zero after ~10 seconds without the socket.
wait_for_dbus_socket() {
	local tries=0

	until [[ -S /run/dbus/system_bus_socket ]]; do
		if (( ++tries > 20 )); then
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
# or leaves it empty if there is none. Read by print_summary(),
# configure_greetd() and enable_greetd().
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

	step "Installing MangoWM, greetd, tuigreet, Firefox and extras..."
	sudo xbps-install -y "${CORE_PACKAGES[@]}" "${extras[@]}"
}

# Finds the Wayland session file shipped by the mangowc package and reads its
# Exec= line, so we start MangoWM exactly the way the package intends instead
# of guessing the binary name. Sets MANGO_EXEC.
resolve_mango_command() {
	local files session_file

	files="$(xbps-query -f mangowc || true)"
	session_file="$(grep -m1 -o '/[^ ]*/wayland-sessions/[^ ]*\.desktop' <<<"$files" || true)"

	if [[ -z "$session_file" || ! -r "$session_file" ]]; then
		die "mangowc did not install a readable Wayland session file, so the MangoWM start command is unknown. Check the package contents with: xbps-query -f mangowc"
	fi

	MANGO_EXEC="$(awk -F= '/^Exec=/ { sub(/^Exec=/, ""); print; exit }' "$session_file")"

	if [[ -z "$MANGO_EXEC" ]]; then
		die "no Exec= line found in $session_file"
	fi

	# The command is embedded inside quotes in the greetd TOML file, so refuse
	# anything that could break the quoting (or contains desktop-file field codes).
	case "$MANGO_EXEC" in
		*\"*|*\'*|*\\*|*%*)
			die "unsupported characters in the Exec= line of $session_file: $MANGO_EXEC"
			;;
	esac

	ok "MangoWM start command: $MANGO_EXEC"
}

# Writes the greetd configuration:
#   - tuigreet is the greeter (login screen);
#   - after a successful login, MangoWM is started through dbus-run-session,
#     which creates the D-Bus session bus for that login;
#   - the greeter runs on VT $GREETD_VT as the unprivileged $GREETER_USER.
# The original file is kept once as config.toml.orig. Re-running is safe: if
# the file is already up to date, nothing is touched.
configure_greetd() {
	local tmp

	# If another display manager owns the screen, leave /etc/greetd alone.
	if [[ -n "$OTHER_DM_ENABLED" ]]; then
		return 0
	fi

	tmp="$(mktemp)"
	cat >"$tmp" <<EOF
# Generated by Void-Setup install.sh. Edit freely: the installer only
# rewrites this file when its content differs from what it generates.
# The original configuration is saved as config.toml.orig.

[terminal]
vt = $GREETD_VT

[default_session]
command = "tuigreet --cmd 'dbus-run-session $MANGO_EXEC'"
user = "$GREETER_USER"
EOF

	if cmp -s "$tmp" "$GREETD_CONFIG"; then
		ok "greetd is already configured."
	else
		step "Writing $GREETD_CONFIG..."
		# Keep the very first (package-provided) config, never overwrite it.
		if [[ -f "$GREETD_CONFIG" && ! -e "$GREETD_CONFIG.orig" ]]; then
			sudo cp "$GREETD_CONFIG" "$GREETD_CONFIG.orig"
		fi
		sudo install -m 644 "$tmp" "$GREETD_CONFIG"
	fi

	rm -f "$tmp"
}

set_default_browser() {
	local mime_type

	if [[ ! -f /usr/share/applications/firefox.desktop ]]; then
		warn "firefox.desktop not found; skipping default browser setup."
		return 0
	fi

	step "Setting Firefox as the default browser for this user..."
	for mime_type in \
		application/xhtml+xml \
		text/html \
		x-scheme-handler/http \
		x-scheme-handler/https; do
		xdg-mime default firefox.desktop "$mime_type"
	done
}

# Enables the SYSTEM D-Bus and confirms it is actually running. greetd and
# elogind depend on it, so we refuse to continue if it does not come up.
# Note: this is only the system bus. The per-login session bus (needed by
# Flatpak and desktop apps) is created by dbus-run-session in the greetd
# command, see configure_greetd().
# Sets DBUS_LINK_CREATED (1 if this run enabled it for the first time).
enable_dbus() {
	step "Enabling the system D-Bus service..."
	sudo mkdir -p "$SV_ENABLED_DIR"
	# "|| die" keeps the generic ERR trap quiet: enable_service already printed
	# the specific reason, so one clear stop message is enough.
	enable_service dbus || die "could not enable the dbus service; see the message above."
	DBUS_LINK_CREATED="$SERVICE_LINK_CREATED"

	step "Waiting for the system D-Bus to start..."
	if ! wait_for_supervisor dbus; then
		die "runit did not pick up the dbus service within 15 seconds; greetd was not enabled."
	fi
	if ! sudo sv -w 10 up dbus || ! sudo sv check dbus >/dev/null; then
		die "D-Bus did not start successfully; greetd was not enabled."
	fi
	if ! wait_for_dbus_socket; then
		die "dbus is marked as running but /run/dbus/system_bus_socket does not exist; greetd was not enabled. Inspect it with: sudo sv status dbus"
	fi
	ok "System D-Bus is running."
}

# Enables the polkit daemon (polkitd). Desktop apps and Flatpak ask it whether
# an action is allowed. It talks over the system D-Bus, so it runs after
# enable_dbus(). A failure here only warns: the desktop still works, just
# without polkit-based authorization.
enable_polkit() {
	step "Enabling the polkit service..."
	enable_service polkitd || warn "could not enable polkitd; polkit-based authorization will not work until it is enabled."
}

# Enables greetd WITHOUT starting it now. Logging in right after the system
# D-Bus and greetd were enabled fails (MangoWM aborts with "couldn't create a
# backend"); after a reboot it works. The Void handbook also notes that
# enabling D-Bus may need a reboot. So the service is linked (it starts at the
# next boot) but kept stopped until then.
#
# How: runsv only looks for a file named "down" when it starts supervising a
# service. We create it before linking, wait until the supervisor is up, and
# remove it again. The service stays stopped for this boot, and because the
# file is gone, it starts normally at the next one.
# Sets GREETD_LINK_CREATED (1 if this run created the link).
enable_greetd() {
	local down_file="$SV_SOURCE_DIR/greetd/down"

	# Another display manager is enabled: leave greetd alone. The reason is
	# explained in print_summary(), which runs after this function.
	if [[ -n "$OTHER_DM_ENABLED" ]]; then
		return 0
	fi

	if [[ ! -d "$SV_SOURCE_DIR/greetd" ]]; then
		die "the greetd runit service was not found in $SV_SOURCE_DIR; check the greetd package."
	fi

	# Already linked (for example, on a re-run): nothing to hold back.
	if [[ -e "$SV_ENABLED_DIR/greetd" ]]; then
		enable_service greetd || die "could not enable the greetd service; see the message above."
		return 0
	fi

	step "Enabling greetd (it will start at the next boot)..."
	sudo touch "$down_file"

	if ! enable_service greetd; then
		sudo rm -f "$down_file"
		die "could not enable the greetd service; see the message above."
	fi
	GREETD_LINK_CREATED=1

	# Remove the "down" file again whatever happens next: a leftover would
	# stop greetd from ever starting at boot. If runit never picked the service
	# up, undo the link too: without "down", a late pickup would start greetd
	# right now, which is exactly what we are avoiding.
	if ! wait_for_supervisor greetd; then
		sudo rm -f "$SV_ENABLED_DIR/greetd" "$down_file"
		die "runit did not pick up the greetd service within 15 seconds; nothing was left enabled. Run the installer again."
	fi
	sudo rm -f "$down_file"
	ok "greetd is enabled and stays stopped until you reboot."
}

print_summary() {
	info ""
	ok "Setup complete."

	if [[ -n "$OTHER_DM_ENABLED" ]]; then
		warn "another display manager is already enabled ($OTHER_DM_ENABLED), so greetd was NOT enabled."
		info "To switch: sudo rm $SV_ENABLED_DIR/$OTHER_DM_ENABLED, then run this installer again."
	elif [[ "$GREETD_LINK_CREATED" -eq 1 || "$DBUS_LINK_CREATED" -eq 1 ]]; then
		note "The graphical login is not started now on purpose: it only works reliably after a restart."
		blue "Reboot your system to finish the setup:"
		violet "  sudo reboot"
		blue "After the reboot, type your username and password at the login screen: MangoWM starts automatically, with a D-Bus session bus."
	else
		info "Everything was already set up; no reboot is needed."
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
	resolve_mango_command
	configure_greetd
	set_default_browser

	enable_dbus
	enable_polkit
	enable_greetd
	print_summary
}

main "$@"
