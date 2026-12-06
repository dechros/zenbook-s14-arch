#!/bin/bash
set -e
REPO_DIR="${REPO_DIR:-$(cd "$(dirname "$0")/.." && pwd)}"
SRC="$REPO_DIR/hotkey-handler"

echo "=== Installing hotkey handler ==="
sudo install -m 755 "$SRC/hotkey-handler.py" /usr/local/bin/hotkey-handler.py
for f in launch-ai-terminal.sh toggle-ai-terminal.sh; do
    sudo install -m 755 "$SRC/$f" "/usr/local/bin/$f"
done
sudo install -m 644 "$SRC/hotkey-handler.service" /etc/systemd/system/

sudo systemctl daemon-reload
sudo systemctl enable --now hotkey-handler.service
