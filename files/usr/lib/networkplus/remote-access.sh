#!/bin/sh

get_port() {
	case "$1" in
		luci)
			uci -q get uhttpd.main.listen_http |
				tr ' ' '\n' |
				awk -F: '{print $NF}' |
				sort -u
			;;

		ssh)
			uci -q get dropbear.main.Port
			;;

		domoticz)
			local pid port

			pid="$(pidof domoticz | awk '{print $1}')"
			[ -n "$pid" ] || return 1

			port="$(tr '\000' '\n' < "/proc/$pid/cmdline" |
				awk '$0 == "-www" {getline; print; exit}')"

			port="${port:-8080}"
			[ "$port" != "0" ] || return 1

			netstat -lntp 2>/dev/null |
				awk -v port="$port" -v pid="$pid" '
					$4 ~ (":" port "$") &&
					$7 == (pid "/domoticz") {
						print port
						exit
					}'
			;;

		*)
			return 1
			;;
	esac
}

get_rule_name() {
	case "$1" in
		luci)		echo "Luci" ;;
		ssh)		echo "SSH" ;;
		domoticz)	echo "Domoticz" ;;
		*)		return 1 ;;
	esac
}

# Network+ owned rules only

get_rules() {
	local name section

	name="$(get_rule_name "$1")" || return 1

	for section in $(uci show firewall | sed -n 's/^firewall\.\(.*\)=rule$/\1/p'); do

		[ "$(uci -q get "firewall.$section.name")" = "$name" ] || continue
		[ "$(uci -q get "firewall.$section.np_managed")" = "1" ] || continue
		[ "$(uci -q get "firewall.$section.src")" = "wan" ] || continue
		[ -z "$(uci -q get "firewall.$section.dest")" ] || continue
		[ "$(uci -q get "firewall.$section.target")" = "ACCEPT" ] || continue

		echo "$section"

	done
}

# Detect existing unrestricted WAN access

port_enabled() {
	local port section enabled proto dest_port family
	local rule_port first last matched

	port="$1"

	for section in $(uci show firewall | sed -n 's/^firewall\.\(.*\)=rule$/\1/p'); do

		[ "$(uci -q get "firewall.$section.src")" = "wan" ] || continue
		[ -z "$(uci -q get "firewall.$section.dest")" ] || continue
		[ "$(uci -q get "firewall.$section.target")" = "ACCEPT" ] || continue

		enabled="$(uci -q get "firewall.$section.enabled")"
		[ "${enabled:-1}" = "1" ] || continue

		# Ignore restricted access rules

		[ -z "$(uci -q get "firewall.$section.src_ip")" ] || continue
		[ -z "$(uci -q get "firewall.$section.src_mac")" ] || continue
		[ -z "$(uci -q get "firewall.$section.src_port")" ] || continue
		[ -z "$(uci -q get "firewall.$section.dest_ip")" ] || continue
		[ -z "$(uci -q get "firewall.$section.ipset")" ] || continue
		[ -z "$(uci -q get "firewall.$section.start_time")" ] || continue
		[ -z "$(uci -q get "firewall.$section.stop_time")" ] || continue
		[ -z "$(uci -q get "firewall.$section.start_date")" ] || continue
		[ -z "$(uci -q get "firewall.$section.stop_date")" ] || continue
		[ -z "$(uci -q get "firewall.$section.weekdays")" ] || continue
		[ -z "$(uci -q get "firewall.$section.monthdays")" ] || continue

		family="$(uci -q get "firewall.$section.family")"

		case "$family" in
			''|any|ipv4) ;;
			*) continue ;;
		esac

		proto="$(uci -q get "firewall.$section.proto")"

		case " ${proto:-tcp udp} " in
			*" tcp "*|*" all "*|*" 6 "*) ;;
			*) continue ;;
		esac

		dest_port="$(uci -q get "firewall.$section.dest_port")"

		# No destination port restriction

		[ -n "$dest_port" ] || return 0

		matched=0

		for rule_port in $dest_port; do

			case "$rule_port" in

				"$port")
					matched=1
					;;

				*-*|*:*)
					first="${rule_port%%[-:]*}"
					last="${rule_port#*[-:]}"

					case "$first" in
						''|*[!0-9]*) continue ;;
					esac

					case "$last" in
						''|*[!0-9]*) continue ;;
					esac

					if [ "$port" -ge "$first" ] &&
						[ "$port" -le "$last" ]; then

						matched=1

					fi
					;;

			esac

		done

		[ "$matched" = "1" ] && return 0

	done

	return 1
}

get_status() {
	local ports port

	get_rule_name "$1" >/dev/null || return 1

	ports="$(get_port "$1")"

	if [ -z "$ports" ]; then
		echo "disabled"
		return 0
	fi

	for port in $ports; do

		if ! port_enabled "$port"; then
			echo "disabled"
			return 0
		fi

	done

	echo "enabled"
}

delete_rules() {
	local section

	get_rule_name "$1" >/dev/null || return 1

	while true; do

		section="$(get_rules "$1" | head -n 1)"
		[ -n "$section" ] || break

		uci -q delete "firewall.$section" || return 1

	done
}

enable_access() {
	local name ports port section missing_ports

	name="$(get_rule_name "$1")" || return 1
	ports="$(get_port "$1")"

	if [ -z "$ports" ]; then
		echo "Error: Service port not found"
		return 1
	fi

	for port in $ports; do

		case "$port" in
			''|*[!0-9]*)
				echo "Error: Invalid port"
				return 1
				;;
		esac

		if [ "$port" -lt 1 ] || [ "$port" -gt 65535 ]; then
			echo "Error: Invalid port"
			return 1
		fi

	done

	# Keep existing access without creating duplicate rules

	if [ "$(get_status "$1")" = "enabled" ]; then
		echo "OK"
		return 0
	fi

	delete_rules "$1" || return 1

	missing_ports=""

	for port in $ports; do

		if ! port_enabled "$port"; then
			missing_ports="$missing_ports $port"
		fi

	done

	if [ -z "$missing_ports" ]; then
		apply_firewall
		return $?
	fi

	section="$(uci add firewall rule)" || return 1

	uci set "firewall.$section.name=$name"
	uci set "firewall.$section.src=wan"
	uci set "firewall.$section.proto=tcp"
	uci set "firewall.$section.dest_port=$(echo "$missing_ports" | xargs)"
	uci set "firewall.$section.target=ACCEPT"
	uci set "firewall.$section.enabled=1"
	uci set "firewall.$section.np_managed=1"

	apply_firewall
}

disable_access() {

	delete_rules "$1" || return 1

	apply_firewall || return 1

	if [ "$(get_status "$1")" = "enabled" ]; then

		echo "Error: Access remains enabled by an external firewall rule"
		return 1

	fi

	return 0
}

apply_firewall() {

	if ! fw4 check >/dev/null 2>&1; then

		uci revert firewall

		echo "Error: Invalid firewall configuration"

		return 1

	fi

	uci commit firewall || return 1
	/etc/init.d/firewall reload || return 1

	echo "OK"
}

case "$1" in
	port)
		get_port "$2"
		;;

	rules)
		get_rules "$2"
		;;

	status)
		get_status "$2"
		;;

	enable)
		enable_access "$2"
		;;

	disable)
		disable_access "$2"
		;;

	*)
		echo "Usage: $0 {port|rules|status|enable|disable} {luci|ssh|domoticz}"
		exit 1
		;;
esac
