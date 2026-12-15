#!/bin/bash

# Make Tailscale MagicDNS names (e.g. `rei-wsl`, `rei-wsl.<tailnet>.ts.net`)
# resolve inside WSL without Tailscale clobbering /etc/resolv.conf.
#
# Why: with a plain /etc/resolv.conf, `tailscale set --accept-dns=true` falls
# back to "direct" mode and rewrites the file to `nameserver 100.100.100.100`.
# If tailscaled stops uncleanly (WSL shutdown, crash) that line is left
# behind and all DNS breaks. Routing resolv.conf through systemd-resolved
# instead lets Tailscale attach DNS only to the tailscale0 link for its own
# domains; everything else goes to the upstream servers below, and the
# tailnet config disappears with the interface when Tailscale stops.
#
# Upstream servers default to Cloudflare + Google; override with
#   UPSTREAM_DNS="9.9.9.9 1.1.1.1" ./setup-tailscale-dns.sh
#
# Requires systemd in WSL ([boot] systemd=true in /etc/wsl.conf).
# Idempotent; safe to re-run. Needs sudo.
#
# Undo:
#   sudo tailscale set --accept-dns=false
#   sudo rm /etc/resolv.conf
#   sudo cp /etc/resolv.conf.static-backup /etc/resolv.conf

set -euo pipefail

if ! grep -qi microsoft /proc/version 2>/dev/null; then
  echo "Not running under WSL; skipping Tailscale DNS setup."
  exit 0
fi

if [ "$(ps -p 1 -o comm=)" != "systemd" ]; then
  echo "systemd is not PID 1. Add '[boot] systemd=true' to /etc/wsl.conf," >&2
  echo "run 'wsl.exe --shutdown' from Windows, and re-run this script." >&2
  exit 1
fi

UPSTREAM_DNS="${UPSTREAM_DNS:-1.1.1.1 8.8.8.8}"
FALLBACK_DNS="${FALLBACK_DNS:-1.0.0.1 8.8.4.4}"
STUB=/run/systemd/resolve/stub-resolv.conf
BACKUP=/etc/resolv.conf.static-backup

# --- WSL must not regenerate resolv.conf over our symlink -----------------
# Only warn: editing wsl.conf safely needs an INI-aware tool, and changing it
# requires a `wsl.exe --shutdown` to take effect anyway.
if ! grep -Eqi '^\s*generateResolvConf\s*=\s*false' /etc/wsl.conf 2>/dev/null; then
  echo "WARNING: /etc/wsl.conf does not set 'generateResolvConf = false' under [network]." >&2
  echo "         WSL will overwrite /etc/resolv.conf on the next boot. Add it, then" >&2
  echo "         run 'wsl.exe --shutdown' from Windows." >&2
fi

# --- systemd-resolved is a separate package on Ubuntu 24.04+ --------------
# Back up the static resolv.conf first: installing the package replaces it.
if [ -f /etc/resolv.conf ] && [ ! -L /etc/resolv.conf ] && [ ! -e "$BACKUP" ]; then
  echo "Backing up /etc/resolv.conf to $BACKUP (requires sudo)..."
  sudo cp /etc/resolv.conf "$BACKUP"
fi

if ! dpkg -s systemd-resolved > /dev/null 2>&1; then
  echo "Installing systemd-resolved (requires sudo)..."
  sudo apt-get update -qq
  sudo apt-get install -y -qq systemd-resolved
fi

# --- Upstream servers for everything that isn't a tailnet name ------------
CONF_DIR=/etc/systemd/resolved.conf.d
CONF_FILE="$CONF_DIR/upstream.conf"
DESIRED_CONF="[Resolve]
DNS=$UPSTREAM_DNS
FallbackDNS=$FALLBACK_DNS"

if [ "$(cat "$CONF_FILE" 2>/dev/null)" = "$DESIRED_CONF" ]; then
  echo "$CONF_FILE is up to date."
else
  echo "Writing $CONF_FILE (requires sudo)..."
  sudo mkdir -p "$CONF_DIR"
  printf '%s\n' "$DESIRED_CONF" | sudo tee "$CONF_FILE" > /dev/null
fi

sudo systemctl enable --now systemd-resolved > /dev/null
sudo systemctl restart systemd-resolved

# --- Point resolv.conf at resolved's stub listener ------------------------
if [ "$(readlink /etc/resolv.conf 2>/dev/null)" = "$STUB" ]; then
  echo "/etc/resolv.conf already links to $STUB."
else
  echo "Linking /etc/resolv.conf -> $STUB (requires sudo)..."
  sudo ln -sfn "$STUB" /etc/resolv.conf
fi

# --- Let Tailscale push MagicDNS via resolved -----------------------------
if command -v tailscale > /dev/null; then
  echo "Enabling Tailscale DNS (requires sudo)..."
  sudo tailscale set --accept-dns=true
else
  echo "tailscale not installed; skipping --accept-dns. Re-run after installing it."
fi

echo
echo "Done. Check with:"
echo "  resolvectl status tailscale0   # 100.100.100.100 + ~<tailnet>.ts.net"
echo "  getent hosts <tailnet-host>    # short MagicDNS name"
echo "  resolvectl query google.com    # normal DNS still works"
