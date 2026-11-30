#!/bin/sh
# Network+ for OpenWrt
# Standalone uninstaller

set -e

STATE_DIR="/etc/networkplus-install"
MANIFEST="$STATE_DIR/manifest"
LOCK_FILE="/var/lock/networkplus.lock"

WIFI_SCRIPT="/usr/lib/networkplus/wifi-access.sh"
KIDS_SCRIPT="/usr/lib/networkplus/kids-access.sh"

CRON_FILE="/etc/crontabs/root"
CRON_JOB="* * * * * /bin/sh /usr/lib/networkplus/kids-scheduler.sh check"

log() {
	echo "[Network+] $*"
}

error() {
	echo "[Network+] ERROR: $*" >&2
	exit 1
}

[ "$(id -u)" = "0" ] || error "Root privileges required"
[ -f /etc/openwrt_release ] || error "OpenWrt required"
[ -f "$MANIFEST" ] || error "Network+ installation not found"

check_pending_changes() {
	local config

	for config in network wireless firewall dhcp networkplus; do
		[ -z "$(uci changes "$config")" ] ||
			error "Pending changes in $config"
	done
}

backup_config() {
	local config

	BACKUP_DIR="$STATE_DIR/uninstall-backup-$(date +%Y%m%d-%H%M%S)"

	mkdir -p "$BACKUP_DIR"
	chmod 700 "$BACKUP_DIR"

	for config in network wireless firewall dhcp networkplus; do
		if [ -f "/etc/config/$config" ]; then
			cp -p "/etc/config/$config" "$BACKUP_DIR/$config"
		fi
	done

	if [ -f "$CRON_FILE" ]; then
		cp -p "$CRON_FILE" "$BACKUP_DIR/crontab.root"
	fi

	if [ -d /etc/wireguard/networkplus ]; then
		cp -a /etc/wireguard/networkplus "$BACKUP_DIR/wireguard"
	fi

	log "Backup created: $BACKUP_DIR"
}

remove_schedule() {
	local tmp

	log "Removing Network+ scheduler"

	if [ -f "$CRON_FILE" ]; then
		tmp="$(mktemp /tmp/networkplus-cron.XXXXXX)"

		awk -v job="$CRON_JOB" '$0 != job' "$CRON_FILE" > "$tmp"

		cat "$tmp" > "$CRON_FILE"
		rm -f "$tmp"

		/etc/init.d/cron restart
	fi
}

remove_guest() {
	if [ "$(uci -q get networkplus.np_guest)" = "guest" ]; then

		log "Removing Guest Wi-Fi"

		sh "$WIFI_SCRIPT" delete guest ||
			error "Guest Wi-Fi removal failed"

	elif uci -q get network.np_guest >/dev/null; then

		error "Guest network ownership could not be verified"

	fi
}

remove_kids() {
	local network

	for network in $(uci -q show networkplus |
		sed -n 's/^networkplus\.\(np_kids[0-9][0-9]*\)=kids$/\1/p'); do

		log "Removing kids network: $network"

		sh "$KIDS_SCRIPT" delete "$network" ||
			error "Failed to remove $network"

	done
}

remove_wireguard() {
	local section

	if [ "$(uci -q get network.np_wg0.np_managed)" != "1" ]; then
		return 0
	fi

	[ "$(uci -q get network.np_wg0.proto)" = "wireguard" ] ||
		error "Invalid WireGuard interface"

	log "Removing Network+ WireGuard"

	for section in $(uci show network |
		sed -n 's/^network\.\(.*\)=wireguard_np_wg0$/\1/p'); do

		[ "$(uci -q get "network.$section.np_managed")" = "1" ] ||
			error "Unmanaged WireGuard peer: $section"

	done

	for section in np_wg np_wg_lan np_wg_port; do

		if uci -q get "firewall.$section" >/dev/null; then
			[ "$(uci -q get "firewall.$section.np_managed")" = "1" ] ||
				error "Unmanaged firewall section: $section"
		fi

	done

	ifdown np_wg0 || true

	for section in $(uci show network |
		sed -n 's/^network\.\(.*\)=wireguard_np_wg0$/\1/p'); do

		uci delete "network.$section"

	done

	uci delete network.np_wg0

	for section in np_wg np_wg_lan np_wg_port; do

		if uci -q get "firewall.$section" >/dev/null; then
			uci delete "firewall.$section"
		fi

	done
}

remove_remote_access() {
	local section name

	log "Removing Network+ remote access rules"

	while true; do

		section=""

		for rule in $(uci show firewall |
			sed -n 's/^firewall\.\(.*\)=rule$/\1/p'); do

			[ "$(uci -q get "firewall.$rule.np_managed")" = "1" ] ||
				continue

			[ "$(uci -q get "firewall.$rule.src")" = "wan" ] ||
				continue

			name="$(uci -q get "firewall.$rule.name")"

			case "$name" in
				Luci|SSH|Domoticz)
					section="$rule"
					break
					;;
			esac

		done

		[ -n "$section" ] || break

		uci delete "firewall.$section"

	done
}

remove_managed_config() (
	mkdir -p /var/lock

	exec 9>"$LOCK_FILE"

	flock -n 9 || error "Another Network+ operation is running"

	check_pending_changes

	remove_wireguard
	remove_remote_access

	if ! fw4 check >/dev/null 2>&1; then

		uci revert network
		uci revert firewall

		error "Invalid firewall configuration"

	fi

	uci commit network
	uci commit firewall

	/etc/init.d/firewall reload
	/etc/init.d/network reload
)

stop_services() {
	local service

	for service in networkplus networkplus-dns; do

		if [ -x "/etc/init.d/$service" ]; then

			log "Stopping service: $service"

			"/etc/init.d/$service" stop
			"/etc/init.d/$service" disable

		fi

	done
}

remove_files() {
	local file

	log "Removing installed Network+ files"

	while IFS= read -r file; do

		case "$file" in

			/etc/config/networkplus|\
			/etc/init.d/networkplus|\
			/etc/init.d/networkplus-dns|\
			/lib/upgrade/keep.d/networkplus-wireguard|\
			/usr/lib/networkplus/*|\
			/usr/libexec/rpcd/networkplus|\
			/usr/libexec/rpcd/networkplus-kids|\
			/usr/libexec/rpcd/networkplus-wifi|\
			/usr/libexec/rpcd/networkplus-personal|\
			/usr/libexec/rpcd/networkplus-wireguard|\
			/usr/libexec/rpcd/networkplus-wireguard-*.sh|\
			/usr/libexec/networkplus-wireguard-*.sh|\
			/usr/share/luci/menu.d/luci-app-networkplus.json|\
			/usr/share/luci/menu.d/networkplus-wireguard.json|\
			/usr/share/rpcd/acl.d/luci-app-networkplus*.json|\
			/usr/share/nftables.d/ruleset-pre/90-networkplus.nft|\
			/usr/lib/lua/luci/i18n/networkplus.hu.lmo|\
			/www/luci-static/resources/view/networkplus/*)

				rm -f "$file"

				log "Removed: $file"

				;;

			*)
				error "Unexpected manifest entry: $file"
				;;

		esac

	done < "$MANIFEST"
}

refresh_system() {

	log "Refreshing system configuration"

	if nft list table inet networkplus >/dev/null 2>&1; then
		nft delete table inet networkplus
	fi

	fw4 check

	/etc/init.d/firewall reload
	/etc/init.d/dnsmasq restart

	rm -f /tmp/luci-indexcache*
	rm -rf /tmp/luci-modulecache

	/etc/init.d/rpcd restart

}

# Uninstallation

log "Starting Network+ uninstallation"

check_pending_changes
backup_config

remove_schedule

remove_guest
remove_kids
remove_managed_config

stop_services

remove_files

refresh_system

if [ -d /etc/wireguard/networkplus ]; then
	rm -rf /etc/wireguard/networkplus
fi

rmdir /usr/lib/networkplus 2>/dev/null || true
rmdir /www/luci-static/resources/view/networkplus 2>/dev/null || true

rm -f "$MANIFEST"

log "Network+ successfully uninstalled"
log "Configuration backups retained in $STATE_DIR"
log "Dependency packages retained"
log "No reboot required"

exit 0
