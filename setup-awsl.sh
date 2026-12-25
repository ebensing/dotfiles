#!/bin/bash

# Configure the awsl shell function (see .bashrc) to push AWS SSO sign-in
# links to your phone. Prompts for the Home Assistant webhook URL and writes
# it to ~/.config/awsl/ha-webhook-url, readable only by you. The URL is a
# secret, so it lives there and never in this repo.
#
# The URL is the Home Assistant Cloud webhook (https://hooks.nabu.casa/...)
# for the "AWS SSO login push" automation; find it under Settings -> Home
# Assistant Cloud -> Webhooks.
#
# Idempotent; safe to re-run. Press Enter at the prompt to keep the current URL.

set -euo pipefail

CONFIG_DIR="$HOME/.config/awsl"
HOOK_FILE="$CONFIG_DIR/ha-webhook-url"

current=""
[ -r "$HOOK_FILE" ] && current=$(<"$HOOK_FILE")

if [ -n "$current" ]; then
  echo "A webhook URL is already set (${current:0:32}...)."
  prompt="New Home Assistant webhook URL (Enter to keep current): "
else
  prompt="Home Assistant webhook URL: "
fi

# -s: don't echo the secret to the terminal or leave it in scrollback
read -rsp "$prompt" url
echo
url="${url//[[:space:]]/}"
[ -z "$url" ] && url="$current"

if [ -z "$url" ]; then
  echo "No URL given; nothing written." >&2
  exit 1
fi
if [[ ! $url =~ ^https:// ]]; then
  echo "That doesn't look like an https:// URL; nothing written." >&2
  exit 1
fi

if [ "$url" != "$current" ]; then
  (umask 077 && mkdir -p "$CONFIG_DIR" && printf '%s\n' "$url" > "$HOOK_FILE")
  echo "Saved to $HOOK_FILE."
else
  echo "Keeping the current URL."
fi
chmod 700 "$CONFIG_DIR"
chmod 600 "$HOOK_FILE"

read -rp "Send a test push to your phone? [y/N] " answer
if [[ $answer =~ ^[Yy] ]]; then
  # The automation only forwards AWS sign-in links, so the test uses one.
  if curl -fsS -m 10 -o /dev/null -X POST -H 'Content-Type: application/json' \
      -d "{\"url\":\"https://us-east-2.signin.aws/\",\"code\":\"TEST-0000\",\"host\":\"$(hostname)\"}" \
      "$url"; then
    echo "Sent. Look for \"AWS SSO login on $(hostname)\" with code TEST-0000."
  else
    echo "The test push failed; check the URL and that Home Assistant is online." >&2
    exit 1
  fi
fi
