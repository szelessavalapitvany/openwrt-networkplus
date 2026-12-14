# Accept only private IPv4 /24 networks with the server at .1.
valid_vpn_address() {
	case "$1" in ''|*[!0-9./]*) return 1;; esac
	printf '%s\n' "$1" | awk -F '[./]' '
	NF==5 && $5==24 && $4==1 {
		for(i=1;i<=5;i++) if($i !~ /^(0|[1-9][0-9]*)$/ || $i>255) exit 1
		if($1==10 || ($1==172 && $2>=16 && $2<=31) || ($1==192 && $2==168)) ok=1
	} END {exit !ok}'
}

# Detect overlap with active IPv4 routes (including other routing tables).
route_overlap() {
	printf '%s\n' "$1" | awk -v target="$2" '
	function ip(s,a){split(s,a,".");return a[1]*16777216+a[2]*65536+a[3]*256+a[4]}
	{for(i=1;i<=NF;i++) if($i ~ /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+(\/[0-9]+)?$/){
		# Only the destination: skip via, src, and other address attributes.
		if(i>2 || (i==2 && $1 !~ /^(local|broadcast|unreachable|blackhole|prohibit|throw|nat)$/)) break
		split($i,a,"/"); n=(a[2]==""?32:a[2]+0); if(n<1||n>32) break
		b=2^(32-n); low=int(ip(a[1])/b)*b; t=int(ip(target)/256)*256
		if(low<=t+255 && low+b-1>=t) found=1
		break
	}}
	END {exit !found}'
}

# Configured static networks and routes, including interfaces currently down.
collect_static() {
	local section="$1" addresses mask a
	config_get addresses "$section" ipaddr
	config_get mask "$section" netmask
	for a in $addresses; do
		case "$a" in */*) printf '%s\n' "$a";;
			*) if [ -n "$mask" ]; then
				printf '%s %s\n' "$a" "$mask" | awk '{n=0;split($2,m,".");for(i=1;i<=4;i++){v=m[i];while(v>0){n++;v=(v*2)%256}};print $1 "/" n}'
			else printf '%s/32\n' "$a"; fi;;
		esac
	done
	config_get addresses "$section" addresses
	for a in $addresses; do printf '%s\n' "$a"; done
}

collect_route() {
	local target mask
	config_get target "$1" target
	config_get mask "$1" netmask
	[ -n "$target" ] || return 0
	case "$target" in */*) printf '%s\n' "$target";; *)
		if [ -n "$mask" ]; then
			printf '%s %s\n' "$target" "$mask" | awk '{n=0;split($2,m,".");for(i=1;i<=4;i++){v=m[i];while(v>0){n++;v=(v*2)%256}};print $1 "/" n}'
		else printf '%s/32\n' "$target"; fi;;
	esac
}

zone_count() {
	local name
	config_get name "$1" name
	case "$name" in lan) LAN_ZONES=$((LAN_ZONES+1));; wan) WAN_ZONES=$((WAN_ZONES+1));; np_wg) NP_ZONES=$((NP_ZONES+1));; esac
}

port_check() {
	local p proto
	config_get proto "$1" proto
	config_get p "$1" listen_port
	[ "$proto" = wireguard ] && [ "$p" = "$PORT" ] && PORT_USED=1
	return 0
}

rollback_init() {
	ifdown "$WG_IF" >/dev/null 2>&1 || true
	uci -q delete "network.$WG_IF" || true
	uci -q delete firewall.np_wg || true
	uci -q delete firewall.np_wg_lan || true
	uci -q delete firewall.np_wg_port || true
	uci commit network >/dev/null 2>&1 || return 1
	uci commit firewall >/dev/null 2>&1 || return 1
	ubus call network reload >/dev/null 2>&1 || return 1
	fw4 reload >/dev/null 2>&1
}

initialize_wireguard() (
	local request addr PORT prefix routes configured server_key hex i LAN_ZONES WAN_ZONES NP_ZONES PORT_USED

	umask 077

	request=$(cat)
	addr=$(printf '%s' "$request" | jq -er '.address | strings') || { wg_error invalid_vpn_address; return; }
	PORT=$(printf '%s' "$request" | jq -er '.port | numbers | select(.==floor and .>=1 and .<=65535)') || { wg_error invalid_port; return; }

	case "$PORT" in ''|*[!0-9]*) wg_error invalid_port; return;; esac

	valid_vpn_address "$addr" || { wg_error invalid_vpn_address; return; }

	prefix=${addr%.*}

	lock_network || { wg_error lock_failed; return; }

	if owned_interface; then wg_error already_initialized; return; fi

	if [ -n "$(uci changes network)$(uci changes firewall)" ]; then wg_error pending_network_changes; return; fi

	for i in network.$WG_IF firewall.np_wg firewall.np_wg_lan firewall.np_wg_port; do
		if uci -q get "$i" >/dev/null 2>&1; then wg_error configuration_conflict; return; fi
	done

	if ip link show "$WG_IF" >/dev/null 2>&1; then wg_error configuration_conflict; return; fi

	LAN_ZONES=0
	WAN_ZONES=0
	NP_ZONES=0

	config_load firewall
	config_foreach zone_count zone

	[ "$LAN_ZONES" = 1 ] && [ "$WAN_ZONES" = 1 ] && [ "$NP_ZONES" = 0 ] || { wg_error firewall_zone_conflict; return; }

	[ "$(uci -q get network.lan)" = interface ] && [ "$(uci -q get network.wan)" = interface ] || { wg_error firewall_zone_conflict; return; }

	routes=$(ip -4 route show table all 2>/dev/null) || { wg_error configuration_failed; return; }

	if route_overlap "$routes" "$prefix.0"; then wg_error vpn_network_conflict; return; fi

	config_load network

	configured=$(config_foreach collect_static interface; config_foreach collect_route route)

	if route_overlap "$configured" "$prefix.0"; then wg_error vpn_network_conflict; return; fi

	PORT_USED=0
	config_foreach port_check interface

	hex=$(printf '%04X' "$PORT")

	if [ "$PORT_USED" = 1 ] || wg show all listen-port 2>/dev/null | awk -v p="$PORT" '$NF==p{f=1} END{exit !f}' || awk -v p="$hex" 'NR>1{split($2,a,":");if(toupper(a[2])==p)f=1}END{exit !f}' /proc/net/udp /proc/net/udp6 2>/dev/null; then
		wg_error vpn_port_conflict
		return
	fi

	server_key=$(wg genkey) || { wg_error key_generation_failed; return; }

	if ! uci batch >/dev/null 2>&1 <<CONFIG
set network.$WG_IF=interface
set network.$WG_IF.proto=wireguard
set network.$WG_IF.np_managed=1
set network.$WG_IF.private_key='$server_key'
set network.$WG_IF.listen_port='$PORT'
add_list network.$WG_IF.addresses='$addr'
set firewall.np_wg=zone
set firewall.np_wg.name=np_wg
add_list firewall.np_wg.network='$WG_IF'
set firewall.np_wg.input=ACCEPT
set firewall.np_wg.output=ACCEPT
set firewall.np_wg.forward=REJECT
set firewall.np_wg_lan=forwarding
set firewall.np_wg_lan.src=np_wg
set firewall.np_wg_lan.dest=lan
set firewall.np_wg_port=rule
set firewall.np_wg_port.name=Allow-NetworkPlus-WireGuard
set firewall.np_wg_port.src=wan
set firewall.np_wg_port.proto=udp
set firewall.np_wg_port.dest_port='$PORT'
set firewall.np_wg_port.target=ACCEPT
CONFIG
	then
		uci -q revert network.$WG_IF
		uci -q revert firewall.np_wg
		uci -q revert firewall.np_wg_lan
		uci -q revert firewall.np_wg_port

		wg_error configuration_failed
		return
	fi

	if ! fw4 check >/dev/null 2>&1 || ! uci commit network || ! uci commit firewall || ! fw4 reload >/dev/null 2>&1 || ! ubus call network reload >/dev/null 2>&1 || ! ifup "$WG_IF" >/dev/null 2>&1; then
		rollback_init || { wg_error rollback_failed; return; }
		wg_error configuration_failed
		return
	fi

	i=0

	while [ "$i" -lt 10 ] && ! wg show "$WG_IF" >/dev/null 2>&1; do
		sleep 1
		i=$((i+1))
	done

	if [ "$(wg show "$WG_IF" listen-port 2>/dev/null)" != "$PORT" ]; then
		rollback_init || { wg_error rollback_failed; return; }
		wg_error activation_failed
		return
	fi

	json_init
	json_add_boolean success 1
	json_dump
)# Accept only private IPv4 /24 networks with the server at .1.
valid_vpn_address() {
	case "$1" in ''|*[!0-9./]*) return 1;; esac
	printf '%s\n' "$1" | awk -F '[./]' '
	NF==5 && $5==24 && $4==1 {
		for(i=1;i<=5;i++) if($i !~ /^(0|[1-9][0-9]*)$/ || $i>255) exit 1
		if($1==10 || ($1==172 && $2>=16 && $2<=31) || ($1==192 && $2==168)) ok=1
	} END {exit !ok}'
}
# Detect overlap with active IPv4 routes (including other routing tables).
route_overlap() {
	printf '%s\n' "$1" | awk -v target="$2" '
	function ip(s,a){split(s,a,".");return a[1]*16777216+a[2]*65536+a[3]*256+a[4]}
	{for(i=1;i<=NF;i++) if($i ~ /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+(\/[0-9]+)?$/){
		# Only the destination: skip via, src, and other address attributes.
		if(i>2 || (i==2 && $1 !~ /^(local|broadcast|unreachable|blackhole|prohibit|throw|nat)$/)) break
		split($i,a,"/"); n=(a[2]==""?32:a[2]+0); if(n<1||n>32) break
		b=2^(32-n); low=int(ip(a[1])/b)*b; t=int(ip(target)/256)*256
		if(low<=t+255 && low+b-1>=t) found=1
		break
	}}
	END {exit !found}'
}
# Configured static networks and routes, including interfaces currently down.
collect_static() {
	local section="$1" addresses mask a
	config_get addresses "$section" ipaddr
	config_get mask "$section" netmask
	for a in $addresses; do
		case "$a" in */*) printf '%s\n' "$a";;
			*) if [ -n "$mask" ]; then
				printf '%s %s\n' "$a" "$mask" | awk '{n=0;split($2,m,".");for(i=1;i<=4;i++){v=m[i];while(v>0){n++;v=(v*2)%256}};print $1 "/" n}'
			else printf '%s/32\n' "$a"; fi;;
		esac
	done
	config_get addresses "$section" addresses
	for a in $addresses; do printf '%s\n' "$a"; done
}
collect_route() {
	local target mask
	config_get target "$1" target
	config_get mask "$1" netmask
	[ -n "$target" ] || return 0
	case "$target" in */*) printf '%s\n' "$target";; *)
		if [ -n "$mask" ]; then
			printf '%s %s\n' "$target" "$mask" | awk '{n=0;split($2,m,".");for(i=1;i<=4;i++){v=m[i];while(v>0){n++;v=(v*2)%256}};print $1 "/" n}'
		else printf '%s/32\n' "$target"; fi;;
	esac
}
zone_count() {
	local name
	config_get name "$1" name
	case "$name" in lan) LAN_ZONES=$((LAN_ZONES+1));; wan) WAN_ZONES=$((WAN_ZONES+1));; np_wg) NP_ZONES=$((NP_ZONES+1));; esac
}
port_check() {
	local p proto
	config_get proto "$1" proto
	config_get p "$1" listen_port
	[ "$proto" = wireguard ] && [ "$p" = "$PORT" ] && PORT_USED=1
	return 0
}
rollback_init() {
	ifdown "$WG_IF" >/dev/null 2>&1 || true
	uci -q delete "network.$WG_IF" || true
	uci -q delete firewall.np_wg || true
	uci -q delete firewall.np_wg_lan || true
	uci -q delete firewall.np_wg_port || true
	uci commit network >/dev/null 2>&1 || return 1
	uci commit firewall >/dev/null 2>&1 || return 1
	ubus call network reload >/dev/null 2>&1 || return 1
	fw4 reload >/dev/null 2>&1
}
initialize_wireguard() (
	local request addr PORT prefix routes configured server_key hex i LAN_ZONES WAN_ZONES NP_ZONES PORT_USED
	umask 077
	request=$(cat)
	addr=$(printf '%s' "$request" | jq -er '.address | strings') || { wg_error invalid_vpn_address; return; }
	PORT=$(printf '%s' "$request" | jq -er '.port | numbers | select(.==floor and .>=1 and .<=65535)') || { wg_error invalid_port; return; }
	case "$PORT" in ''|*[!0-9]*) wg_error invalid_port; return;; esac
	valid_vpn_address "$addr" || { wg_error invalid_vpn_address; return; }
	prefix=${addr%.*}
	lock_network || { wg_error lock_failed; return; }
	if owned_interface; then wg_error already_initialized; return; fi
	if [ -n "$(uci changes network)$(uci changes firewall)" ]; then wg_error pending_network_changes; return; fi
	for i in network.$WG_IF firewall.np_wg firewall.np_wg_lan firewall.np_wg_port; do
		if uci -q get "$i" >/dev/null 2>&1; then wg_error configuration_conflict; return; fi
	done
	if ip link show "$WG_IF" >/dev/null 2>&1; then wg_error configuration_conflict; return; fi
	LAN_ZONES=0; WAN_ZONES=0; NP_ZONES=0
	config_load firewall
	config_foreach zone_count zone
	[ "$LAN_ZONES" = 1 ] && [ "$WAN_ZONES" = 1 ] && [ "$NP_ZONES" = 0 ] || { wg_error firewall_zone_conflict; return; }
	[ "$(uci -q get network.lan)" = interface ] && [ "$(uci -q get network.wan)" = interface ] || { wg_error firewall_zone_conflict; return; }
	routes=$(ip -4 route show table all 2>/dev/null) || { wg_error configuration_failed; return; }
	if route_overlap "$routes" "$prefix.0"; then wg_error vpn_network_conflict; return; fi
	config_load network
	configured=$(config_foreach collect_static interface; config_foreach collect_route route)
	if route_overlap "$configured" "$prefix.0"; then wg_error vpn_network_conflict; return; fi
	PORT_USED=0
	config_foreach port_check interface
	hex=$(printf '%04X' "$PORT")
	if [ "$PORT_USED" = 1 ] || wg show all listen-port 2>/dev/null | awk -v p="$PORT" '$NF==p{f=1} END{exit !f}' || awk -v p="$hex" 'NR>1{split($2,a,":");if(toupper(a[2])==p)f=1}END{exit !f}' /proc/net/udp /proc/net/udp6 2>/dev/null; then
		wg_error vpn_port_conflict; return
	fi
	server_key=$(wg genkey) || { wg_error key_generation_failed; return; }
	if ! uci batch >/dev/null 2>&1 <<CONFIG
set network.$WG_IF=interface
set network.$WG_IF.proto=wireguard
set network.$WG_IF.np_managed=1
set network.$WG_IF.private_key='$server_key'
set network.$WG_IF.listen_port='$PORT'
add_list network.$WG_IF.addresses='$addr'
set firewall.np_wg=zone
set firewall.np_wg.np_managed=1
set firewall.np_wg.name=np_wg
add_list firewall.np_wg.network='$WG_IF'
set firewall.np_wg.input=ACCEPT
set firewall.np_wg.output=ACCEPT
set firewall.np_wg.forward=REJECT
set firewall.np_wg_lan=forwarding
set firewall.np_wg_lan.np_managed=1
set firewall.np_wg_lan.src=np_wg
set firewall.np_wg_lan.dest=lan
set firewall.np_wg_port=rule
set firewall.np_wg_port.np_managed=1
set firewall.np_wg_port.name=Allow-NetworkPlus-WireGuard
set firewall.np_wg_port.src=wan
set firewall.np_wg_port.proto=udp
set firewall.np_wg_port.dest_port='$PORT'
set firewall.np_wg_port.target=ACCEPT
CONFIG
	then
		uci -q revert network.$WG_IF; uci -q revert firewall.np_wg; uci -q revert firewall.np_wg_lan; uci -q revert firewall.np_wg_port
		wg_error configuration_failed; return
	fi
	if ! fw4 check >/dev/null 2>&1 || ! uci commit network || ! uci commit firewall || ! fw4 reload >/dev/null 2>&1 || ! ubus call network reload >/dev/null 2>&1 || ! ifup "$WG_IF" >/dev/null 2>&1; then
		rollback_init || { wg_error rollback_failed; return; }
		wg_error configuration_failed; return
	fi
	i=0
	while [ "$i" -lt 10 ] && ! wg show "$WG_IF" >/dev/null 2>&1; do sleep 1; i=$((i+1)); done
	if [ "$(wg show "$WG_IF" listen-port 2>/dev/null)" != "$PORT" ]; then
		rollback_init || { wg_error rollback_failed; return; }
		wg_error activation_failed; return
	fi
	json_init; json_add_boolean success 1; json_dump
)
