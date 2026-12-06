#!/bin/bash
set -e
REPO_DIR="${REPO_DIR:-$(cd "$(dirname "$0")/.." && pwd)}"

# zapret DPI bypass for an ISP that blocks Discord.

echo "=== Installing zapret-git (AUR) ==="
if ! pacman -Q zapret-git &>/dev/null && ! pacman -Q zapret &>/dev/null; then
    yay -S --needed --noconfirm zapret-git
fi

echo "=== Installing zapret config (Discord bypass) ==="
sudo install -d /opt/zapret
sudo install -m 644 "$REPO_DIR/system/opt/zapret/config" /opt/zapret/config

echo "=== Enabling zapret service ==="
sudo systemctl enable --now zapret
sudo systemctl restart zapret

echo "=== Verifying Discord reachability ==="
for u in discord.com gateway.discord.gg; do
    code=$(curl -s -o /dev/null -w "%{http_code}" --max-time 8 "https://$u" || echo "000")
    echo "  $u -> $code"
done
