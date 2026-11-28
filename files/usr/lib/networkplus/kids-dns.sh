#!/bin/sh

set -f

DNS_DIR="/var/run/networkplus-dns"
BASE_PORT=10500

get_networks() {

	uci show networkplus |
		sed -n 's/^networkplus\.\(np_kids[0-9][0-9]*\)=kids$/\1/p'
}

valid_domain() {
	local domain

	domain="$1"

	case "$domain" in
		''|*[!a-zA-Z0-9.-]*|.*|*.|*..*)
			return 1
			;;
	esac

	return 0
}

generate_config() {
	local network profile mode wifi network_id port ipaddr
	local domain config_file domains

	network="$1"

	profile="${2:-$(uci -q get "networkplus.$network.active_profile")}"

	[ "$(uci -q get "networkplus.$profile")" = "profile" ] || return 1

	wifi="$(uci -q get "networkplus.$profile.wifi")"

	[ "$wifi" = "1" ] || return 0

	mode="$(uci -q get "networkplus.$profile.url_filter")"

	case "$mode" in
		''|none)
			return 0
			;;
		blacklist|whitelist)
			;;
		*)
			return 1
			;;
	esac

	network_id="${network#np_kids}"

	case "$network_id" in
		''|0*|*[!0-9]*)
			return 1
			;;
	esac

	[ "$network_id" -le 999 ] || return 1

	port=$((BASE_PORT + network_id))

	ipaddr="$(uci -q get "network.$network.ipaddr")"
	ipaddr="${ipaddr%%/*}"

	[ -n "$ipaddr" ] || return 1

	config_file="$DNS_DIR/$network.conf"

	domains="$(uci -q get "networkplus.$profile.url_list")"

	for domain in $domains; do
		valid_domain "$domain" || return 1
	done

	{
		printf 'port=%s\n' "$port"
		printf 'listen-address=%s\n' "$ipaddr"
		printf 'bind-interfaces\n'
		printf 'no-resolv\n'
		printf 'no-hosts\n'
		printf 'cache-size=0\n'
		printf 'pid-file=%s/%s.pid\n' "$DNS_DIR" "$network"

		case "$mode" in

			blacklist)

				printf 'server=127.0.0.1#53\n'

				for domain in $domains; do

					printf 'local=/%s/\n' "$domain"

				done
				;;

			whitelist)

				printf 'local=/#/\n'

				for domain in $domains; do

					printf 'server=/%s/127.0.0.1#53\n' "$domain"

				done
				;;

		esac

	} > "$config_file" || return 1

	if ! dnsmasq --test --conf-file="$config_file"; then

		rm -f "$config_file"

		return 1

	fi

	return 0
}

generate_all() {
	local network failed

	mkdir -p "$DNS_DIR" || return 1

	chmod 700 "$DNS_DIR" || return 1

	find "$DNS_DIR" -maxdepth 1 -type f -name 'np_kids*.conf' -exec rm -f {} \; || return 1

	failed=0

	for network in $(get_networks); do

		generate_config "$network" || failed=1

	done

	return "$failed"
}

case "$1" in

	generate)
		generate_all
		;;

	test)
		mkdir -p "$DNS_DIR" || exit 1
		chmod 700 "$DNS_DIR" || exit 1
		generate_config "$2" "$3"
		;;

	*)
		echo "Usage: $0 generate|test NETWORK PROFILE"
		exit 1
		;;

esac
