#!/bin/sh

set -f

KIDS_SCRIPT="/usr/lib/networkplus/kids-access.sh"
SCHEDULE_SCRIPT="/usr/lib/networkplus/kids-schedule.sh"

get_networks() {

	uci show networkplus |
		sed -n 's/^networkplus\.\(np_kids[0-9][0-9]*\)=kids$/\1/p'
}

valid_profile() {
	local profile url_filter port_filter

	profile="$1"

	case "$profile" in
		''|*[!a-zA-Z0-9_]*)
			return 1
			;;
	esac

	[ "$(uci -q get "networkplus.$profile")" = "profile" ] || return 1

	url_filter="$(uci -q get "networkplus.$profile.url_filter")"

	case "$url_filter" in
		''|none|blacklist|whitelist)
			;;
		*)
			return 1
			;;
	esac

	port_filter="$(uci -q get "networkplus.$profile.port_filter")"

	case "$port_filter" in
		''|none|blacklist|whitelist)
			;;
		*)
			return 1
			;;
	esac

	return 0
}

check_network() {
	local network current_profile scheduled_profile result

	network="$1"

	current_profile="$(uci -q get "networkplus.$network.active_profile")"

	if ! scheduled_profile="$(sh "$SCHEDULE_SCRIPT" profile "$network")"; then

		scheduled_profile=""

	fi

	if ! valid_profile "$scheduled_profile"; then

		logger -t networkplus -p daemon.warning \
			"Invalid or unsupported profile '$scheduled_profile' for $network, using Failsafe"

		scheduled_profile="failsafe"

	fi

	# No modification is required.

	if [ "$current_profile" = "$scheduled_profile" ]; then

		return 0

	fi

	# Apply the scheduled profile.

	if result="$(sh "$KIDS_SCRIPT" profile "$network" "$scheduled_profile" 2>&1)"; then

		logger -t networkplus \
			"Kids Wi-Fi $network: $current_profile -> $scheduled_profile"

		return 0

	fi

	logger -t networkplus -p daemon.err \
		"Failed to apply profile $scheduled_profile to $network: $result"

	return 1
}

check_all() {
	local network failed

	failed=0

	for network in $(get_networks); do

		check_network "$network" || failed=1

	done

	return "$failed"
}

case "$1" in

	check)
		check_all
		;;

	*)
		echo "Usage: $0 check"
		exit 1
		;;

esac