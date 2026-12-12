# baristore-loopback

OpenWrt package: LocalDevVPN loopback reflection for BariStore / SideStore renewal over Tailscale + Loon, without LocalDevVPN.

## How it works

BariStore probes `10.7.0.1` (the LocalDevVPN address) with a UDP echo, then connects to the device pairing service over TCP. This package installs nftables rules on the router that reflect that traffic back to the phone:

- **UDP echo**: swap source/destination IPs and ports (IP ID as scratch) so the echo matches the Loon NAT session.
- **Home + Loon**: TCP from the phone's Loon Tailscale node is DNATed to the phone's LAN IP with SNAT to the router, because iOS RemotePairing refuses loopback/self-connect sources.
- **Away + official Tailscale app**: TCP/ICMP from the official node is pure-reflected (IP swap).
- **LAN gateway**: traffic arriving via LAN is pure-reflected.

## Requirements

- OpenWrt / ImmortalWrt with nftables
- Tailscale on the router, advertising `10.7.0.1/32` (approve the route in the Tailscale admin console)
- Loon on the phone with `include-tun = 10.7.0.1/32` and an `IP-CIDR,10.7.0.1/32,Tailscale` rule, Tailscale node `allow-inbound=true`
- Fixed LAN IPs for phone/iPad (IP-MAC binding on the main router)

## Install

```sh
opkg install baristore-loopback_1.0.0-1_all.ipk
```

Then edit `/etc/config/baristore-loopback` with your device Tailscale IPs and LAN IPs, and run:

```sh
/etc/init.d/baristore-loopback restart
```

## Config

- `reflect` sections: official Tailscale app nodes (pure reflection)
- `device` sections: Loon nodes + device LAN IP (DNAT)
- `snat_ip`: auto-detected from the LAN interface if empty

Note: Loon node names/IPs can change when the node re-registers; if home refresh breaks, check `tailscale status` on the router and update the IPs.
