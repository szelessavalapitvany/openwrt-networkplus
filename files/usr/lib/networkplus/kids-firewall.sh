#!/bin/sh

set -f

REMOTE_SCRIPT="/usr/lib/networkplus/remote-access.sh"
DNS_BASE_PORT=10500

get_networks() {
	uci show networkplus |
		sed -n 's/^networkplus\.\(np_kids[0-9][0-9]*\)=kids$/\1/p'
}

get_profile() {
	local network profile

	network="$1"

	profile="$(uci -q get "networkplus.$network.active_profile")"

	case "$profile" in
		''|*[!a-zA-Z0-9_]*)
			profile="failsafe"
			;;
	esac

	if [ "$(uci -q get "networkplus.$profile")" != "profile" ]; then
		profile="failsafe"
	fi

	if [ "$(get_port_filter "$profile")" = "invalid" ] ||
	   [ "$(get_dns_filter "$profile")" = "invalid" ]; then
		profile="failsafe"
	fi

	echo "$profile"
}

valid_port() {

	case "$1" in
		''|0*|*[!0-9]*)
			return 1
			;;
	esac

	[ "${#1}" -le 5 ] || return 1
	[ "$1" -ge 1 ] || return 1
	[ "$1" -le 65535 ] || return 1
}

valid_port_range() {
	local first last

	case "$1" in

		*-*)

			first="${1%%-*}"
			last="${1#*-}"

			valid_port "$first" || return 1
			valid_port "$last" || return 1

			[ "$first" -le "$last" ] || return 1

			;;

		*)

			valid_port "$1" || return 1

			;;

	esac

	return 0
}

get_domoticz_port() {
	local port luci_port ssh_port

	port="$(sh "$REMOTE_SCRIPT" port domoticz 2>/dev/null)"
	luci_port="$(sh "$REMOTE_SCRIPT" port luci 2>/dev/null)"
	ssh_port="$(sh "$REMOTE_SCRIPT" port ssh 2>/dev/null)"

	valid_port "$port" || return 1
	valid_port "$luci_port" || return 1
	valid_port "$ssh_port" || return 1

	[ "$port" != "$luci_port" ] || return 1
	[ "$port" != "$ssh_port" ] || return 1

	echo "$port"
}

get_port_filter() {
	local profile mode

	profile="$1"

	if [ "$profile" = "failsafe" ]; then
		echo "none"
		return 0
	fi

	mode="$(uci -q get "networkplus.$profile.port_filter")"

	case "$mode" in
		''|none)
			echo "none"
			;;
		blacklist|whitelist)
			echo "$mode"
			;;
		*)
			echo "invalid"
			;;
	esac
}

get_dns_filter() {
	local profile mode

	profile="$1"

	if [ "$profile" = "failsafe" ]; then
		echo "none"
		return 0
	fi

	mode="$(uci -q get "networkplus.$profile.url_filter")"

	case "$mode" in
		''|none)
			echo "none"
			;;
		blacklist|whitelist)
			echo "$mode"
			;;
		*)
			echo "invalid"
			;;
	esac
}

get_dns_port() {
	local network network_id

	network="$1"

	network_id="${network#np_kids}"

	case "$network_id" in
		''|0*|*[!0-9]*)
			return 1
			;;
	esac

	[ "$network_id" -le 999 ] || return 1

	echo "$((DNS_BASE_PORT + network_id))"
}

get_port_rules() {
	local profile destination rule protocol ports

	profile="$1"
	destination="$2"

	for rule in $(uci -q get "networkplus.$profile.port_list"); do

		[ "${rule%%:*}" = "$destination" ] || continue

		rule="${rule#*:}"

		protocol="${rule%%:*}"
		ports="${rule#*:}"

		valid_port_range "$ports" || return 1

		case "$protocol" in

			tcp|udp)

				printf '%s %s\n' "$protocol" "$ports"

				;;

			both)

				printf '%s %s\n' tcp "$ports"
				printf '%s %s\n' udp "$ports"

				;;

			*)

				return 1

				;;

		esac

	done

	return 0
}

generate_router_protection() {
	local bridge luci_port ssh_port port

	bridge="$1"

	luci_port="$(sh "$REMOTE_SCRIPT" port luci 2>/dev/null)"
	ssh_port="$(sh "$REMOTE_SCRIPT" port ssh 2>/dev/null)"

	valid_port "$luci_port" || return 1
	valid_port "$ssh_port" || return 1

	for port in 22 80 443 "$luci_port" "$ssh_port"; do

		echo "add rule inet networkplus kids_input iifname \"$bridge\" tcp dport $port counter drop"

		echo "add rule inet networkplus kids_output oifname \"$bridge\" tcp sport $port counter drop"

	done

	return 0
}

generate_router_ports() {
	local bridge profile mode rules protocol ports target

	bridge="$1"
	profile="$2"
	mode="$3"

	case "$mode" in

		none)

			return 0

			;;

		blacklist)

			target="drop"

			;;

		whitelist)

			target="accept"

			;;

		*)

			return 1

			;;

	esac

	rules="$(get_port_rules "$profile" router)" || return 1

	[ -n "$rules" ] || return 0

	while read -r protocol ports; do

		[ -n "$protocol" ] || continue

		echo "add rule inet networkplus kids_input iifname \"$bridge\" meta nfproto ipv4 $protocol dport $ports counter $target"

		echo "add rule inet networkplus kids_output oifname \"$bridge\" meta nfproto ipv4 $protocol sport $ports ct state established,related counter $target"

	done <<EOF
$rules
EOF

	return 0
}

generate_router_dns() {
	local network bridge internet dns_mode dns_port protocol

	network="$1"
	bridge="$2"
	internet="$3"
	dns_mode="$4"

	case "$dns_mode" in

		none)

			if [ "$internet" = "all" ]; then

				for protocol in udp tcp; do

					echo "add rule inet networkplus kids_input iifname \"$bridge\" meta nfproto ipv4 $protocol dport 53 accept"

					echo "add rule inet networkplus kids_output oifname \"$bridge\" meta nfproto ipv4 $protocol sport 53 ct state established,related accept"

				done

			fi

			;;

		blacklist|whitelist)

			dns_port="$(get_dns_port "$network")" || return 1

			for protocol in udp tcp; do

				# Allow redirected DNS queries.

				echo "add rule inet networkplus kids_input iifname \"$bridge\" meta nfproto ipv4 $protocol dport $dns_port ct status dnat counter accept"

				echo "add rule inet networkplus kids_output oifname \"$bridge\" meta nfproto ipv4 $protocol sport $dns_port ct state established,related ct status dnat counter accept"

				# Block direct access to unfiltered DNS.

				echo "add rule inet networkplus kids_input iifname \"$bridge\" $protocol dport 53 counter drop"

				echo "add rule inet networkplus kids_output oifname \"$bridge\" $protocol sport 53 counter drop"

				# Block standard encrypted DNS ports.

				echo "add rule inet networkplus kids_input iifname \"$bridge\" $protocol dport 853 counter drop"

				echo "add rule inet networkplus kids_output oifname \"$bridge\" $protocol sport 853 counter drop"

			done

			;;

		*)

			return 1

			;;

	esac

	# Prevent direct access to Network+ DNS instances.
	# Redirected DNS traffic was accepted above.

	for protocol in udp tcp; do

		echo "add rule inet networkplus kids_input iifname \"$bridge\" $protocol dport 10500-11499 counter drop"

		echo "add rule inet networkplus kids_output oifname \"$bridge\" $protocol sport 10500-11499 counter drop"

	done

	return 0
}

generate_router() {
	local network bridge profile wifi internet
	local domoticz mode port dns_mode

	for network in $(get_networks); do

		bridge="br-${network//_/-}"

		profile="$(get_profile "$network")"

		wifi="$(uci -q get "networkplus.$profile.wifi")"

		# The internal safety state never grants access, even if UCI is damaged.
		if [ "$profile" = "failsafe" ]; then
			wifi=0
		fi

		internet="$(uci -q get "networkplus.$profile.internet")"

		domoticz="$(uci -q get "networkplus.$profile.domoticz")"

		mode="$(get_port_filter "$profile")"

		dns_mode="$(get_dns_filter "$profile")"

		[ "$mode" != "invalid" ] || return 1
		[ "$dns_mode" != "invalid" ] || return 1

		if [ "$wifi" = "1" ]; then

			# DHCP

			echo "add rule inet networkplus kids_input iifname \"$bridge\" meta nfproto ipv4 udp sport 68 udp dport 67 accept"

			echo "add rule inet networkplus kids_output oifname \"$bridge\" meta nfproto ipv4 udp sport 67 udp dport 68 accept"

			# Router administration protection

			generate_router_protection "$bridge" || return 1

			# DNS

			generate_router_dns \
				"$network" \
				"$bridge" \
				"$internet" \
				"$dns_mode" || return 1

			# Profile-specific router ports

			generate_router_ports "$bridge" "$profile" "$mode" || return 1

			# Compatibility with built-in profiles

			if [ "$domoticz" = "1" ] && [ "$mode" != "whitelist" ]; then

				if port="$(get_domoticz_port)"; then
					echo "add rule inet networkplus kids_input iifname \"$bridge\" meta nfproto ipv4 tcp dport $port accept"

					echo "add rule inet networkplus kids_output oifname \"$bridge\" meta nfproto ipv4 tcp sport $port ct state established,related accept"
				fi

			fi

		fi

		echo "add rule inet networkplus kids_input iifname \"$bridge\" counter drop"

		echo "add rule inet networkplus kids_output oifname \"$bridge\" counter drop"

	done

	return 0
}

generate_destination() {
	local bridge device profile destination access mode
	local rules protocol ports target

	bridge="$1"
	device="$2"
	profile="$3"
	destination="$4"
	access="$5"
	mode="$6"

	[ -n "$device" ] || return 0

	case "$mode" in

		blacklist)

			target="drop"

			;;

		whitelist)

			target="accept"

			;;

		none)

			target=""

			;;

		*)

			return 1

			;;

	esac

	if [ -n "$target" ]; then

		rules="$(get_port_rules "$profile" "$destination")" || return 1

		if [ -n "$rules" ]; then

			while read -r protocol ports; do

				[ -n "$protocol" ] || continue

				echo "add rule inet networkplus kids_forward iifname \"$bridge\" oifname \"$device\" meta nfproto ipv4 $protocol dport $ports counter $target"

				echo "add rule inet networkplus kids_forward iifname \"$device\" oifname \"$bridge\" meta nfproto ipv4 $protocol sport $ports ct state established,related counter $target"

			done <<EOF
$rules
EOF

		fi

	fi

	# Whitelist permits only explicitly listed ports.

	if [ "$mode" = "whitelist" ]; then

		return 0

	fi

	# Default access for none and blacklist modes.

	if [ "$access" = "all" ]; then

		echo "add rule inet networkplus kids_forward iifname \"$bridge\" oifname \"$device\" meta nfproto ipv4 accept"

		echo "add rule inet networkplus kids_forward iifname \"$device\" oifname \"$bridge\" meta nfproto ipv4 ct state established,related accept"

	fi

	return 0
}

generate_dns_protection() {
	local bridge protocol

	bridge="$1"

	for protocol in udp tcp; do

		# DNS queries must use the local filtered DNS instance.

		echo "add rule inet networkplus kids_forward iifname \"$bridge\" $protocol dport 53 counter drop"

		echo "add rule inet networkplus kids_forward oifname \"$bridge\" $protocol sport 53 counter drop"

		# Block DNS over TLS and DNS over QUIC on port 853.

		echo "add rule inet networkplus kids_forward iifname \"$bridge\" $protocol dport 853 counter drop"

		echo "add rule inet networkplus kids_forward oifname \"$bridge\" $protocol sport 853 counter drop"

	done

	return 0
}

generate_forward() {
	local network bridge profile wifi internet lan mode dns_mode
	local wan_device lan_device

	wan_device="$(ubus call network.interface.wan status 2>/dev/null |
		jsonfilter -e '@.l3_device')"

	lan_device="$(ubus call network.interface.lan status 2>/dev/null |
		jsonfilter -e '@.l3_device')"

	for network in $(get_networks); do

		bridge="br-${network//_/-}"

		profile="$(get_profile "$network")"

		wifi="$(uci -q get "networkplus.$profile.wifi")"

		# The internal safety state never grants access, even if UCI is damaged.
		if [ "$profile" = "failsafe" ]; then
			wifi=0
		fi

		internet="$(uci -q get "networkplus.$profile.internet")"

		lan="$(uci -q get "networkplus.$profile.lan")"

		mode="$(get_port_filter "$profile")"

		dns_mode="$(get_dns_filter "$profile")"

		[ "$mode" != "invalid" ] || return 1
		[ "$dns_mode" != "invalid" ] || return 1

		# IPv6 protection

		echo "add rule inet networkplus kids_forward iifname \"$bridge\" meta nfproto ipv6 counter drop"

		echo "add rule inet networkplus kids_forward oifname \"$bridge\" meta nfproto ipv6 counter drop"

		if [ "$wifi" = "1" ]; then

			# DNS filtering protection

			if [ "$dns_mode" != "none" ]; then

				generate_dns_protection "$bridge" || return 1

			fi

			# Internet access

			generate_destination \
				"$bridge" \
				"$wan_device" \
				"$profile" \
				internet \
				"$internet" \
				"$mode" || return 1

			# Local network access

			generate_destination \
				"$bridge" \
				"$lan_device" \
				"$profile" \
				lan \
				"$lan" \
				"$mode" || return 1

		fi

		# Deny everything not explicitly permitted.

		echo "add rule inet networkplus kids_forward iifname \"$bridge\" counter drop"

		echo "add rule inet networkplus kids_forward oifname \"$bridge\" counter drop"

	done

	return 0
}

generate_dns() {
	local network bridge profile wifi mode port ipaddr

	for network in $(get_networks); do

		bridge="br-${network//_/-}"

		profile="$(get_profile "$network")"

		wifi="$(uci -q get "networkplus.$profile.wifi")"

		# The internal safety state never grants access, even if UCI is damaged.
		if [ "$profile" = "failsafe" ]; then
			wifi=0
		fi

		mode="$(get_dns_filter "$profile")"

		[ "$mode" != "invalid" ] || return 1

		[ "$wifi" = "1" ] || continue

		[ "$mode" != "none" ] || continue

		port="$(get_dns_port "$network")" || return 1

		ipaddr="$(uci -q get "network.$network.ipaddr")"
		ipaddr="${ipaddr%%/*}"

		[ -n "$ipaddr" ] || return 1

		echo "add rule inet networkplus kids_dns iifname \"$bridge\" meta nfproto ipv4 udp dport 53 counter dnat ip to $ipaddr:$port"

		echo "add rule inet networkplus kids_dns iifname \"$bridge\" meta nfproto ipv4 tcp dport 53 counter dnat ip to $ipaddr:$port"

	done

	return 0
}

generate_rules() {

	echo "flush chain inet networkplus kids_input"

	echo "flush chain inet networkplus kids_forward"

	echo "flush chain inet networkplus kids_output"

	echo "flush chain inet networkplus kids_dns"

	generate_router || return 1

	generate_forward || return 1

	generate_dns || return 1

	return 0
}

check_rules() {
	local tmpfile

	tmpfile="$(mktemp /tmp/networkplus-firewall.XXXXXX)" || return 1

	if ! generate_rules > "$tmpfile"; then

		rm -f "$tmpfile"

		echo "Error: Failed to generate firewall rules"

		return 1

	fi

	if ! nft -c -f "$tmpfile"; then

		rm -f "$tmpfile"

		echo "Error: Invalid firewall rules"

		return 1

	fi

	rm -f "$tmpfile"

	echo "OK"

	return 0
}

apply_rules() {
	local tmpfile

	tmpfile="$(mktemp /tmp/networkplus-firewall.XXXXXX)" || return 1

	if ! generate_rules > "$tmpfile"; then

		rm -f "$tmpfile"

		echo "Error: Failed to generate firewall rules"

		return 1

	fi

	if ! nft -c -f "$tmpfile"; then

		rm -f "$tmpfile"

		echo "Error: Invalid firewall rules"

		return 1

	fi

	if ! nft -f "$tmpfile"; then

		rm -f "$tmpfile"

		echo "Error: Failed to apply firewall rules"

		return 1

	fi

	rm -f "$tmpfile"

	echo "OK"

	return 0
}

case "$1" in

	generate)

		generate_rules

		;;

	check)

		check_rules

		;;

	apply)

		apply_rules

		;;

	*)

		echo "Usage: $0 {generate|check|apply}"

		exit 1

		;;

esac