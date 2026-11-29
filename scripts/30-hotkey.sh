#!/bin/bash
set -e
REPO_DIR="${REPO_DIR:-$(cd "$(dirname "$0")/.." && pwd)}"
SRC="$REPO_DIR/hotkey-handler"

echo "=== Installing hotkey handler ==="
sudo install -m 755 "$SRC/hotkey-handler.py" /usr/local/bin/hotkey-handler.py
# AI terminal launcher/toggle scripts are kept privately outside the repo.
AI_SRC="$HOME/.local/share/ai-terminal"
for f in launch-ai-terminal.sh toggle-ai-terminal.sh; do
    if [ -f "$AI_SRC/$f" ]; then
        sudo install -m 755 "$AI_SRC/$f" "/usr/local/bin/$f"
    fi
done
sudo install -m 644 "$SRC/hotkey-handler.service" /etc/systemd/system/
# The restart-on-resume unit is gone: the handler recovers from the keyboard
# rescan itself. Remove the unit if an earlier install left it behind.
sudo systemctl disable --now hotkey-handler-resume.service 2>/dev/null || true
sudo rm -f /etc/systemd/system/hotkey-handler-resume.service

sudo systemctl daemon-reload
sudo systemctl enable --now hotkey-handler.service
