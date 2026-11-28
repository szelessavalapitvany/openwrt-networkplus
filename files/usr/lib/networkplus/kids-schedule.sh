#!/bin/sh

set -f

. /usr/share/libubox/jshn.sh

KIDS_SCRIPT="/usr/lib/networkplus/kids-access.sh"
LOCK_FILE="/var/lock/networkplus.lock"

DAYS="mon tue wed thu fri sat sun"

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

valid_day() {

	case "$1" in
		mon|tue|wed|thu|fri|sat|sun)
			return 0
			;;
		*)
			return 1
			;;
	esac
}

valid_profile() {

	case "$1" in
		''|*[!a-zA-Z0-9_]*)
			return 1
			;;
	esac

	[ "$1" != "failsafe" ] || return 1
	[ "$(uci -q get "networkplus.$1.hidden")" != "1" ] || return 1

	[ "$(uci -q get "networkplus.$1")" = "profile" ]
}

valid_timestamp() {

	case "$1" in
		''|*[!0-9]*)
			return 1
			;;
	esac

	[ "${#1}" -le 12 ]
}

get_networks() {

	uci show networkplus |
		sed -n 's/^networkplus\.\(np_kids[0-9][0-9]*\)=kids$/\1/p'
}

get_day_schedule() {
	local network day entries

	network="$1"
	day="$2"

	entries="$(uci -q get "networkplus.$network.schedule_$day")"

	if [ -z "$entries" ]; then

		entries="0:failsafe"

	fi

	printf '%s\n' "$entries"
}

validate_schedule() {
	local entries entry minute profile previous

	entries="$1"
	previous=-1

	[ -n "$entries" ] || return 1

	for entry in $entries; do

		case "$entry" in
			*:*)
				;;
			*)
				return 1
				;;
		esac

		minute="${entry%%:*}"
		profile="${entry#*:}"

		case "$minute" in
			0)
				;;
			''|0*|*[!0-9]*)
				return 1
				;;
		esac

		[ "${#minute}" -le 4 ] || return 1
		[ "$minute" -ge 0 ] || return 1
		[ "$minute" -le 1439 ] || return 1

		valid_profile "$profile" || return 1

		if [ "$previous" -eq -1 ]; then

			[ "$minute" -eq 0 ] || return 1

		fi

		[ "$minute" -gt "$previous" ] || return 1

		previous="$minute"

	done

	[ "$previous" -ge 0 ]
}

get_schedule() {
	local network day entries entry minute profile

	network="$1"

	valid_network "$network" || {

		echo "Error: Invalid network"
		return 1

	}

	json_init

	json_add_string "network" "$network"

	json_add_object "schedule"

	for day in $DAYS; do

		entries="$(get_day_schedule "$network" "$day")"

		json_add_array "$day"

		for entry in $entries; do

			minute="${entry%%:*}"
			profile="${entry#*:}"

			json_add_object ""

			json_add_int "minute" "$minute"
			json_add_string "profile" "$profile"

			json_close_object

		done

		json_close_array

	done

	json_close_object

	json_dump
}

save_day_schedule() {
	local network day entries entry

	network="$1"
	day="$2"
	entries="$3"

	valid_network "$network" || return 1
	valid_day "$day" || return 1
	validate_schedule "$entries" || return 1

	if uci -q get "networkplus.$network.schedule_$day" >/dev/null; then

		uci delete "networkplus.$network.schedule_$day" || return 1

	fi

	for entry in $entries; do

		uci add_list "networkplus.$network.schedule_$day=$entry" || return 1

	done

	return 0
}

save_schedule() {
	local network day entries
	local mon tue wed thu fri sat sun

	network="$1"

	mon="$2"
	tue="$3"
	wed="$4"
	thu="$5"
	fri="$6"
	sat="$7"
	sun="$8"

	valid_network "$network" || {

		echo "Error: Invalid network"
		return 1

	}

	if [ -n "$(uci changes networkplus)" ]; then

		echo "Error: Pending Network+ configuration changes"
		return 1

	fi

	# Validate all days before changing configuration.

	for day in $DAYS; do

		case "$day" in
			mon) entries="$mon" ;;
			tue) entries="$tue" ;;
			wed) entries="$wed" ;;
			thu) entries="$thu" ;;
			fri) entries="$fri" ;;
			sat) entries="$sat" ;;
			sun) entries="$sun" ;;
		esac

		if ! validate_schedule "$entries"; then

			echo "Error: Invalid schedule for $day"
			return 1

		fi

	done

	# Save all seven days.

	for day in $DAYS; do

		case "$day" in
			mon) entries="$mon" ;;
			tue) entries="$tue" ;;
			wed) entries="$wed" ;;
			thu) entries="$thu" ;;
			fri) entries="$fri" ;;
			sat) entries="$sat" ;;
			sun) entries="$sun" ;;
		esac

		if ! save_day_schedule "$network" "$day" "$entries"; then

			uci revert networkplus

			echo "Error: Failed to save schedule"
			return 1

		fi

	done

	if ! uci commit networkplus; then

		uci revert networkplus

		echo "Error: Failed to commit schedule"
		return 1

	fi

	echo "OK"

	return 0
}

get_current_time() {
	local weekday hour minute

	set -- $(date '+%u %H %M')

	weekday="$1"
	hour="${2#0}"
	minute="${3#0}"

	hour="${hour:-0}"
	minute="${minute:-0}"

	case "$weekday" in
		1) CURRENT_DAY="mon" ;;
		2) CURRENT_DAY="tue" ;;
		3) CURRENT_DAY="wed" ;;
		4) CURRENT_DAY="thu" ;;
		5) CURRENT_DAY="fri" ;;
		6) CURRENT_DAY="sat" ;;
		7) CURRENT_DAY="sun" ;;
		*) return 1 ;;
	esac

	CURRENT_MINUTE=$((hour * 60 + minute))

	return 0
}

get_scheduled_profile() {
	local network entries entry minute profile active

	network="$1"

	valid_network "$network" || return 1

	get_current_time || return 1

	entries="$(get_day_schedule "$network" "$CURRENT_DAY")"

	if ! validate_schedule "$entries"; then

		echo "failsafe"
		return 0

	fi

	active="failsafe"

	for entry in $entries; do

		minute="${entry%%:*}"
		profile="${entry#*:}"

		if [ "$minute" -le "$CURRENT_MINUTE" ]; then

			active="$profile"

		else

			break

		fi

	done

	echo "$active"
}

get_override_profile() {
	local network profile until now

	network="$1"

	valid_network "$network" || return 1

	profile="$(uci -q get "networkplus.$network.override_profile")"
	until="$(uci -q get "networkplus.$network.override_until")"

	valid_profile "$profile" || return 1
	valid_timestamp "$until" || return 1

	now="$(date '+%s')"

	valid_timestamp "$now" || return 1

	[ "$until" -gt "$now" ] || return 1

	echo "$profile"

	return 0
}

get_active_profile() {
	local network profile

	network="$1"

	valid_network "$network" || return 1

	if profile="$(get_override_profile "$network")"; then

		echo "$profile"

		return 0

	fi

	get_scheduled_profile "$network"
}

set_override() {
	local network profile duration now until

	network="$1"
	profile="$2"
	duration="$3"

	valid_network "$network" || {

		echo "Error: Invalid network"
		return 1

	}

	valid_profile "$profile" || {

		echo "Error: Invalid profile"
		return 1

	}

	case "$duration" in
		''|0*|*[!0-9]*)
			echo "Error: Invalid duration"
			return 1
			;;
	esac

	if [ "${#duration}" -gt 5 ]; then

		echo "Error: Invalid duration"
		return 1

	fi

	if [ "$duration" -lt 1 ] || [ "$duration" -gt 10080 ]; then

		echo "Error: Duration must be 1-10080 minutes"
		return 1

	fi

	if [ -n "$(uci changes networkplus)" ]; then

		echo "Error: Pending Network+ configuration changes"
		return 1

	fi

	now="$(date '+%s')"

	valid_timestamp "$now" || {

		echo "Error: Invalid system time"
		return 1

	}

	until=$((now + duration * 60))

	if ! uci set "networkplus.$network.override_profile=$profile" ||
		! uci set "networkplus.$network.override_until=$until"; then

		uci revert networkplus

		echo "Error: Failed to configure temporary override"
		return 1

	fi

	if ! uci commit networkplus; then

		uci revert networkplus

		echo "Error: Failed to save temporary override"
		return 1

	fi

	echo "OK"

	return 0
}

cancel_override() {
	local network option

	network="$1"

	valid_network "$network" || {

		echo "Error: Invalid network"
		return 1

	}

	if [ -n "$(uci changes networkplus)" ]; then

		echo "Error: Pending Network+ configuration changes"
		return 1

	fi

	for option in override_profile override_until; do

		if uci -q get "networkplus.$network.$option" >/dev/null; then

			if ! uci delete "networkplus.$network.$option"; then

				uci revert networkplus

				echo "Error: Failed to cancel temporary override"
				return 1

			fi

		fi

	done

	if ! uci commit networkplus; then

		uci revert networkplus

		echo "Error: Failed to save configuration"
		return 1

	fi

	echo "OK"

	return 0
}

get_override_status() {
	local network profile until now remaining active
	local scheduled current

	network="$1"

	valid_network "$network" || {

		echo "Error: Invalid network"
		return 1

	}

	now="$(date '+%s')"

	valid_timestamp "$now" || return 1

	profile="$(uci -q get "networkplus.$network.override_profile")"
	until="$(uci -q get "networkplus.$network.override_until")"

	active=0
	remaining=0

	if valid_profile "$profile" &&
		valid_timestamp "$until" &&
		[ "$until" -gt "$now" ]; then

		active=1
		remaining=$((until - now))

	else

		profile=""
		until=0

	fi

	scheduled="$(get_scheduled_profile "$network")"
	current="$(uci -q get "networkplus.$network.active_profile")"

	json_init

	json_add_string "network" "$network"

	json_add_boolean "active" "$active"
	json_add_string "profile" "$profile"
	json_add_int "until" "$until"
	json_add_int "remaining" "$remaining"

	json_add_string "scheduled_profile" "$scheduled"
	json_add_string "active_profile" "$current"

	json_dump
}

get_current_profiles() {
	local network profile scheduled current
	local override_profile override_until
	local override_active remaining now

	now="$(date '+%s')"

	valid_timestamp "$now" || return 1

	json_init

	json_add_array "networks"

	for network in $(get_networks); do

		scheduled="$(get_scheduled_profile "$network")"
		profile="$(get_active_profile "$network")"
		current="$(uci -q get "networkplus.$network.active_profile")"

		override_profile="$(uci -q get "networkplus.$network.override_profile")"
		override_until="$(uci -q get "networkplus.$network.override_until")"

		override_active=0
		remaining=0

		if valid_profile "$override_profile" &&
			valid_timestamp "$override_until" &&
			[ "$override_until" -gt "$now" ]; then

			override_active=1
			remaining=$((override_until - now))

		else

			override_profile=""
			override_until=0

		fi

		json_add_object ""

		json_add_string "id" "$network"
		json_add_string "scheduled_profile" "$scheduled"
		json_add_string "effective_profile" "$profile"
		json_add_string "active_profile" "$current"

		json_add_boolean "override_active" "$override_active"
		json_add_string "override_profile" "$override_profile"
		json_add_int "override_until" "$override_until"
		json_add_int "override_remaining" "$remaining"

		json_close_object

	done

	json_close_array

	json_dump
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

	get)
		get_schedule "$2"
		;;

	save)
		shift
		run_locked save_schedule "$@"
		;;

	current)
		get_current_profiles
		;;

	profile)
		get_active_profile "$2"
		;;

	scheduled_profile)
		get_scheduled_profile "$2"
		;;

	override)
		run_locked set_override "$2" "$3" "$4"
		;;

	cancel_override)
		run_locked cancel_override "$2"
		;;

	override_status)
		get_override_status "$2"
		;;

	*)
		echo "Usage:"
		echo "  $0 get NETWORK"
		echo "  $0 save NETWORK MON TUE WED THU FRI SAT SUN"
		echo "  $0 current"
		echo "  $0 profile NETWORK"
		echo "  $0 scheduled_profile NETWORK"
		echo "  $0 override NETWORK PROFILE MINUTES"
		echo "  $0 cancel_override NETWORK"
		echo "  $0 override_status NETWORK"
		exit 1
		;;

esac
