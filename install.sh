#!/bin/sh
# Network+ for OpenWrt
# Standalone installer
# Supports opkg and apk

set -e

REPO="https://github.com/szelessavalapitvany/openwrt-networkplus"
BRANCH="main"

PACKAGES="kmod-wireguard wireguard-tools luci-proto-wireguard qrencode ddns-scripts luci-app-ddns jq"

STATE_DIR="/etc/networkplus-install"
MANIFEST="$STATE_DIR/manifest"
BACKUP_DIR="$STATE_DIR/backup"
INSTALLED_PACKAGES="$STATE_DIR/installed-packages"

TMP_DIR="$(mktemp -d /tmp/networkplus.XXXXXX)"

trap 'rm -rf "$TMP_DIR"' EXIT
trap 'exit 1' HUP INT TERM

log() {
	echo "[Network+] $*"
}

error() {
	echo "[Network+] ERROR: $*" >&2
	exit 1
}

# Root privileges

[ "$(id -u)" = "0" ] || error "Root privileges required"

# OpenWrt detection

[ -f /etc/openwrt_release ] || error "OpenWrt required"

# Package manager detection

if command -v apk >/dev/null 2>&1; then
	PKG_MANAGER="apk"
elif command -v opkg >/dev/null 2>&1; then
	PKG_MANAGER="opkg"
else
	error "No supported package manager found"
fi

log "Package manager: $PKG_MANAGER"

# Check installed packages

package_installed() {
	case "$PKG_MANAGER" in
		apk)
			apk info -e "$1" >/dev/null 2>&1
			;;
		opkg)
			opkg list-installed "$1" |
				grep -q "^$1 - "
			;;
	esac
}

# Record only explicitly requested packages absent before installation.
# Retain the ledger across upgrades, including partial package installs.

record_packages() {
	local package

	for package in "$@"; do
		if package_installed "$package"; then
			if ! grep -Fxq "$package" "$INSTALLED_PACKAGES"; then
				printf '%s\n' "$package" >> "$INSTALLED_PACKAGES" || error "Cannot record installed package: $package"
				log "Recorded installed package: $package"
			fi
		fi
	done
}

# Install missing packages

install_packages() {
	local package missing result

	missing=""

	for package in $PACKAGES; do
		if ! package_installed "$package"; then
			missing="$missing $package"
		fi
	done

	if ! command -v flock >/dev/null 2>&1; then
		missing="$missing flock"
	fi

	mkdir -p "$STATE_DIR" || error "Cannot create installation state"
	chmod 700 "$STATE_DIR"
	touch "$INSTALLED_PACKAGES" || error "Cannot create package ledger"
	chmod 600 "$INSTALLED_PACKAGES"

	if [ -z "$missing" ]; then
		log "All required packages are installed"
		return 0
	fi

	log "Installing:$missing"

	"$PKG_MANAGER" update || error "Package update failed"

	result=0
	case "$PKG_MANAGER" in
		apk)
			apk add $missing || result=$?
			;;
		opkg)
			opkg install $missing || result=$?
			;;
	esac

	record_packages $missing
	[ "$result" = 0 ] || error "Package installation failed"
}

# System requirements

check_system() {
	local cmd

	for cmd in uci ubus jsonfilter nft fw4 dnsmasq ip netstat flock; do
		command -v "$cmd" >/dev/null 2>&1 ||
			error "Required command not found: $cmd"
	done

	[ -d /www/luci-static/resources ] ||
		error "LuCI is not installed"

	[ -f /usr/share/libubox/jshn.sh ] ||
		error "Missing jshn library"

	[ -f /lib/functions.sh ] ||
		error "Missing OpenWrt functions library"
}

# Download repository

download_source() {
	log "Downloading Network+"

	wget -O "$TMP_DIR/networkplus.tar.gz" \
		"https://codeload.github.com/szelessavalapitvany/openwrt-networkplus/tar.gz/refs/heads/$BRANCH" ||
		error "Download failed"

	tar -xzf "$TMP_DIR/networkplus.tar.gz" -C "$TMP_DIR" ||
		error "Extraction failed"

	SOURCE_DIR="$TMP_DIR/openwrt-networkplus-$BRANCH/files"

	[ -d "$SOURCE_DIR" ] ||
		error "Invalid Network+ archive"
}

# Check file conflicts

check_conflicts() {
	local source relative destination

	find "$SOURCE_DIR" -type f > "$TMP_DIR/source-files"

	while IFS= read -r source; do

		relative="${source#$SOURCE_DIR/}"
		destination="/$relative"

		case "$relative" in
			etc/config/networkplus)
				continue
				;;
		esac

		if [ -e "$destination" ] || [ -L "$destination" ]; then

			if [ ! -f "$MANIFEST" ] ||
				! grep -Fxq "$destination" "$MANIFEST"; then

				error "Existing unmanaged file: $destination"

			fi

		fi

	done < "$TMP_DIR/source-files"
}

# Backup configuration

backup_config() {
	local config

	mkdir -p "$BACKUP_DIR"
	chmod 700 "$STATE_DIR" "$BACKUP_DIR"

	for config in network wireless firewall dhcp networkplus; do

		if [ -f "/etc/config/$config" ] &&
			[ ! -e "$BACKUP_DIR/$config" ]; then

			cp -p "/etc/config/$config" "$BACKUP_DIR/$config"

		fi

	done

	if [ -f /etc/crontabs/root ] &&
		[ ! -e "$BACKUP_DIR/crontab.root" ]; then

		cp -p /etc/crontabs/root "$BACKUP_DIR/crontab.root"

	fi
}

# Install Network+ files

install_files() {
	local source relative destination

	log "Installing Network+ files"

	touch "$MANIFEST"

	while IFS= read -r source; do

		relative="${source#$SOURCE_DIR/}"
		destination="/$relative"

		case "$relative" in

			etc/uci-defaults/*)
				continue
				;;

			etc/config/networkplus)

				if [ -f "$destination" ]; then

					log "Keeping existing configuration: $destination"
					continue

				fi
				;;

		esac

		mkdir -p "$(dirname "$destination")"

		cp -p "$source" "$destination"

		chown root:root "$destination"

		# Set permissions independently of GitHub file modes

		case "$relative" in
			etc/init.d/*|\
			usr/lib/networkplus/*.sh|\
			usr/libexec/rpcd/networkplus|\
			usr/libexec/rpcd/networkplus-kids|\
			usr/libexec/rpcd/networkplus-wifi|\
			usr/libexec/rpcd/networkplus-wireguard)
				chmod 755 "$destination"
				;;
			*)
				chmod 644 "$destination"
				;;
		esac

		if ! grep -Fxq "$destination" "$MANIFEST"; then
			printf '%s\n' "$destination" >> "$MANIFEST"
		fi

		log "Installed: $destination"

	done < "$TMP_DIR/source-files"
}

# Initialize Network+ services

initialize_services() {

	log "Initializing Network+"

	sh "$SOURCE_DIR/etc/uci-defaults/98-networkplus" ||
		error "Network+ initialization failed"

	/etc/init.d/cron restart ||
		error "Cron restart failed"

	fw4 check ||
		error "Firewall configuration check failed"

	/etc/init.d/firewall reload ||
		error "Firewall reload failed"

	/etc/init.d/networkplus-dns restart ||
		error "Network+ DNS startup failed"

	/etc/init.d/networkplus restart ||
		error "Network+ firewall startup failed"

	rm -f /tmp/luci-indexcache*
	rm -rf /tmp/luci-modulecache

	/etc/init.d/rpcd restart ||
		error "RPCD restart failed"

}

# Installation

log "Starting Network+ installation"

download_source

check_conflicts

install_packages

check_system

backup_config

install_files

initialize_services

log "Installation completed successfully"
log "The router will reboot to activate all Network+ components"
log "After reboot, open LuCI and select Network+"
log "WireGuard VPN can be initialized manually from LuCI"
log "Rebooting in 5 seconds..."

rm -rf "$TMP_DIR"

sync

sleep 5

reboot

exit 0
