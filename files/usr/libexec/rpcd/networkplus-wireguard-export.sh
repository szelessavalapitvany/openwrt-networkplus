wg_error() {
	json_init
	json_add_boolean success 0
	json_add_string error "$1"
	json_dump
}
export_client() (
	local id conf host port cfg key public svg
	id=$(jq -r '.id // empty')
	valid_client_id "$id" || { wg_error invalid_client; return; }
	lock_network || { wg_error lock_failed; return; }
	owned_client "$id" || { wg_error client_not_found; return; }
	get_ddns
	host="$DDNS_HOST"
	port=$(uci -q get "network.$WG_IF.listen_port")
	case "$host" in ''|*[!a-zA-Z0-9.-]*) wg_error ddns_not_configured; return;; esac
	case "$port" in ''|*[!0-9]*) wg_error invalid_port; return;; esac
	[ "$port" -ge 1 ] && [ "$port" -le 65535 ] || { wg_error invalid_port; return; }
	conf="$WG_DIR/$id.conf"
	[ -s "$conf" ] || { wg_error configuration_not_available; return; }
	key=$(awk -F ' = ' '/^PrivateKey = / {print $2; exit}' "$conf")
	public=$(printf '%s\n' "$key" | wg pubkey 2>/dev/null)
	if [ -z "$public" ] || [ "$public" != "$(uci -q get "network.$id.public_key")" ] || [ "$(awk -F ' = ' '/^PresharedKey = / {print $2; exit}' "$conf")" != "$(uci -q get "network.$id.preshared_key")" ]; then wg_error key_mismatch; return; fi
	cfg=$(awk -v endpoint="$host:$port" '/^Endpoint[[:space:]]*=/{print "Endpoint = " endpoint;next}{print}' "$conf")
	case "$1" in
		qrcode)
			svg=$(printf '%s\n' "$cfg" | qrencode -t SVG -o - 2>/dev/null)
			[ -n "$svg" ] || { wg_error qrcode_failed; return; }
			json_init; json_add_string svg "$svg"; json_dump;;
		download) json_init; json_add_string config "$cfg"; json_dump;;
	esac
)
