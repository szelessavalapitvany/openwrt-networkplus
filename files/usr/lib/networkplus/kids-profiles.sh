#!/bin/sh

set -f

. /usr/share/libubox/jshn.sh

LOCK_FILE="/var/lock/networkplus.lock"

DAYS="mon tue wed thu fri sat sun"

valid_profile() {

	[ "$1" != "failsafe" ] || return 1

	case "$1" in
		''|*[!a-zA-Z0-9_]*)
			return 1
			;;
	esac

	[ "$(uci -q get "networkplus.$1")" = "profile" ] || return 1
	[ "$(uci -q get "networkplus.$1.hidden")" != "1" ]
}

is_builtin() {

	case "$1" in
		disabled|full|domoticz)
			return 0
			;;
	esac

	[ "$(uci -q get "networkplus.$1.builtin")" = "1" ]
}

valid_name() {
	local name length clean

	name="$1"

	length="$(printf '%s' "$name" | wc -c)"

	[ "$length" -ge 1 ] || return 1
	[ "$length" -le 64 ] || return 1

	clean="$(printf '%s' "$name" | LC_ALL=C tr -d '\000-\037\177')"

	[ "$name" = "$clean" ] || return 1

	case "$name" in
		*[![:space:]]*)
			return 0
			;;
		*)
			return 1
			;;
	esac
}

valid_boolean() {

	case "$1" in
		0|1)
			return 0
			;;
		*)
			return 1
			;;
	esac
}

valid_access() {

	case "$1" in
		none|all)
			return 0
			;;
		*)
			return 1
			;;
	esac
}

valid_filter() {

	case "$1" in
		none|blacklist|whitelist)
			return 0
			;;
		*)
			return 1
			;;
	esac
}

valid_domain() {
	local domain label

	domain="$1"

	[ "${#domain}" -le 253 ] || return 1

	case "$domain" in
		''|.*|*.|*..*|*[!a-zA-Z0-9.-]*)
			return 1
			;;
	esac

	case "$domain" in
		*.*)
			;;
		*)
			return 1
			;;
	esac

	while [ -n "$domain" ]; do

		label="${domain%%.*}"

		[ "${#label}" -ge 1 ] || return 1
		[ "${#label}" -le 63 ] || return 1

		case "$label" in
			-*|*-)
				return 1
				;;
		esac

		if [ "$domain" = "$label" ]; then

			break

		fi

		domain="${domain#*.}"

	done

	return 0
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

	return 0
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

valid_port_rule() {
	local rule destination protocol ports

	rule="$1"

	destination="${rule%%:*}"

	rule="${rule#*:}"

	protocol="${rule%%:*}"

	ports="${rule#*:}"

	case "$destination" in
		router|lan|internet)
			;;
		*)
			return 1
			;;
	esac

	case "$protocol" in
		tcp|udp|both)
			;;
		*)
			return 1
			;;
	esac

	valid_port_range "$ports"
}

get_profiles() {
	local profile

	for profile in $(uci show networkplus |
		sed -n 's/^networkplus\.\([a-zA-Z0-9_][a-zA-Z0-9_]*\)=profile$/\1/p'); do

		valid_profile "$profile" || continue
		printf '%s\n' "$profile"

	done
}

get_networks() {

	uci show networkplus |
		sed -n 's/^networkplus\.\(np_kids[0-9][0-9]*\)=kids$/\1/p'
}

get_profile_value() {
	local profile option fallback value

	profile="$1"
	option="$2"
	fallback="$3"

	value="$(uci -q get "networkplus.$profile.$option")"

	printf '%s\n' "${value:-$fallback}"
}

get_next_id() {
	local index id

	index=1

	while [ "$index" -le 9999 ]; do

		id="custom$index"

		if ! uci -q get "networkplus.$id" >/dev/null; then

			echo "$id"

			return 0

		fi

		index=$((index + 1))

	done

	return 1
}

check_pending_changes() {

	if [ -n "$(uci changes networkplus)" ]; then

		echo "Error: Pending Network+ configuration changes"

		return 1

	fi

	return 0
}

profile_in_use() {
	local profile network day entry option

	profile="$1"

	for network in $(get_networks); do

		for option in active_profile default_profile override_profile; do

			if [ "$(uci -q get "networkplus.$network.$option")" = "$profile" ]; then

				return 0

			fi

		done

		for day in $DAYS; do

			for entry in $(uci -q get "networkplus.$network.schedule_$day"); do

				if [ "${entry#*:}" = "$profile" ]; then

					return 0

				fi

			done

		done

	done

	return 1
}

profile_name_exists() {
	local name exclude profile current_name

	name="$1"
	exclude="$2"

	name="$(printf '%s' "$name" | LC_ALL=C tr 'A-Z' 'a-z')"

	for profile in $(get_profiles); do

		[ "$profile" = "$exclude" ] && continue

		current_name="$(uci -q get "networkplus.$profile.name")"

		current_name="$(printf '%s' "$current_name" | LC_ALL=C tr 'A-Z' 'a-z')"

		if [ "$current_name" = "$name" ]; then

			return 0

		fi

	done

	return 1
}

add_profile_json() {
	local profile name builtin wifi internet lan
	local url_filter port_filter domain rule

	profile="$1"

	name="$(get_profile_value "$profile" name "$profile")"

	wifi="$(get_profile_value "$profile" wifi 0)"
	internet="$(get_profile_value "$profile" internet none)"
	lan="$(get_profile_value "$profile" lan none)"

	url_filter="$(get_profile_value "$profile" url_filter none)"
	port_filter="$(get_profile_value "$profile" port_filter none)"

	builtin=0

	if is_builtin "$profile"; then

		builtin=1

	fi

	json_add_object ""

	json_add_string "id" "$profile"
	json_add_string "name" "$name"

	json_add_boolean "builtin" "$builtin"
	json_add_boolean "wifi" "$wifi"

	json_add_string "internet" "$internet"
	json_add_string "lan" "$lan"

	json_add_string "url_filter" "$url_filter"

	json_add_array "url_list"

	for domain in $(uci -q get "networkplus.$profile.url_list"); do

		json_add_string "" "$domain"

	done

	json_close_array

	json_add_string "port_filter" "$port_filter"

	json_add_array "port_list"

	for rule in $(uci -q get "networkplus.$profile.port_list"); do

		json_add_string "" "$rule"

	done

	json_close_array

	if profile_in_use "$profile"; then

		json_add_boolean "in_use" 1

	else

		json_add_boolean "in_use" 0

	fi

	json_close_object
}

list_profiles() {
	local profile

	json_init

	json_add_array "profiles"

	for profile in $(get_profiles); do

		add_profile_json "$profile"

	done

	json_close_array

	json_dump
}

get_profile() {
	local profile

	profile="$1"

	valid_profile "$profile" || {

		echo "Error: Invalid profile"

		return 1

	}

	json_init

	json_add_array "profiles"

	add_profile_json "$profile"

	json_close_array

	json_dump
}

validate_profile_data() {
	local name wifi internet lan
	local url_filter url_list
	local port_filter port_list
	local domain rule

	name="$1"
	wifi="$2"
	internet="$3"
	lan="$4"

	url_filter="$5"
	url_list="$6"

	port_filter="$7"
	port_list="$8"

	valid_name "$name" || {

		echo "Error: Invalid profile name"

		return 1

	}

	valid_boolean "$wifi" || {

		echo "Error: Invalid Wi-Fi setting"

		return 1

	}

	valid_access "$internet" || {

		echo "Error: Invalid Internet access setting"

		return 1

	}

	valid_access "$lan" || {

		echo "Error: Invalid LAN access setting"

		return 1

	}

	valid_filter "$url_filter" || {

		echo "Error: Invalid URL filter"

		return 1

	}

	valid_filter "$port_filter" || {

		echo "Error: Invalid port filter"

		return 1

	}

	if [ "$url_filter" != "none" ]; then

		for domain in $url_list; do

			if ! valid_domain "$domain"; then

				echo "Error: Invalid domain: $domain"

				return 1

			fi

		done

	fi

	if [ "$port_filter" != "none" ]; then

		for rule in $port_list; do

			if ! valid_port_rule "$rule"; then

				echo "Error: Invalid port rule: $rule"

				return 1

			fi

		done

	fi

	return 0
}

save_profile_data() {
	local profile name wifi internet lan
	local url_filter url_list
	local port_filter port_list
	local domain rule option builtin legacy_domoticz

	profile="$1"
	[ "$profile" != "failsafe" ] || return 1
	[ "$(uci -q get "networkplus.$profile.hidden")" != "1" ] || return 1
	name="$2"
	wifi="$3"
	internet="$4"
	lan="$5"

	url_filter="$6"
	url_list="$7"

	port_filter="$8"
	port_list="$9"

	builtin=0
	legacy_domoticz=0
	if is_builtin "$profile"; then
		builtin=1
		legacy_domoticz="$(get_profile_value "$profile" domoticz 0)"
	fi

	uci set "networkplus.$profile=profile" || return 1

	uci set "networkplus.$profile.name=$name" || return 1
	uci set "networkplus.$profile.builtin=$builtin" || return 1

	uci set "networkplus.$profile.wifi=$wifi" || return 1
	uci set "networkplus.$profile.internet=$internet" || return 1
	uci set "networkplus.$profile.lan=$lan" || return 1

	uci set "networkplus.$profile.url_filter=$url_filter" || return 1
	uci set "networkplus.$profile.port_filter=$port_filter" || return 1

	# Compatibility with the existing firewall backend.

	uci set "networkplus.$profile.domoticz=$legacy_domoticz" || return 1
	uci set "networkplus.$profile.filter=none" || return 1

	for option in url_list port_list; do

		if uci -q get "networkplus.$profile.$option" >/dev/null; then

			uci delete "networkplus.$profile.$option" || return 1

		fi

	done

	if [ "$url_filter" != "none" ]; then

		for domain in $url_list; do

			domain="$(printf '%s' "$domain" | LC_ALL=C tr 'A-Z' 'a-z')"

			uci add_list "networkplus.$profile.url_list=$domain" || return 1

		done

	fi

	if [ "$port_filter" != "none" ]; then

		for rule in $port_list; do

			uci add_list "networkplus.$profile.port_list=$rule" || return 1

		done

	fi

	return 0
}

create_profile() {
	local profile name

	name="$1"

	check_pending_changes || return 1

	validate_profile_data "$@" || return 1

	if profile_name_exists "$name" ""; then

		echo "Error: Profile name already exists"

		return 1

	fi

	profile="$(get_next_id)" || {

		echo "Error: No available profile ID"

		return 1

	}

	if ! save_profile_data "$profile" "$@"; then

		uci revert networkplus

		echo "Error: Failed to create profile"

		return 1

	fi

	if ! uci commit networkplus; then

		uci revert networkplus

		echo "Error: Failed to save profile"

		return 1

	fi

	json_init

	json_add_boolean "success" 1
	json_add_string "id" "$profile"

	json_dump
}

stage_modify_profile() {
	local profile name

	[ "$#" -eq 9 ] || return 1
	profile="$1"
	shift
	name="$1"

	valid_profile "$profile" || {
		echo "Error: Invalid profile"
		return 1
	}

	check_pending_changes || return 1
	validate_profile_data "$@" || return 1

	if profile_name_exists "$name" "$profile"; then
		echo "Error: Profile name already exists"
		return 1
	fi

	if ! save_profile_data "$profile" "$@"; then
		echo "Error: Failed to modify profile"
		return 1
	fi

	return 0
}

modify_profile() {
	valid_profile "$1" || {
		echo "Error: Invalid or internal profile"
		return 1
	}
	sh /usr/lib/networkplus/kids-access.sh update_profile "$@"
}

delete_profile() {
	local profile

	profile="$1"

	valid_profile "$profile" || {

		echo "Error: Invalid profile"

		return 1

	}

	if is_builtin "$profile"; then

		echo "Error: Built-in profiles cannot be deleted"

		return 1

	fi

	if profile_in_use "$profile"; then

		echo "Error: Profile is currently in use"

		return 1

	fi

	check_pending_changes || return 1

	if ! uci delete "networkplus.$profile"; then

		uci revert networkplus

		echo "Error: Failed to delete profile"

		return 1

	fi

	if ! uci commit networkplus; then

		uci revert networkplus

		echo "Error: Failed to save configuration"

		return 1

	fi

	echo "OK"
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

# Library mode: the caller holds the lock and owns the transaction.
if [ "${NETWORKPLUS_PROFILES_LIBRARY:-0}" = "1" ]; then
	return 0
fi

case "$1" in

	list)

		run_locked list_profiles

		;;

	get)

		run_locked get_profile "$2"

		;;

	create)

		shift

		if [ "$#" -ne 8 ]; then

			echo "Error: Invalid number of arguments"

			exit 1

		fi

		run_locked create_profile "$@"

		;;

	modify)

		shift

		if [ "$#" -ne 9 ]; then

			echo "Error: Invalid number of arguments"

			exit 1

		fi

		modify_profile "$@"

		;;

	delete)

		run_locked delete_profile "$2"

		;;

	*)

		echo "Usage:"
		echo "  $0 list"
		echo "  $0 get PROFILE"
		echo "  $0 create NAME WIFI INTERNET LAN URL_FILTER URL_LIST PORT_FILTER PORT_LIST"
		echo "  $0 modify PROFILE NAME WIFI INTERNET LAN URL_FILTER URL_LIST PORT_FILTER PORT_LIST"
		echo "  $0 delete PROFILE"

		exit 1

		;;

esac
