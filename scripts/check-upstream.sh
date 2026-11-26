#!/bin/bash

set -euo pipefail

upstream="${OMARCHY_PATH:-/usr/share/omarchy}/shell/plugins/lock/Service.qml"
expected="cf9da581ab749194d44d5f7f73dc028704373f59dd6b131a90b9c07419fed7c9"

[[ -f "$upstream" ]] || {
  echo "Orbital Lock: upstream lock service not found at $upstream" >&2
  exit 1
}

actual=$(sha256sum "$upstream" | awk '{print $1}')
if [[ "$actual" != "$expected" ]]; then
  echo "Orbital Lock: Omarchy's lock service changed." >&2
  echo "Review authentication/recovery changes before publishing an update." >&2
  echo "Expected: $expected" >&2
  echo "Actual:   $actual" >&2
  exit 1
fi

echo "Orbital Lock: upstream Omarchy lock service matches the reviewed fork baseline."
