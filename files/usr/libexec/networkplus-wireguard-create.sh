collect_allowed_ips() {
	local ips
	config_get ips "$1" allowed_ips
	USED_IPS="$USED_IPS $ips"
}
# Restore a managed peer from its persisted UCI settings, without restarting VPN.
activate_peer() {
	local id="$1" public allowed psk tmp result
	owned_client "$id" || return 1
	public=$(uci -q get "network.$id.public_key") || return 1
	allowed=$(uci -q get "network.$id.allowed_ips") || return 1
	psk=$(uci -q get "network.$id.preshared_key") || return 1
	[ -n "$public" ] && [ -n "$allowed" ] && [ -n "$psk" ] || return 1
	tmp=$(mktemp /tmp/np-wg-psk.XXXXXX) || return 1
	printf '%s\n' "$psk" > "$tmp" || { rm -f "$tmp"; return 1; }
	wg set "$WG_IF" peer "$public" preshared-key "$tmp" allowed-ips "$allowed"
	result=$?
	rm -f "$tmp"
	return "$result"
}
create_client() (
	local name id i address private public server_public psk vpn_address prefix
	local host port lan_dev lan_network conf tmp psk_tmp USED_IPS
	umask 077
	name=$(jq -er '.name | strings | select(length > 0 and length <= 80) | select(explode | all(. >= 32 and . != 127))') || { wg_error invalid_name; return; }
	lock_network || { wg_error lock_failed; return; }
	owned_interface || { wg_error not_initialized; return; }
	get_ddns
	host="$DDNS_HOST"
	case "$host" in ''|*[!a-zA-Z0-9.-]*) wg_error ddns_not_configured; return;; esac
	if ! wg show "$WG_IF" >/dev/null 2>&1; then wg_error wireguard_not_running; return; fi
	vpn_address=$(uci -q get "network.$WG_IF.addresses")
	valid_vpn_address "$vpn_address" || { wg_error unsupported_vpn_network; return; }
	prefix=${vpn_address%.*}
	if [ -n "$(uci changes network)" ]; then wg_error pending_network_changes; return; fi
	port=$(wg show "$WG_IF" listen-port) || { wg_error wireguard_not_running; return; }
	server_public=$(wg show "$WG_IF" public-key) || { wg_error wireguard_not_running; return; }
	lan_dev=$(ubus call network.interface.lan status | jq -r '.l3_device // empty')
	[ -n "$lan_dev" ] || { wg_error lan_not_found; return; }
	lan_network=$(ip -4 route show dev "$lan_dev" scope link | awk '$1 ~ /^[0-9.]+\/[0-9]+$/ {print $1; exit}')
	[ -n "$lan_network" ] || { wg_error lan_not_found; return; }
	if route_overlap "$lan_network" "$prefix.0"; then wg_error vpn_network_conflict; return; fi
	USED_IPS=""
	config_load network
	config_foreach collect_allowed_ips "$WG_TYPE"
	USED_IPS="$USED_IPS $(wg show "$WG_IF" allowed-ips | cut -f2- | tr ',' ' ')"
	mkdir -p "$WG_DIR" && chmod 700 "$WG_DIR" || { wg_error file_creation_failed; return; }
	i=2
	while [ "$i" -le 254 ]; do
		address="$prefix.$i"
		id="np_wg_client$((i - 1))"
		if ! uci -q get "network.$id" >/dev/null 2>&1 && [ ! -e "$WG_DIR/$id.conf" ] &&
			! printf '%s\n' "$USED_IPS" | awk -v ip="$address" '
			function number(s,a){split(s,a,".");return a[1]*16777216+a[2]*65536+a[3]*256+a[4]}
			{for(i=1;i<=NF;i++){if($i !~ /^[0-9.]+\/[0-9]+$/)continue;split($i,a,"/");if(a[2]<0||a[2]>32)continue;block=2^(32-a[2]);if(int(number(ip)/block)==int(number(a[1])/block))found=1}}
			END{exit(found?0:1)}'; then break; fi
		i=$((i + 1))
	done
	[ "$i" -le 254 ] || { wg_error no_free_address; return; }
	private=$(wg genkey) && public=$(printf '%s\n' "$private" | wg pubkey) && psk=$(wg genpsk) || { wg_error key_generation_failed; return; }
	conf="$WG_DIR/$id.conf"
	tmp=$(mktemp "$WG_DIR/.client.XXXXXX") || { wg_error file_creation_failed; return; }
	trap 'rm -f "$tmp"' EXIT
	if ! cat > "$tmp" <<CONFIG
[Interface]
PrivateKey = $private
Address = $address/32

[Peer]
PublicKey = $server_public
PresharedKey = $psk
Endpoint = $host:$port
AllowedIPs = $prefix.0/24, $lan_network
PersistentKeepalive = 25
CONFIG
	then wg_error file_creation_failed; return; fi
	if ! uci set "network.$id=$WG_TYPE" || ! uci set "network.$id.np_managed=1" || ! uci set "network.$id.description=$name" || ! uci set "network.$id.public_key=$public" || ! uci set "network.$id.preshared_key=$psk" || ! uci add_list "network.$id.allowed_ips=$address/32"; then
		uci -q revert "network.$id"; wg_error configuration_failed; return
	fi
	if ! activate_peer "$id"; then
		wg set "$WG_IF" peer "$public" remove >/dev/null 2>&1 || true
		uci -q revert "network.$id"; wg_error activation_failed; return
	fi
	if ! mv "$tmp" "$conf"; then
		wg set "$WG_IF" peer "$public" remove >/dev/null 2>&1 || true
		uci -q revert "network.$id"; wg_error file_creation_failed; return
	fi
	if ! uci commit network; then
		wg set "$WG_IF" peer "$public" remove >/dev/null 2>&1 || true
		uci -q revert "network.$id"; rm -f "$conf"; wg_error configuration_failed; return
	fi
	json_init; json_add_boolean success 1; json_add_string id "$id"; json_add_string name "$name"; json_add_string address "$address"; json_dump
)
