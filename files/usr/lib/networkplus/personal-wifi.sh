#!/bin/sh

set -f
umask 077
LOCK_DIR=/var/lock/networkplus-wifi
BACKUP_DIR=""

fail() {
	printf 'Error: %s\n' "$*"
	return 1
}

get_radios() {
	local radio band disabled
	for radio in $(uci -X show wireless | sed -n 's/^wireless\.\(.*\)=wifi-device$/\1/p'); do
		band="$(uci -q get "wireless.$radio.band")"
		case "$band" in 2g|5g|6g) ;; *) continue ;; esac
		disabled="$(uci -q get "wireless.$radio.disabled")"
		printf '%s %s %s\n' "$radio" "$band" "${disabled:-0}"
	done
}

is_personal() {
	case "$1" in ''|*[!a-zA-Z0-9_]*) return 1 ;; esac
	[ "$(uci -q get "wireless.$1")" = wifi-iface ] &&
	[ "$(uci -q get "wireless.$1.mode")" = ap ] &&
	[ "$(uci -q get "wireless.$1.network")" = lan ]
}

get_interfaces() {
	local section
	for section in $(uci -X show wireless | sed -n 's/^wireless\.\(.*\)=wifi-iface$/\1/p'); do
		is_personal "$section" && printf '%s\n' "$section"
	done
}

list_networks() {
	local section radio band disabled radio_disabled
	. /usr/share/libubox/jshn.sh
	json_init
	json_add_array networks
	for section in $(get_interfaces); do
		radio="$(uci -q get "wireless.$section.device")"
		band="$(uci -q get "wireless.$radio.band")"
		disabled="$(uci -q get "wireless.$section.disabled")"
		radio_disabled="$(uci -q get "wireless.$radio.disabled")"
		json_add_object ''
		json_add_string id "$section"
		json_add_string ssid "$(uci -q get "wireless.$section.ssid")"
		json_add_string radio "$radio"
		json_add_string band "$band"
		json_add_string encryption "$(uci -q get "wireless.$section.encryption")"
		json_add_boolean enabled "$([ "$disabled" = 1 ] && echo 0 || echo 1)"
		json_add_boolean radio_enabled "$([ "$radio_disabled" = 1 ] && echo 0 || echo 1)"
		json_close_object
	done
	json_close_array
	json_dump
}

validate() {
	local ssid="$1" key="$2" encryption="$3" radios="$4" enabled="$5" radio seen=" " band
	local n
	n=$(printf '%s' "$ssid" | wc -c)
	[ "$n" -ge 1 ] && [ "$n" -le 32 ] || { fail 'Invalid SSID'; return 1; }
	if printf '%s' "$ssid$key" | LC_ALL=C grep -q '[[:cntrl:]]'; then fail 'Invalid characters'; return 1; fi
	case "$enabled" in 0|1) ;; *) fail 'Invalid enabled state'; return 1 ;; esac
	case "$encryption" in
		psk2|psk-mixed|sae|sae-mixed)
			n=$(printf '%s' "$key" | wc -c)
			[ "$n" -ge 8 ] && [ "$n" -le 63 ] || { fail 'Password must be 8-63 bytes'; return 1; } ;;
		none) [ -z "$key" ] || { fail 'Open network must not have a password'; return 1; } ;;
		*) fail 'Unsupported encryption'; return 1 ;;
	esac
	[ -n "$radios" ] || { fail 'No radio selected'; return 1; }
	for radio in $radios; do
		case "$radio" in *[!a-zA-Z0-9_]*) fail 'Invalid radio'; return 1 ;; esac
		case "$seen" in *" $radio "*) fail 'Duplicate radio'; return 1 ;; esac
		seen="$seen$radio "
		[ "$(uci -q get "wireless.$radio")" = wifi-device ] || { fail 'Invalid radio'; return 1; }
		band="$(uci -q get "wireless.$radio.band")"
		case "$band" in 2g|5g) ;; 6g) [ "$encryption" = sae ] || { fail '6 GHz requires WPA3'; return 1; } ;; *) fail 'Invalid radio band'; return 1 ;; esac
		if [ "$enabled" = 1 ] && [ "$(uci -q get "wireless.$radio.disabled")" = 1 ]; then
			fail 'Selected radio is disabled; enable it in OpenWrt first'; return 1
		fi
	done
	[ "$seen" != ' ' ] || { fail 'No radio selected'; return 1; }
}

configure_iface() {
	local section="$1" radio="$2" ssid="$3" key="$4" encryption="$5" enabled="$6"
	uci set "wireless.$section=wifi-iface" &&
	uci set "wireless.$section.device=$radio" &&
	uci set "wireless.$section.network=lan" &&
	uci set "wireless.$section.mode=ap" &&
	uci set "wireless.$section.ssid=$ssid" &&
	uci set "wireless.$section.encryption=$encryption" &&
	{ if [ "$encryption" = none ]; then uci -q delete "wireless.$section.key" || :; else uci set "wireless.$section.key=$key"; fi; } &&
	uci set "wireless.$section.disabled=$((1-enabled))" &&
	uci set "wireless.$section.wps_pushbutton=0"
}

new_iface() {
	local radio="$1" section
	shift
	section="np_personal_$(cat /proc/sys/kernel/random/uuid | tr -d '-')"
	[ -n "$section" ] && ! uci -q get "wireless.$section" >/dev/null || { fail 'Cannot allocate interface identifier'; return 1; }
	configure_iface "$section" "$radio" "$@"
}

create_network() {
	local ssid="$1" key="$2" encryption="$3" radios="$4" enabled="$5" radio
	[ "$encryption" != none ] || { fail 'New networks require encryption'; return 1; }
	validate "$@" || return 1
	for radio in $radios; do
		new_iface "$radio" "$ssid" "$key" "$encryption" "$enabled" || return 1
	done
}

modify_network() {
	local section="$1" ssid="$2" key="$3" encryption="$4" radio="$5" enabled="$6"
	check_target "$section" "$7" "$8" || return 1
	is_personal "$section" || { fail 'Not a LAN access point'; return 1; }
	[ "$radio" = "$(uci -q get "wireless.$section.device")" ] || { fail 'Existing interface radio cannot be changed in this version'; return 1; }
	[ "$encryption" != none ] || [ "$(uci -q get "wireless.$section.encryption")" = none ] || { fail 'Cannot remove encryption'; return 1; }
	validate "$ssid" "$key" "$encryption" "$radio" "$enabled" || return 1
	configure_iface "$section" "$radio" "$ssid" "$key" "$encryption" "$enabled"
}

check_target() {
	is_personal "$1" &&
	[ "$(uci -q get "wireless.$1.ssid")" = "$2" ] &&
	[ "$(uci -q get "wireless.$1.device")" = "$3" ] || {
		fail 'Wi-Fi configuration changed; refresh the list'; return 1;
	}
}

delete_network() {
	check_target "$1" "$2" "$3" || return 1
	is_personal "$1" || { fail 'Not a LAN access point'; return 1; }
	uci delete "wireless.$1"
}

# Group only equivalent LAN access points, never unrelated networks.
get_group() {
	local anchor="$1" section ssid key encryption disabled radio seen=" " members=""
	is_personal "$anchor" || { fail 'Not a LAN access point'; return 1; }
	ssid="$(uci -q get "wireless.$anchor.ssid")"
	key="$(uci -q get "wireless.$anchor.key")"
	encryption="$(uci -q get "wireless.$anchor.encryption")"
	disabled="$(uci -q get "wireless.$anchor.disabled")"
	[ "$disabled" = 1 ] || disabled=0
	for section in $(get_interfaces); do
		[ "$(uci -q get "wireless.$section.ssid")" = "$ssid" ] || continue
		[ "$(uci -q get "wireless.$section.key")" = "$key" ] || continue
		[ "$(uci -q get "wireless.$section.encryption")" = "$encryption" ] || continue
		if [ "$(uci -q get "wireless.$section.disabled")" = 1 ]; then
			[ "$disabled" = 1 ] || continue
		else
			[ "$disabled" = 0 ] || continue
		fi
		radio="$(uci -q get "wireless.$section.device")"
		case "$seen" in *" $radio "*) fail 'Multiple matching interfaces on one radio'; return 1 ;; esac
		seen="$seen$radio "
		members="$members $section"
	done
	printf '%s\n' $members | sort
}

check_group() {
	local actual expected
	check_target "$1" "$2" "$3" || return 1
	actual=$(get_group "$1") || { printf '%s\n' "$actual"; return 1; }
	expected=$(printf '%s\n' $4 | sort)
	[ -n "$actual" ] && [ "$actual" = "$expected" ] || { fail 'Wi-Fi group changed; refresh the list'; return 1; }
	GROUP_MEMBERS="$actual"
}

modify_group() {
	local anchor="$1" ssid="$2" key="$3" encryption="$4" radios="$5" enabled="$6"
	local section radio existing=" " remove=""
	check_group "$anchor" "$7" "$8" "$9" || return 1
	[ "$encryption" != none ] || [ "$(uci -q get "wireless.$anchor.encryption")" = none ] || { fail 'Cannot remove encryption'; return 1; }
	validate "$ssid" "$key" "$encryption" "$radios" "$enabled" || return 1
	for section in $GROUP_MEMBERS; do
		radio="$(uci -q get "wireless.$section.device")"
		case " $radios " in
			*" $radio "*)
				configure_iface "$section" "$radio" "$ssid" "$key" "$encryption" "$enabled" || return 1
				existing="$existing$radio "
				;;
			*) remove="$section $remove" ;;
		esac
	done
	for radio in $radios; do
		case "$existing" in *" $radio "*) continue ;; esac
		[ "$encryption" != none ] || { fail 'Set a password before adding a radio to an open network'; return 1; }
		new_iface "$radio" "$ssid" "$key" "$encryption" "$enabled" || return 1
	done
	for section in $remove; do
		uci delete "wireless.$section" || return 1
	done
}

delete_group() {
	local section remove=""
	check_group "$1" "$2" "$3" "$4" || return 1
	for section in $GROUP_MEMBERS; do remove="$section $remove"; done
	for section in $remove; do uci delete "wireless.$section" || return 1; done
}

cleanup() {
	[ -z "$BACKUP_DIR" ] || rm -rf "$BACKUP_DIR"
	rmdir "$LOCK_DIR" 2>/dev/null
}

run_locked() {
	mkdir -p /var/lock || return 1
	mkdir "$LOCK_DIR" 2>/dev/null || { fail 'Another Wi-Fi operation is running'; return 1; }
	trap cleanup EXIT
	if [ -n "$(uci changes wireless)" ]; then fail 'Pending wireless changes'; return 1; fi
	[ "$(uci -q get network.lan)" = interface ] || { fail 'LAN interface not found'; return 1; }
	BACKUP_DIR=$(mktemp -d /tmp/networkplus-personal.XXXXXX) || return 1
	cp -p /etc/config/wireless "$BACKUP_DIR/wireless" || return 1
	if ! "$@"; then
		uci revert wireless
		return 1
	fi
	if ! uci commit wireless || ! wifi reload >/dev/null 2>&1; then
		uci revert wireless
		if ! cp -p "$BACKUP_DIR/wireless" /etc/config/wireless; then
			printf 'Error: Restore failed. Backup: %s\n' "$BACKUP_DIR"
			BACKUP_DIR=""
			return 1
		fi
		wifi reload >/dev/null 2>&1 || { fail 'Configuration restored but Wi-Fi reload failed'; return 1; }
		fail 'Wi-Fi configuration failed; previous configuration restored'
		return 1
	fi
	printf 'OK\n'
}

case "$1" in
	radios) get_radios ;;
	list) list_networks ;;
	create) shift; [ "$#" = 5 ] || { fail 'Expected SSID PASSWORD ENCRYPTION RADIOS ENABLED'; exit 1; }; run_locked create_network "$@" ;;
	modify) shift; [ "$#" = 8 ] || { fail 'Expected ID SSID PASSWORD ENCRYPTION RADIO ENABLED OLD_SSID OLD_RADIO'; exit 1; }; run_locked modify_network "$@" ;;
	group_modify) shift; [ "$#" = 9 ] || { fail 'Expected ID SSID PASSWORD ENCRYPTION RADIOS ENABLED OLD_SSID OLD_RADIO MEMBERS'; exit 1; }; run_locked modify_group "$@" ;;
	group_delete) shift; [ "$#" = 4 ] || { fail 'Expected ID OLD_SSID OLD_RADIO MEMBERS'; exit 1; }; run_locked delete_group "$@" ;;
	delete) shift; [ "$#" = 3 ] || { fail 'Expected ID OLD_SSID OLD_RADIO'; exit 1; }; run_locked delete_network "$@" ;;
	*) echo 'Usage: personal-wifi.sh {radios|list|create|modify|delete|group_modify|group_delete}'; exit 1 ;;
esac
