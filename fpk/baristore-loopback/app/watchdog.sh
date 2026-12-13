#!/bin/sh
# Self-heal loop: re-apply nft tables if they get flushed
# (fnOS firewall reload, Docker restart, ...). apply is idempotent.
CORE="${TRIM_APPDEST:?}/baristore-loopback"
export BARISTORE_LOOPBACK_CONF="${TRIM_PKGETC:?}/baristore-loopback.conf"
trap 'exit 0' TERM INT
while :; do
    "$CORE" apply >/dev/null 2>&1 || true
    sleep 300 &
    wait $!
done
