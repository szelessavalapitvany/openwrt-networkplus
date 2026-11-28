toggle_client() (
	local method="$1" id public previous desired changed
	umask 077
	id=$(jq -r '.id // empty')
	valid_client_id "$id" || { wg_error invalid_client; return; }
	lock_network || { wg_error lock_failed; return; }
	owned_client "$id" || { wg_error client_not_found; return; }
	if [ -n "$(uci changes network)" ]; then wg_error pending_network_changes; return; fi
	public=$(uci -q get "network.$id.public_key")
	previous=$(uci -q get "network.$id.disabled")
	[ "$previous" = 1 ] || previous=0
	case "$method" in disable) desired=1;; enable) desired=0;; *) wg_error configuration_failed; return;; esac
	changed=0
	if wg show "$WG_IF" >/dev/null 2>&1; then
		if [ "$desired" = 1 ]; then
			wg set "$WG_IF" peer "$public" remove || { wg_error deactivation_failed; return; }
		else
			activate_peer "$id" || { wg_error activation_failed; return; }
		fi
		changed=1
	elif [ "$desired" = 0 ]; then wg_error wireguard_not_running; return; fi
	if ! uci set "network.$id.disabled=$desired" || ! uci commit network; then
		uci -q revert "network.$id"
		if [ "$changed" = 1 ]; then
			if [ "$previous" = 1 ]; then wg set "$WG_IF" peer "$public" remove || { wg_error rollback_failed; return; }
			else activate_peer "$id" || { wg_error rollback_failed; return; }; fi
		fi
		wg_error configuration_failed; return
	fi
	json_init; json_add_boolean success 1; json_add_string id "$id"; json_dump
)
