#!/bin/sh
# BariStore/SideStore LocalDevVPN loopback reflection
# UDP: swap IPs and ports (IP ID as scratch) so echo matches Loon NAT session
# Official TS node TCP/ICMP: pure IP swap reflection
# Loon node TCP via tailscale: DNAT back to the node itself + SNAT to
# this router's Tailscale IP (Loon peer-passthrough-ports, works away).
# Legacy: set lan_ip in a device section for old DNAT-to-LAN-IP behavior.
# LAN gateway TCP: pure IP swap reflection
. /lib/functions.sh
config_load baristore-loopback
config_get_bool enabled main enabled 1
[ "$enabled" = 1 ] || exit 0
config_get lb main loopback_ip 10.7.0.1
config_get tsif main ts_iface tailscale0
config_get lanif main lan_iface br-lan
config_get snat main snat_ip ""
[ -z "$snat" ] && snat=$(ip -4 addr show "$lanif" 2>/dev/null | awk '/inet /{sub(/\/.*/,"",$2); print $2; exit}')
ts_snat=$(ip -4 addr show "$tsif" 2>/dev/null | awk '/inet /{sub(/\/.*/,"",$2); print $2; exit}')

reflect_ips=""
collect_reflect() { config_list_foreach "$1" ts_ip add_reflect; }
add_reflect() { reflect_ips="$reflect_ips $1"; }
config_foreach collect_reflect reflect

dnat_rules=""
handle_device() {
	local lan_ip ips=""
	config_get lan_ip "$1" lan_ip
	config_list_foreach "$1" ts_ip collect_ip
	[ -n "$ips" ] || return
	if [ -n "$lan_ip" ]; then
		local set=$(echo "$ips" | sed 's/^ //; s/ /, /g')
		dnat_rules="$dnat_rules
    iifname \"$tsif\" ip saddr { $set } ip daddr $lb meta l4proto tcp counter dnat to $lan_ip"
	else
		for ip in $ips; do
			dnat_rules="$dnat_rules
    iifname \"$tsif\" ip saddr $ip ip daddr $lb meta l4proto tcp counter dnat to $ip"
		done
	fi
}
collect_ip() { ips="$ips $1"; }
config_foreach handle_device device

reflect_rules=""
for ip in $reflect_ips; do
	reflect_rules="$reflect_rules
    ip saddr $ip ip daddr $lb meta l4proto { tcp, icmp } ip daddr set ip saddr ip saddr set $lb meta mark set 0 notrack"
done

nft delete table ip sidestore 2>/dev/null
nft delete table ip sidestore_nat 2>/dev/null
nft -f - <<NFT
table ip sidestore {
  chain RAW_PREROUTING {
    type filter hook prerouting priority raw; policy accept;
    ip daddr $lb meta l4proto udp @nh,32,16 set @nh,160,16 @nh,160,16 set @nh,176,16 @nh,176,16 set @nh,32,16 ip daddr set ip saddr ip saddr set $lb meta mark set 0 notrack$reflect_rules
    ip daddr $lb iifname != "$tsif" ip daddr set ip saddr ip saddr set $lb meta mark set 0 notrack
  }
}
table ip sidestore_nat {
  chain PREROUTING {
    type nat hook prerouting priority dstnat; policy accept;$dnat_rules
  }
  chain POSTROUTING {
    type nat hook postrouting priority srcnat; policy accept;
    oifname "$lanif" ct status dnat counter snat to $snat
    oifname "$tsif" ct status dnat counter snat to $ts_snat
  }
}
NFT
