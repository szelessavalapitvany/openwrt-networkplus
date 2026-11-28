#!/bin/sh

set -f

. /usr/share/libubox/jshn.sh

WIFI_SCRIPT="/usr/lib/networkplus/wifi-access.sh"
FIREWALL_SCRIPT="/usr/lib/networkplus/kids-firewall.sh"
REMOTE_SCRIPT="/usr/lib/networkplus/remote-access.sh"
LOCK_FILE="/var/lock/networkplus.lock"
DNS_SERVICE="/etc/init.d/networkplus-dns"
PROFILES_SCRIPT="/usr/lib/networkplus/kids-profiles.sh"

BACKUP_DIR=""

get_profiles() {
	local section name builtin wifi internet lan domoticz filter

	json_init
	json_add_array "profiles"

	for section in $(uci show networkplus | sed -n 's/^networkplus\.\(.*\)=profile$/\1/p'); do

		case "$section" in
			disabled|full|domoticz) ;;
			*) continue ;;
		esac

		name="$(uci -q get "networkplus.$section.name")"
		builtin="$(uci -q get "networkplus.$section.builtin")"
		wifi="$(uci -q get "networkplus.$section.wifi")"
		internet="$(uci -q get "networkplus.$section.internet")"
		lan="$(uci -q get "networkplus.$section.lan")"
		domoticz="$(uci -q get "networkplus.$section.domoticz")"
		filter="$(uci -q get "networkplus.$section.filter")"

		json_add_object ""

		json_add_string "id" "$section"
		json_add_string "name" "$name"
		json_add_boolean "builtin" "${builtin:-0}"
		json_add_boolean "wifi" "${wifi:-0}"
		json_add_string "internet" "${internet:-none}"
		json_add_string "lan" "${lan:-none}"
		json_add_boolean "domoticz" "${domoticz:-0}"
		json_add_string "filter" "${filter:-none}"

		json_close_object

	done

	json_close_array
	json_dump
}

get_networks() {
	uci show networkplus |
		sed -n 's/^networkplus\.\(np_kids[0-9][0-9]*\)=kids$/\1/p'
}

valid_network() {
	case "$1" in
		np_kids[0-9]*)
			;;
		*)
			return 1
			;;
	esac

	case "${1#np_kids}" in
		''|*[!0-9]*)
			return 1
			;;
	esac

	[ "$(uci -q get "networkplus.$1")" = "kids" ]
}

valid_profile() {
	[ "$1" = "failsafe" ] && return 0
	case "$1" in
		''|*[!a-zA-Z0-9_]*) return 1 ;;
	esac

	[ "$(uci -q get "networkplus.$1")" = "profile" ] || return 1

	[ "$(uci -q get "networkplus.$1.hidden")" != "1" ] || return 1

	case "$(uci -q get "networkplus.$1.port_filter")" in
		''|none|blacklist|whitelist) ;;
		*) return 1 ;;
	esac

	# Supported DNS filtering modes.
	case "$(uci -q get "networkplus.$1.url_filter")" in
		''|none|blacklist|whitelist) return 0 ;;
		*) return 1 ;;
	esac
}

get_interfaces() {
	local network section

	network="$1"

	for section in $(uci show wireless | sed -n 's/^wireless\.\(.*\)=wifi-iface$/\1/p'); do

		case "$section" in
			"${network}_"*)
				;;
			*)
				continue
				;;
		esac

		[ "$(uci -q get "wireless.$section.network")" = "$network" ] || continue

		echo "$section"

	done
}

get_status() {
	local network section ssid ip profile radio wifi

	json_init
	json_add_array "networks"

	for network in $(get_networks); do

		ssid="$(uci -q get "networkplus.$network.ssid")"
		ip="$(uci -q get "network.$network.ipaddr")"
		profile="$(uci -q get "networkplus.$network.active_profile")"
		wifi="$(uci -q get "networkplus.$profile.wifi")"
		if [ "$profile" = "failsafe" ] || ! valid_profile "$profile"; then
			wifi=0
		fi

		json_add_object ""

		json_add_string "id" "$network"
		json_add_string "ssid" "$ssid"
		json_add_string "ipaddr" "$ip"
		json_add_string "profile" "$profile"
		json_add_boolean "wifi" "${wifi:-0}"

		json_add_array "radios"

		for section in $(get_interfaces "$network"); do

			radio="$(uci -q get "wireless.$section.device")"
			json_add_string "" "$radio"

		done

		json_close_array
		json_close_object

	done

	json_close_array
	json_dump
}

get_details() {
	local network section ssid password radio

	network="$1"

	valid_network "$network" || {

		echo "Error: Invalid network"
		return 1

	}

	ssid="$(uci -q get "networkplus.$network.ssid")"
	password=""

	for section in $(get_interfaces "$network"); do

		password="$(uci -q get "wireless.$section.key")"
		break

	done

	json_init

	json_add_string "id" "$network"
	json_add_string "ssid" "$ssid"
	json_add_string "password" "$password"

	json_add_array "radios"

	for section in $(get_interfaces "$network"); do

		radio="$(uci -q get "wireless.$section.device")"
		json_add_string "" "$radio"

	done

	json_close_array

	json_dump
}

get_next_id() {
	local number network config conflict

	number=1

	while [ "$number" -le 999 ]; do

		network="np_kids$number"
		conflict=0

		for config in network dhcp firewall networkplus; do

			if uci -q get "$config.$network" >/dev/null; then
				conflict=1
			fi

		done

		if uci -q get "network.${network}_dev" >/dev/null; then
			conflict=1
		fi

		if [ -n "$(uci show wireless | sed -n "/^wireless\.${network}_[^.=]*=wifi-iface$/p")" ]; then
			conflict=1
		fi

		if [ "$conflict" = "0" ]; then

			echo "$network"
			return 0

		fi

		number=$((number + 1))

	done

	return 1
}

check_pending_changes() {
	local config

	for config in network wireless dhcp firewall networkplus; do

		if [ -n "$(uci changes "$config")" ]; then

			echo "Error: Pending changes in $config"
			return 1

		fi

	done

	return 0
}

revert_changes() {
	local config

	for config in network wireless dhcp firewall networkplus; do
		uci revert "$config"
	done
}

backup_config() {
	local config

	BACKUP_DIR="$(mktemp -d /tmp/networkplus-kids.XXXXXX)" || return 1

	chmod 700 "$BACKUP_DIR"

	for config in network wireless dhcp firewall networkplus; do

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

	[ -n "$BACKUP_DIR" ] || return 1

	revert_changes

	for config in network wireless dhcp firewall networkplus; do

		cp -p "$BACKUP_DIR/$config" "/etc/config/$config" || failed=1

	done

	if [ "$failed" = "1" ]; then

		echo "Error: Configuration restore failed"
		echo "Backup directory: $BACKUP_DIR"

		return 1

	fi

	/etc/init.d/firewall reload >/dev/null 2>&1 || failed=1
	sh "$FIREWALL_SCRIPT" apply >/dev/null 2>&1 || failed=1

	if [ "$failed" = "0" ]; then

		/etc/init.d/network reload >/dev/null 2>&1 || failed=1
		/etc/init.d/firewall reload >/dev/null 2>&1 || failed=1
		/etc/init.d/dnsmasq restart >/dev/null 2>&1 || failed=1
		"$DNS_SERVICE" restart >/dev/null 2>&1 || failed=1
		check_dns_instances || failed=1
		sh "$FIREWALL_SCRIPT" apply >/dev/null 2>&1 || failed=1

	fi

	if [ "$failed" = "1" ]; then

		echo "Error: Failed to apply restored configuration"
		echo "Backup directory: $BACKUP_DIR"

		return 1

	fi

	remove_backup

	echo "Previous configuration restored"

	return 0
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

configure_network() {
	local network ssid password radios ip
	local bridge radio section band

	network="$1"
	ssid="$2"
	password="$3"
	radios="$4"
	ip="$5"

	bridge="br-${network//_/-}"

	# Network+ configuration

	uci set "networkplus.$network=kids" || return 1
	uci set "networkplus.$network.ssid=$ssid" || return 1
	uci set "networkplus.$network.active_profile=failsafe" || return 1
	uci set "networkplus.$network.default_profile=full" || return 1
	# Default weekly schedule

	local day

	for day in mon tue wed thu fri sat sun; do
		uci add_list "networkplus.$network.schedule_$day=0:full" || return 1
	done

	# Bridge

	uci set "network.${network}_dev=device" || return 1
	uci set "network.${network}_dev.name=$bridge" || return 1
	uci set "network.${network}_dev.type=bridge" || return 1
	uci set "network.${network}_dev.bridge_empty=1" || return 1

	# Network interface

	uci set "network.$network=interface" || return 1
	uci set "network.$network.proto=static" || return 1
	uci set "network.$network.device=$bridge" || return 1
	uci set "network.$network.ipaddr=$ip" || return 1
	uci set "network.$network.netmask=255.255.255.0" || return 1
	uci set "network.$network.delegate=0" || return 1

	# DHCP

	uci set "dhcp.$network=dhcp" || return 1
	uci set "dhcp.$network.interface=$network" || return 1
	uci set "dhcp.$network.start=100" || return 1
	uci set "dhcp.$network.limit=150" || return 1
	uci set "dhcp.$network.leasetime=12h" || return 1
	uci set "dhcp.$network.dhcpv4=server" || return 1
	uci set "dhcp.$network.dhcpv6=disabled" || return 1
	uci set "dhcp.$network.ra=disabled" || return 1
	uci set "dhcp.$network.ndp=disabled" || return 1

	# Firewall zone

	uci set "firewall.$network=zone" || return 1
	uci set "firewall.$network.name=$network" || return 1
	uci add_list "firewall.$network.network=$network" || return 1
	uci set "firewall.$network.input=REJECT" || return 1
	uci set "firewall.$network.output=ACCEPT" || return 1
	uci set "firewall.$network.forward=REJECT" || return 1

	# Wireless interfaces

	for radio in $radios; do

		enable_radio "$radio" || return 1

		section="${network}_${radio}"
		band="$(uci -q get "wireless.$radio.band")"

		uci set "wireless.$section=wifi-iface" || return 1
		uci set "wireless.$section.device=$radio" || return 1
		uci set "wireless.$section.network=$network" || return 1
		uci set "wireless.$section.mode=ap" || return 1
		uci set "wireless.$section.ssid=$ssid" || return 1
		uci set "wireless.$section.key=$password" || return 1

		if [ "$band" = "6g" ]; then

			uci set "wireless.$section.encryption=sae" || return 1

		else

			uci set "wireless.$section.encryption=psk2" || return 1

		fi

		uci set "wireless.$section.isolate=0" || return 1
		uci set "wireless.$section.bridge_isolate=0" || return 1

		# Keep disabled until the initial profile is configured

		uci set "wireless.$section.disabled=1" || return 1

	done

	return 0
}

valid_port() {
	case "$1" in
		''|*[!0-9]*)
			return 1
			;;
	esac

	[ "$1" -ge 1 ] && [ "$1" -le 65535 ]
}

get_safe_domoticz_port() {
	local domoticz_port luci_port ssh_port

	domoticz_port="$(sh "$REMOTE_SCRIPT" port domoticz 2>/dev/null)"
	luci_port="$(sh "$REMOTE_SCRIPT" port luci 2>/dev/null)"
	ssh_port="$(sh "$REMOTE_SCRIPT" port ssh 2>/dev/null)"

	valid_port "$domoticz_port" || return 1
	valid_port "$luci_port" || return 1
	valid_port "$ssh_port" || return 1

	[ "$domoticz_port" != "$luci_port" ] || return 1
	[ "$domoticz_port" != "$ssh_port" ] || return 1

	echo "$domoticz_port"
}

remove_firewall_rules() {
	local network suffix section

	network="$1"

	for suffix in dhcp dns domoticz wan lan; do

		section="${network}_${suffix}"

		if uci -q get "firewall.$section" >/dev/null; then
			uci delete "firewall.$section" || return 1
		fi

	done

	for section in $(uci show firewall | sed -n "s/^firewall\.\(${network}_port[0-9][0-9]*\)=rule$/\1/p"); do
		uci delete "firewall.$section" || return 1
	done

	return 0
}

add_firewall_rule() {
	local section network name proto port

	section="$1"
	network="$2"
	name="$3"
	proto="$4"
	port="$5"

	uci set "firewall.$section=rule" || return 1
	uci set "firewall.$section.name=$name" || return 1
	uci set "firewall.$section.src=$network" || return 1
	uci set "firewall.$section.family=ipv4" || return 1
	uci set "firewall.$section.proto=$proto" || return 1
	uci set "firewall.$section.dest_port=$port" || return 1
	uci set "firewall.$section.target=ACCEPT" || return 1

	return 0
}

add_forwarding() {
	local section network destination

	section="$1"
	network="$2"
	destination="$3"

	uci set "firewall.$section=forwarding" || return 1
	uci set "firewall.$section.src=$network" || return 1
	uci set "firewall.$section.dest=$destination" || return 1
	uci set "firewall.$section.family=ipv4" || return 1

	return 0
}

add_whitelist_rules() {
	local network profile rule destination protocol ports first last index section

	network="$1"
	profile="$2"
	index=0

	for rule in $(uci -q get "networkplus.$profile.port_list"); do
		destination="${rule%%:*}"
		rule="${rule#*:}"
		protocol="${rule%%:*}"
		ports="${rule#*:}"

		case "$destination" in
			router|lan) ;;
			internet) destination=wan ;;
			*) return 1 ;;
		esac

		case "$protocol" in
			tcp|udp) ;;
			both) protocol="tcp udp" ;;
			*) return 1 ;;
		esac

		case "$ports" in
			*-*)
				first="${ports%%-*}"
				last="${ports#*-}"
				valid_port "$first" || return 1
				valid_port "$last" || return 1
				[ "$first" -le "$last" ] || return 1
				;;
			*) valid_port "$ports" || return 1 ;;
		esac

		index=$((index + 1))
		section="${network}_port${index}"

		add_firewall_rule "$section" "$network" "Network+ $network port $index" "$protocol" "$ports" || return 1

		if [ "$destination" != "router" ]; then
			uci set "firewall.$section.dest=$destination" || return 1
		fi
	done

	return 0
}

configure_profile() {
	local network profile
	local wifi internet lan domoticz mode dns_mode dns_port network_id
	local section radio disabled port

	network="$1"
	profile="$2"

	if [ "$profile" = "failsafe" ]; then
		wifi=0
		internet=none
		lan=none
		domoticz=0
		mode=none
		dns_mode=none
	else
		wifi="$(uci -q get "networkplus.$profile.wifi")"
		internet="$(uci -q get "networkplus.$profile.internet")"
		lan="$(uci -q get "networkplus.$profile.lan")"
		domoticz="$(uci -q get "networkplus.$profile.domoticz")"

		mode="$(uci -q get "networkplus.$profile.port_filter")"
		case "$mode" in
			''|none|blacklist|whitelist) ;;
			*) return 1 ;;
		esac

		dns_mode="$(uci -q get "networkplus.$profile.url_filter")"
		case "$dns_mode" in
			''|none) dns_mode=none ;;
			blacklist|whitelist) ;;
			*) return 1 ;;
		esac
	fi

	remove_firewall_rules "$network" || return 1

	if [ "$wifi" = "1" ]; then

		# DHCP

		add_firewall_rule \
			"${network}_dhcp" \
			"$network" \
			"Network+ $network DHCP" \
			udp \
			67 || return 1

		uci set "firewall.${network}_dhcp.src_port=68" || return 1

		# DNS (filtered traffic is DNATed before fw4 input).

		if [ "$dns_mode" != "none" ]; then

			network_id="${network#np_kids}"
			case "$network_id" in
				''|0*|*[!0-9]*) return 1 ;;
			esac
			[ "$network_id" -le 999 ] || return 1
			dns_port=$((10500 + network_id))

			add_firewall_rule \
				"${network}_dns" \
				"$network" \
				"Network+ $network filtered DNS" \
				"tcp udp" \
				"$dns_port" || return 1

		elif [ "$internet" = "all" ]; then

			add_firewall_rule \
				"${network}_dns" \
				"$network" \
				"Network+ $network DNS" \
				"tcp udp" \
				53 || return 1

		fi

		# Internet

		if [ "$internet" = "all" ] && [ "$mode" != "whitelist" ]; then

			add_forwarding "${network}_wan" "$network" wan || return 1

		fi

		# Local network

		if [ "$lan" = "all" ] && [ "$mode" != "whitelist" ]; then

			add_forwarding \
				"${network}_lan" \
				"$network" \
				lan || return 1

		fi

		# Domoticz

		if [ "$domoticz" = "1" ] && [ "$mode" != "whitelist" ]; then

			if port="$(get_safe_domoticz_port)"; then
				add_firewall_rule \
					"${network}_domoticz" \
					"$network" \
					"Network+ $network Domoticz" \
					tcp \
					"$port" || return 1
			fi

		fi

		if [ "$mode" = "whitelist" ]; then
			add_whitelist_rules "$network" "$profile" || return 1
		fi

		disabled=0

	else

		disabled=1

	fi

	# Wireless state

	for section in $(get_interfaces "$network"); do

		if [ "$disabled" = "0" ]; then

			radio="$(uci -q get "wireless.$section.device")"

			enable_radio "$radio" || return 1

		fi

		uci set "wireless.$section.disabled=$disabled" || return 1

	done

	uci set "networkplus.$network.active_profile=$profile" || return 1

	return 0
}

check_dns_instances() {
	local network profile wifi mode network_id port ipaddr attempt sockets

	for network in $(get_networks); do
		profile="$(uci -q get "networkplus.$network.active_profile")"
		[ "$profile" != "failsafe" ] || continue
		wifi="$(uci -q get "networkplus.$profile.wifi")"
		mode="$(uci -q get "networkplus.$profile.url_filter")"
		[ "$wifi" = "1" ] || continue
		case "$mode" in
			blacklist|whitelist) ;;
			''|none) continue ;;
			*) return 1 ;;
		esac
		network_id="${network#np_kids}"
		port=$((10500 + network_id))
		ipaddr="$(uci -q get "network.$network.ipaddr")"
		ipaddr="${ipaddr%%/*}"
		attempt=0
		while :; do
			sockets="$(netstat -ln 2>/dev/null)"
			if printf '%s\n' "$sockets" | awk -v addr="$ipaddr:$port" '
				$1 == "tcp" && $4 == addr && $6 == "LISTEN" { tcp=1 }
				$1 == "udp" && $4 == addr { udp=1 }
				END { exit !(tcp && udp) }
			'; then
				break
			fi
			attempt=$((attempt + 1))
			[ "$attempt" -lt 10 ] || {
				echo "Error: DNS instance not listening for $network"
				return 1
			}
			sleep 1
		done
	done

	return 0
}

apply_config() {
	local config

	if ! fw4 check >/dev/null 2>&1; then

		revert_changes
		remove_backup

		echo "Error: Invalid firewall configuration"

		return 1

	fi

	for config in networkplus network dhcp firewall wireless; do

		if ! uci commit "$config"; then

			echo "Error: Failed to commit $config"
			restore_config

			return 1

		fi

	done

	# Install the base NAT chain on first deployment if it is not live yet.
	if ! nft list chain inet networkplus kids_dns >/dev/null 2>&1; then
		if ! /etc/init.d/firewall reload >/dev/null 2>&1; then
			echo "Error: Failed to initialize Network+ DNS chain"
			restore_config
			return 1
		fi
	fi

	if ! sh "$FIREWALL_SCRIPT" apply >/dev/null 2>&1; then

		echo "Error: Failed to apply Network+ firewall rules"
		restore_config

		return 1

	fi

	if ! /etc/init.d/firewall reload >/dev/null 2>&1; then

		echo "Error: Failed to reload firewall"
		restore_config

		return 1

	fi

	if ! /etc/init.d/network reload >/dev/null 2>&1; then

		echo "Error: Failed to reload network"
		restore_config

		return 1

	fi

	if ! /etc/init.d/firewall reload >/dev/null 2>&1; then

		echo "Error: Failed to reload firewall"
		restore_config

		return 1

	fi

	if ! sh "$FIREWALL_SCRIPT" apply >/dev/null 2>&1; then

		echo "Error: Failed to refresh Network+ firewall rules"
		restore_config

		return 1

	fi

	if ! /etc/init.d/dnsmasq restart >/dev/null 2>&1; then

		echo "Error: Failed to restart dnsmasq"
		restore_config

		return 1

	fi

	if ! "$DNS_SERVICE" restart >/dev/null 2>&1 || ! check_dns_instances; then

		echo "Error: Failed to restart Network+ DNS"
		restore_config

		return 1

	fi

	remove_backup

	return 0
}

create_network() {
	local ssid password radios radio network ip
	local ssid_length password_length clean_length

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

	clean_length="$(printf '%s' "$ssid$password" |
		LC_ALL=C tr -d '\000-\037\177' |
		wc -c)"

	if [ "$clean_length" -ne "$((ssid_length + password_length))" ]; then

		echo "Error: Invalid characters"
		return 1

	fi

	if [ -z "$radios" ]; then

		echo "Error: No radio selected"
		return 1

	fi

	check_pending_changes || return 1

	for radio in $radios; do

		if ! sh "$WIFI_SCRIPT" radios | awk -v radio="$radio" '
			$1 == radio { found = 1 }
			END { exit !found }
		'; then

			echo "Error: Invalid radio"
			return 1

		fi

	done

	network="$(get_next_id)"

	if [ -z "$network" ]; then

		echo "Error: No available network ID"
		return 1

	fi

	ip="$(sh "$WIFI_SCRIPT" subnet kids)"

	if [ -z "$ip" ]; then

		echo "Error: No available subnet"
		return 1

	fi

	backup_config || {

		echo "Error: Failed to create configuration backup"
		return 1

	}

	if ! configure_network "$network" "$ssid" "$password" "$radios" "$ip" ||
		! valid_profile full ||
		! configure_profile "$network" full; then

		revert_changes
		remove_backup

		echo "Error: Failed to configure kids network"

		return 1

	fi

	apply_config || return 1

	echo "OK"
	echo "Network ID: $network"
	echo "IP address: $ip"
	echo "Profile: full"

	return 0
}

set_profile() {
	local network profile

	network="$1"
	profile="$2"

	valid_network "$network" || {

		echo "Error: Invalid network"
		return 1

	}

	valid_profile "$profile" || {

		echo "Error: Invalid profile"
		return 1

	}

	check_pending_changes || return 1

	backup_config || {

		echo "Error: Failed to create configuration backup"
		return 1

	}

	if ! configure_profile "$network" "$profile"; then

		revert_changes
		remove_backup

		echo "Error: Failed to configure profile"

		return 1

	fi

	if [ "$profile" != "failsafe" ] && ! uci set "networkplus.$network.default_profile=$profile"; then

		revert_changes
		remove_backup

		echo "Error: Failed to save default profile"

		return 1

	fi

	apply_config || return 1

	echo "OK"
	echo "Network ID: $network"
	echo "Profile: $profile"

	return 0
}

# Update profile data and all affected networks under one lock.
# The profile library stages UCI changes without committing them.
update_profile() {
	local profile network affected

	[ "$#" -eq 9 ] || {
		echo "Error: Invalid number of arguments"
		return 1
	}

	profile="$1"
	if [ "$profile" = "failsafe" ]; then
		echo "Error: Internal profile cannot be modified"
		return 1
	fi
	valid_profile "$profile" || {
		echo "Error: Invalid profile"
		return 1
	}

	check_pending_changes || return 1
	backup_config || {
		echo "Error: Failed to create configuration backup"
		return 1
	}

	if ! grep -q "^stage_modify_profile()" "$PROFILES_SCRIPT"; then
		remove_backup
		echo "Error: Profile library update required"
		return 1
	fi

	if ! (
		NETWORKPLUS_PROFILES_LIBRARY=1
		. "$PROFILES_SCRIPT" || exit 1
		stage_modify_profile "$@"
	); then
		revert_changes
		remove_backup
		return 1
	fi

	affected=0

	for network in $(get_networks); do
		[ "$(uci -q get "networkplus.$network.active_profile")" = "$profile" ] || continue

		if ! configure_profile "$network" "$profile"; then
			revert_changes
			remove_backup
			echo "Error: Failed to configure $network"
			return 1
		fi

		affected=1
	done

	if [ "$affected" = "1" ]; then
		apply_config || return 1
	else
		if ! uci commit networkplus; then
			echo "Error: Failed to save profile"
			restore_config
			return 1
		fi
		remove_backup
	fi

	echo "OK"
	return 0
}

remove_network_config() {
	local network section

	network="$1"

	remove_firewall_rules "$network" || return 1

	for section in $(get_interfaces "$network"); do

		uci delete "wireless.$section" || return 1

	done

	uci delete "firewall.$network" || return 1
	uci delete "dhcp.$network" || return 1
	uci delete "network.$network" || return 1
	uci delete "network.${network}_dev" || return 1
	uci delete "networkplus.$network" || return 1

	return 0
}

delete_network() {
	local network

	network="$1"

	valid_network "$network" || {

		echo "Error: Invalid network"
		return 1

	}

	check_pending_changes || return 1

	backup_config || {

		echo "Error: Failed to create configuration backup"
		return 1

	}

	if ! remove_network_config "$network"; then

		revert_changes
		remove_backup

		echo "Error: Failed to remove kids network"

		return 1

	fi

	apply_config || return 1

	echo "OK"
	echo "Deleted network: $network"

	return 0
}

modify_network() {
	local network ssid password radios
	local section radio band profile wifi disabled
	local ssid_length password_length clean_length

	network="$1"
	ssid="$2"
	password="$3"
	radios="$4"

	valid_network "$network" || {

		echo "Error: Invalid network"
		return 1

	}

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

	clean_length="$(printf '%s' "$ssid$password" |
		LC_ALL=C tr -d '\000-\037\177' |
		wc -c)"

	if [ "$clean_length" -ne "$((ssid_length + password_length))" ]; then

		echo "Error: Invalid characters"
		return 1

	fi

	if [ -z "$radios" ]; then

		echo "Error: No radio selected"
		return 1

	fi

	check_pending_changes || return 1

	for radio in $radios; do

		if ! sh "$WIFI_SCRIPT" radios | awk -v radio="$radio" '
			$1 == radio { found = 1 }
			END { exit !found }
		'; then

			echo "Error: Invalid radio"
			return 1

		fi

	done

	profile="$(uci -q get "networkplus.$network.active_profile")"

	wifi="$(uci -q get "networkplus.$profile.wifi")"

	if [ "$profile" != "failsafe" ] && valid_profile "$profile" && [ "$wifi" = "1" ]; then
		disabled=0
	else
		disabled=1
	fi

	backup_config || {

		echo "Error: Failed to create configuration backup"
		return 1

	}

	if ! (

		# Remove previous wireless interfaces

		for section in $(get_interfaces "$network"); do

			uci delete "wireless.$section" || exit 1

		done

		# Update network name

		uci set "networkplus.$network.ssid=$ssid" || exit 1

		# Create wireless interfaces

		for radio in $radios; do

			enable_radio "$radio" || exit 1

			section="${network}_${radio}"
			band="$(uci -q get "wireless.$radio.band")"

			uci set "wireless.$section=wifi-iface" || exit 1
			uci set "wireless.$section.device=$radio" || exit 1
			uci set "wireless.$section.network=$network" || exit 1
			uci set "wireless.$section.mode=ap" || exit 1
			uci set "wireless.$section.ssid=$ssid" || exit 1
			uci set "wireless.$section.key=$password" || exit 1

			if [ "$band" = "6g" ]; then

				uci set "wireless.$section.encryption=sae" || exit 1

			else

				uci set "wireless.$section.encryption=psk2" || exit 1

			fi

			uci set "wireless.$section.isolate=0" || exit 1
			uci set "wireless.$section.bridge_isolate=0" || exit 1
			uci set "wireless.$section.disabled=$disabled" || exit 1

		done

	); then

		revert_changes
		remove_backup

		echo "Error: Failed to modify kids network"

		return 1

	fi

	apply_config || return 1

	echo "OK"
	echo "Modified network: $network"

	return 0
}

run_locked() (
	mkdir -p /var/lock || exit 1

	exec 9>"$LOCK_FILE" || exit 1

	if ! flock -n 9; then

		echo "Error: Another Network+ operation is running"
		exit 1

	fi

	"$@"
)

case "$1" in
	profiles)
		get_profiles
		;;

	status)
		get_status
		;;

	radios)
		sh "$WIFI_SCRIPT" radios
		;;

	create)
		run_locked create_network "$2" "$3" "$4"
		;;

	profile)
		run_locked set_profile "$2" "$3"
		;;

	update_profile)
		shift
		run_locked update_profile "$@"
		;;

	delete)
		run_locked delete_network "$2"
		;;

	details)
		run_locked get_details "$2"
		;;

	modify)
		run_locked modify_network "$2" "$3" "$4" "$5"
		;;

	*)
		echo "Usage:"
		echo "  $0 profiles"
		echo "  $0 status"
		echo "  $0 radios"
		echo "  $0 create SSID PASSWORD RADIOS"
		echo "  $0 profile NETWORK PROFILE"
		echo "  $0 update_profile PROFILE NAME WIFI INTERNET LAN URL_FILTER URL_LIST PORT_FILTER PORT_LIST"
		echo "  $0 delete NETWORK"
		echo "  $0 details NETWORK"
		echo "  $0 modify NETWORK SSID PASSWORD RADIOS"
		exit 1
		;;
esac
