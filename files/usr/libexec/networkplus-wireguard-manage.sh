manage_client() (
	local method="$1" request id name public conf removed
	umask 077
	request=$(cat)
	id=$(printf '%s' "$request" | jq -r '.id // empty')
	valid_client_id "$id" || { wg_error invalid_client; return; }
	lock_network || { wg_error lock_failed; return; }
	owned_client "$id" || { wg_error client_not_found; return; }
	if [ -n "$(uci changes network)" ]; then wg_error pending_network_changes; return; fi
	public=$(uci -q get "network.$id.public_key")
	conf="$WG_DIR/$id.conf"
	case "$method" in
		rename)
			name=$(printf '%s' "$request" | jq -er '.name | strings | select(length > 0 and length <= 80) | select(explode | all(. >= 32 and . != 127))') || { wg_error invalid_name; return; }
			if ! uci set "network.$id.description=$name" || ! uci commit network; then
				uci -q revert "network.$id"; wg_error configuration_failed; return
			fi;;
		delete)
			removed=0
			if wg show "$WG_IF" >/dev/null 2>&1 && wg show "$WG_IF" peers | grep -Fxq "$public"; then
				wg set "$WG_IF" peer "$public" remove || { wg_error deactivation_failed; return; }
				removed=1
			fi
			if ! uci delete "network.$id" || ! uci commit network; then
				uci -q revert "network.$id"
				if [ "$removed" = 1 ]; then activate_peer "$id" || { wg_error rollback_failed; return; }; fi
				wg_error configuration_failed; return
			fi
			rm -f "$conf" || { wg_error file_removal_failed; return; };;
	esac
	json_init; json_add_boolean success 1; json_add_string id "$id"; json_dump
)
