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

## NAS / Debian native version (`nas/`)

Same rules ported to a plain Linux host (developed on a fnOS NAS, Debian 12),
for when the loopback should live on an always-on NAS instead of the router
VM. No Docker needed: host networking + `NET_ADMIN` would only modify the
host nftables anyway, with an extra layer.

Requirements: nftables, `ip_forward=1`, Tailscale on the host advertising
`10.7.0.1/32` (approve in the Tailscale admin console), fixed LAN IPs for
phone/iPad. Loon-side setup is identical to the OpenWrt version.

Install:

```sh
install -m 755 nas/baristore-loopback /usr/local/sbin/baristore-loopback
install -m 644 nas/baristore-loopback.conf.example /etc/baristore-loopback.conf
# edit /etc/baristore-loopback.conf: REFLECT_IPS (official app nodes),
# DNAT_RULES (Loon node IPs > device LAN IP); LAN_IFACE/SNAT_IP auto-detect
install -m 644 nas/baristore-loopback.service nas/baristore-loopback.timer /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now baristore-loopback.service baristore-loopback.timer
```

The timer re-applies the tables every 5 minutes if something flushes them.
Rules are validated with `nft -c` before loading and carry counters, so
`baristore-loopback status` shows which path (official reflection vs Loon
DNAT) actually carried traffic — handy when migrating from the router
version: install on the NAS first, approve its `10.7.0.1/32` route, verify
a real BariStore refresh hits the NAS counters, then withdraw the router's
advertisement. Rollback is withdrawing the NAS route and stopping the
service; the router keeps working untouched meanwhile.

Note: a NAS vendor OS update may wipe custom systemd units; keep the `nas/`
files backed up for a one-command reinstall.

## NAS / Debian native version

`nas/` contains a port for a plain Linux host (tested on fnOS/Debian 12):
same nftables rules, plain config file instead of UCI, systemd service
plus a 5-minute self-heal timer instead of init.d.

```sh
install -m 755 nas/baristore-loopback /usr/local/sbin/
install -m 600 nas/baristore-loopback.conf.example /etc/baristore-loopback.conf
# edit /etc/baristore-loopback.conf with your node/device IPs
install -m 644 nas/baristore-loopback.service nas/baristore-loopback.timer /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now baristore-loopback.service baristore-loopback.timer
tailscale set --advertise-routes=<lan-subnet>,10.7.0.1/32
```

Then approve the routes in the Tailscale admin console. Rules carry
counters, so `baristore-loopback status` shows whether refresh traffic
actually flows through this host. Keeping the OpenWrt box advertising
the same /32 gives Tailscale HA failover between the two.

## fnOS fpk package

`fpk/baristore-loopback/` is a native (no-UI) fnOS app package:
`run-as: root` (nftables needs it — note root apps cannot be published
to the fnOS store, manual install only), `platform=all` (pure shell),
install/settings wizard for node and device IPs, `cmd/main`
start/stop/status with a 5-minute self-heal watchdog, config kept in
`TRIM_PKGETC` across upgrades. An empty wizard on install adopts an
existing `/etc/baristore-loopback.conf` from the manual NAS install.

Build with fnpack (on the NAS or a dev machine):

```sh
chmod +x fpk/baristore-loopback/cmd/* fpk/baristore-loopback/app/*  # if cloned from GitHub
fnpack build --nosign -d fpk/baristore-loopback
```

Install via App Center manual install, or
`sudo appcenter-cli install-fpk baristore-loopback.fpk`.
Prerequisite: the Tailscale app is installed, the NAS has joined the
tailnet and advertises `10.7.0.1/32` (approved in the admin console).
If migrating from the systemd version, disable its service/timer
first so only one manager owns the nft tables.
