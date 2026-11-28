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

get_status() {
	local section enabled

	for section in $(get_rules "$1"); do
		enabled="$(uci -q get "firewall.$section.enabled")"

		if [ "${enabled:-1}" = "1" ]; then
			echo "enabled"
			return 0
		fi
	done

	echo "disabled"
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
	local name ports port section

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

	delete_rules "$1" || return 1

	section="$(uci add firewall rule)" || return 1

	uci set "firewall.$section.name=$name"
	uci set "firewall.$section.src=wan"
	uci set "firewall.$section.proto=tcp"
	uci set "firewall.$section.dest_port=$(echo "$ports" | xargs)"
	uci set "firewall.$section.target=ACCEPT"
	uci set "firewall.$section.enabled=1"
	uci set "firewall.$section.np_managed=1"

	apply_firewall
}

disable_access() {
	delete_rules "$1" || return 1
	apply_firewall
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
