#!/bin/sh

set -f

LOCK_DIR="/var/lock/networkplus-wifi"
BACKUP_DIR=""

get_radios() {
	local radio band disabled

	for radio in $(uci show wireless | sed -n 's/^wireless\.\(.*\)=wifi-device$/\1/p'); do

		band="$(uci -q get "wireless.$radio.band")"
		disabled="$(uci -q get "wireless.$radio.disabled")"

		case "$band" in
			2g|5g|6g)
				;;
			*)
				continue
				;;
		esac

		echo "$radio $band ${disabled:-0}"

	done
}

get_configured_subnets() {
	local section addresses mask address prefix

	for section in $(uci show network | sed -n 's/^network\.\([^.=]*\)=[^=]*$/\1/p'); do

		addresses="$(uci -q get "network.$section.ipaddr")"
		mask="$(uci -q get "network.$section.netmask")"

		for address in $addresses; do

			case "$address" in
				*:*)
					continue
					;;

				*/*)
					echo "$address"
					;;

				*.*)
					if [ -n "$mask" ]; then

						prefix="$(echo "$mask" | awk -F. '
							{
								bits = 0

								for (i = 1; i <= 4; i++) {
									n = $i

									while (n > 0) {
										bits += n % 2
										n = int(n / 2)
									}
								}

								print bits
							}
						')"

						echo "$address/$prefix"

					else

						echo "$address/32"

					fi
					;;
			esac

		done

		addresses="$(uci -q get "network.$section.addresses") $(uci -q get "network.$section.allowed_ips")"

		for address in $addresses; do
			case "$address" in
				*:*)
					continue
					;;
				0.0.0.0/0)
					continue
					;;
				*.*)
					echo "$address"
					;;
			esac
		done

	done
}

get_subnet() {
	local start subnet routes

	case "$1" in
		guest)	start=50 ;;
		kids)	start=60 ;;
		*)	return 1 ;;
	esac

	routes="$(
		ip -4 route show table all |
			awk '$1 ~ /^[0-9]+\./ && $1 != "0.0.0.0/0" {print $1}'

		get_configured_subnets
	)"

	while [ "$start" -le 254 ]; do

		subnet="192.168.$start.0/24"

		if printf '%s\n' "$routes" | awk -v subnet="$subnet" '

			function ipnum(ip, a) {
				split(ip, a, ".")
				return a[1]*16777216+a[2]*65536+a[3]*256+a[4]
			}

			BEGIN {
				split(subnet, s, "/")
				first = ipnum(s[1])
				last = first + 255
			}

			NF {
				split($1, r, "/")
				prefix = (r[2] == "" ? 32 : r[2])

				if (prefix < 0 || prefix > 32)
					next

				size = 2^(32-prefix)
				begin = int(ipnum(r[1])/size)*size
				end = begin + size - 1

				if (first <= end && last >= begin)
					conflict = 1
			}

			END {
				exit conflict
			}

		'; then

			echo "192.168.$start.1"
			return 0

		fi

		start=$((start + 1))

	done

	return 1
}

check_pending_changes() {
	local config

	for config in network wireless dhcp firewall; do
		if [ -n "$(uci changes "$config")" ]; then
			echo "Error: Pending changes in $config"
			return 1
		fi
	done

	return 0
}

revert_changes() {
	local config

	for config in network wireless dhcp firewall; do
		uci revert "$config"
	done
}

enable_radio() {
	local radio iface disabled

	radio="$1"
	disabled="$(uci -q get "wireless.$radio.disabled")"

	[ "$disabled" = "1" ] || return 0

	for iface in $(uci show wireless | sed -n 's/^wireless\.\(.*\)=wifi-iface$/\1/p'); do

		[ "$(uci -q get "wireless.$iface.device")" = "$radio" ] || continue

		uci set "wireless.$iface.disabled=1" || return 1

	done

	uci set "wireless.$radio.disabled=0"
}

get_guest_interfaces() {
	local section

	for section in $(uci show wireless | sed -n 's/^wireless\.\(np_guest_[^.=]*\)=wifi-iface$/\1/p'); do

		[ "$(uci -q get "wireless.$section.network")" = "np_guest" ] || continue

		echo "$section"

	done
}

get_guest_status() {
	local section ssid radio ip running

	. /usr/share/libubox/jshn.sh

	json_init

	if ! uci -q get network.np_guest >/dev/null; then

		json_add_boolean "exists" 0
		json_add_boolean "active" 0
		json_dump

		return 0

	fi

	ip="$(uci -q get network.np_guest.ipaddr)"

	running="$(ubus call network.interface.np_guest status 2>/dev/null |
		jsonfilter -e '@.up')"

	json_add_boolean "exists" 1
	json_add_string "ipaddr" "$ip"

	if [ "$running" = "true" ]; then
		json_add_boolean "active" 1
	else
		json_add_boolean "active" 0
	fi

	ssid=""

	for section in $(get_guest_interfaces); do
		ssid="$(uci -q get "wireless.$section.ssid")"
		break
	done

	json_add_string "ssid" "$ssid"

	json_add_array "radios"

	for section in $(get_guest_interfaces); do

		radio="$(uci -q get "wireless.$section.device")"
		json_add_string "" "$radio"

	done

	json_close_array

	json_dump
}

configure_guest() {
	local ssid password radios ip radio band section

	ssid="$1"
	password="$2"
	radios="$3"
	ip="$4"

	# Bridge

	uci set network.np_guest_dev=device || return 1
	uci set network.np_guest_dev.name='br-np-guest' || return 1
	uci set network.np_guest_dev.type='bridge' || return 1
	uci set network.np_guest_dev.bridge_empty='1' || return 1

	# Network interface

	uci set network.np_guest=interface || return 1
	uci set network.np_guest.proto='static' || return 1
	uci set network.np_guest.device='br-np-guest' || return 1
	uci set "network.np_guest.ipaddr=$ip" || return 1
	uci set network.np_guest.netmask='255.255.255.0' || return 1
	uci set network.np_guest.delegate='0' || return 1

	# DHCP

	uci set dhcp.np_guest=dhcp || return 1
	uci set dhcp.np_guest.interface='np_guest' || return 1
	uci set dhcp.np_guest.start='100' || return 1
	uci set dhcp.np_guest.limit='150' || return 1
	uci set dhcp.np_guest.leasetime='12h' || return 1
	uci set dhcp.np_guest.dhcpv4='server' || return 1
	uci set dhcp.np_guest.dhcpv6='disabled' || return 1
	uci set dhcp.np_guest.ra='disabled' || return 1
	uci set dhcp.np_guest.ndp='disabled' || return 1

	# Firewall zone

	uci set firewall.np_guest=zone || return 1
	uci set firewall.np_guest.name='np_guest' || return 1
	uci add_list firewall.np_guest.network='np_guest' || return 1
	uci set firewall.np_guest.input='REJECT' || return 1
	uci set firewall.np_guest.output='ACCEPT' || return 1
	uci set firewall.np_guest.forward='REJECT' || return 1

	# Allow DHCP

	uci set firewall.np_guest_dhcp=rule || return 1
	uci set firewall.np_guest_dhcp.name='Network+ Guest DHCP' || return 1
	uci set firewall.np_guest_dhcp.src='np_guest' || return 1
	uci set firewall.np_guest_dhcp.proto='udp' || return 1
	uci set firewall.np_guest_dhcp.dest_port='67' || return 1
	uci set firewall.np_guest_dhcp.family='ipv4' || return 1
	uci set firewall.np_guest_dhcp.target='ACCEPT' || return 1

	# Allow DNS

	uci set firewall.np_guest_dns=rule || return 1
	uci set firewall.np_guest_dns.name='Network+ Guest DNS' || return 1
	uci set firewall.np_guest_dns.src='np_guest' || return 1
	uci set firewall.np_guest_dns.proto='tcp udp' || return 1
	uci set firewall.np_guest_dns.dest_port='53' || return 1
	uci set firewall.np_guest_dns.family='ipv4' || return 1
	uci set firewall.np_guest_dns.target='ACCEPT' || return 1

	# Block private networks on WAN

	uci set firewall.np_guest_private=rule || return 1
	uci set firewall.np_guest_private.name='Network+ Guest Block Private' || return 1
	uci set firewall.np_guest_private.src='np_guest' || return 1
	uci set firewall.np_guest_private.dest='wan' || return 1
	uci set firewall.np_guest_private.family='ipv4' || return 1
	uci set firewall.np_guest_private.proto='all' || return 1
	uci add_list firewall.np_guest_private.dest_ip='10.0.0.0/8' || return 1
	uci add_list firewall.np_guest_private.dest_ip='172.16.0.0/12' || return 1
	uci add_list firewall.np_guest_private.dest_ip='192.168.0.0/16' || return 1
	uci add_list firewall.np_guest_private.dest_ip='100.64.0.0/10' || return 1
	uci add_list firewall.np_guest_private.dest_ip='169.254.0.0/16' || return 1
	uci set firewall.np_guest_private.target='REJECT' || return 1

	# Allow IPv4 Internet access

	uci set firewall.np_guest_internet=rule || return 1
	uci set firewall.np_guest_internet.name='Network+ Guest Internet' || return 1
	uci set firewall.np_guest_internet.src='np_guest' || return 1
	uci set firewall.np_guest_internet.dest='wan' || return 1
	uci set firewall.np_guest_internet.family='ipv4' || return 1
	uci set firewall.np_guest_internet.proto='all' || return 1
	uci set firewall.np_guest_internet.target='ACCEPT' || return 1

	# Wireless interfaces

	for radio in $radios; do

		enable_radio "$radio" || return 1

		section="np_guest_$radio"
		band="$(uci -q get "wireless.$radio.band")"

		uci set "wireless.$section=wifi-iface" || return 1
		uci set "wireless.$section.device=$radio" || return 1
		uci set "wireless.$section.network=np_guest" || return 1
		uci set "wireless.$section.mode=ap" || return 1
		uci set "wireless.$section.ssid=$ssid" || return 1
		uci set "wireless.$section.key=$password" || return 1

		if [ "$band" = "6g" ]; then
			uci set "wireless.$section.encryption=sae" || return 1
		else
			uci set "wireless.$section.encryption=psk2" || return 1
		fi

		uci set "wireless.$section.isolate=1" || return 1
		uci set "wireless.$section.bridge_isolate=1" || return 1
		uci set "wireless.$section.disabled=0" || return 1

	done

	return 0
}

backup_config() {
	local config

	BACKUP_DIR="$(mktemp -d /tmp/networkplus.XXXXXX)" || return 1

	for config in network wireless dhcp firewall; do

		cp -p "/etc/config/$config" "$BACKUP_DIR/$config" || {
			rm -rf "$BACKUP_DIR"
			BACKUP_DIR=""
			return 1
		}

	done

	return 0
}

remove_backup() {
	if [ -n "$BACKUP_DIR" ]; then
		rm -rf "$BACKUP_DIR"
		BACKUP_DIR=""
	fi
}

restore_config() {
	local config failed

	failed=0

	if [ -z "$BACKUP_DIR" ]; then
		return 1
	fi

	revert_changes

	for config in network wireless dhcp firewall; do
		cp -p "$BACKUP_DIR/$config" "/etc/config/$config" || failed=1
	done

	if [ "$failed" = "1" ]; then
		echo "Error: Configuration restore failed"
		echo "Backup directory: $BACKUP_DIR"
		return 1
	fi

	/etc/init.d/network reload >/dev/null 2>&1 || failed=1
	/etc/init.d/firewall reload >/dev/null 2>&1 || failed=1
	/etc/init.d/dnsmasq restart >/dev/null 2>&1 || failed=1

	if [ "$failed" = "1" ]; then
		echo "Error: Failed to apply restored configuration"
		echo "Backup directory: $BACKUP_DIR"
		return 1
	fi

	remove_backup

	echo "Previous configuration restored"

	return 0
}

apply_config() {
	local operation config

	operation="$1"

	if ! fw4 check >/dev/null 2>&1; then
		revert_changes
		remove_backup
		echo "Error: Invalid firewall configuration"
		return 1
	fi

	for config in network dhcp firewall wireless; do

		if ! uci commit "$config"; then
			echo "Error: Failed to commit $config"
			restore_config
			return 1
		fi

	done

	# Load firewall rules before activating the guest network.

	if [ "$operation" = "create" ]; then

		if ! /etc/init.d/firewall reload >/dev/null 2>&1; then
			echo "Error: Failed to reload firewall"
			restore_config
			return 1
		fi

	fi

	# Reload network and wireless configuration.

	if ! /etc/init.d/network reload >/dev/null 2>&1; then
		echo "Error: Failed to reload network"
		restore_config
		return 1
	fi

	# Reload firewall with the updated network interfaces.

	if ! /etc/init.d/firewall reload >/dev/null 2>&1; then
		echo "Error: Failed to reload firewall"
		restore_config
		return 1
	fi

	# Apply DHCP and DNS configuration.

	if ! /etc/init.d/dnsmasq restart >/dev/null 2>&1; then
		echo "Error: Failed to restart dnsmasq"
		restore_config
		return 1
	fi

	remove_backup

	return 0
}

create_guest() {
	local ssid password radios radio ip config section
	local ssid_length password_length

	ssid="$1"
	password="$2"
	radios="$3"

	ssid_length="$(printf '%s' "$ssid" | wc -c)"
	password_length="$(printf '%s' "$password" | wc -c)"

	if [ "$ssid_length" -lt 1 ] || [ "$ssid_length" -gt 32 ]; then
		echo "Error: Invalid SSID"
		return 1
	fi

	if [ "$password_length" -lt 8 ] || [ "$password_length" -gt 63 ]; then
		echo "Error: Password must be 8-63 bytes"
		return 1
	fi

	if printf '%s' "$ssid$password" | LC_ALL=C grep -q '[[:cntrl:]]'; then
		echo "Error: Invalid characters"
		return 1
	fi

	if [ -z "$radios" ]; then
		echo "Error: No radio selected"
		return 1
	fi

	check_pending_changes || return 1

	for config in network dhcp firewall; do

		if uci -q get "$config.np_guest" >/dev/null; then
			echo "Error: Guest network already exists"
			return 1
		fi

	done

	if uci -q get network.np_guest_dev >/dev/null; then
		echo "Error: Guest bridge already exists"
		return 1
	fi

	for section in dhcp dns private internet; do

		if uci -q get "firewall.np_guest_$section" >/dev/null; then
			echo "Error: Guest firewall rule already exists"
			return 1
		fi

	done

	for radio in $radios; do

		if ! get_radios | awk -v radio="$radio" '
			$1 == radio { found = 1 }
			END { exit !found }
		'; then
			echo "Error: Invalid radio"
			return 1
		fi

		if uci -q get "wireless.np_guest_$radio" >/dev/null; then
			echo "Error: Guest wireless interface already exists"
			return 1
		fi

	done

	ip="$(get_subnet guest)"

	if [ -z "$ip" ]; then
		echo "Error: No available subnet"
		return 1
	fi

	backup_config || {
		echo "Error: Failed to create configuration backup"
		return 1
	}

	if ! configure_guest "$ssid" "$password" "$radios" "$ip"; then

		revert_changes
		remove_backup

		echo "Error: Failed to configure guest network"

		return 1

	fi

	apply_config create || return 1

	echo "OK"
	echo "Guest network IP: $ip"
	echo "Configuration applied"

	return 0
}

delete_guest() {
	local section

	check_pending_changes || return 1

	if ! uci -q get network.np_guest >/dev/null; then
		echo "Error: Guest network does not exist"
		return 1
	fi

	backup_config || {
		echo "Error: Failed to create configuration backup"
		return 1
	}

	# Delete guest wireless interfaces.

	for section in $(get_guest_interfaces); do

		uci delete "wireless.$section" || {
			revert_changes
			remove_backup
			return 1
		}

	done

	# Delete guest DHCP configuration.

	uci -q delete dhcp.np_guest

	# Delete guest firewall rules and zone.

	uci -q delete firewall.np_guest_dhcp
	uci -q delete firewall.np_guest_dns
	uci -q delete firewall.np_guest_private
	uci -q delete firewall.np_guest_internet
	uci -q delete firewall.np_guest

	# Delete guest network and bridge.

	uci -q delete network.np_guest
	uci -q delete network.np_guest_dev

	apply_config delete || return 1

	echo "OK"
	echo "Guest network deleted"

	return 0
}

release_lock() {
	rmdir "$LOCK_DIR" 2>/dev/null
}

run_locked() {
	local result

	mkdir -p /var/lock || return 1

	if ! mkdir "$LOCK_DIR" 2>/dev/null; then
		echo "Error: Another Wi-Fi configuration operation is running"
		return 1
	fi

	trap 'release_lock' EXIT
	trap 'exit 1' HUP INT TERM

	"$@"
	result="$?"

	release_lock

	trap - EXIT HUP INT TERM

	return "$result"
}

case "$1" in
	radios)
		get_radios
		;;

	networks)
		get_configured_subnets | sort -u
		;;

	subnet)
		get_subnet "$2"
		;;

	status)
		case "$2" in
			guest)
				get_guest_status
				;;
			*)
				echo "Error: Invalid network type"
				exit 1
				;;
		esac
		;;

	create)
		case "$2" in
			guest)
				run_locked create_guest "$3" "$4" "$5"
				;;
			*)
				echo "Error: Invalid network type"
				exit 1
				;;
		esac
		;;

	delete)
		case "$2" in
			guest)
				run_locked delete_guest
				;;
			*)
				echo "Error: Invalid network type"
				exit 1
				;;
		esac
		;;

	*)
		echo "Usage:"
		echo "  $0 radios"
		echo "  $0 networks"
		echo "  $0 subnet {guest|kids}"
		echo "  $0 status guest"
		echo "  $0 create guest SSID PASSWORD RADIOS"
		echo "  $0 delete guest"
		exit 1
		;;
esac
