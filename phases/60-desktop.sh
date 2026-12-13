#!/bin/bash
# Plasma theme, Plasma Login greeter and the internal display.
source "$(dirname "$0")/../lib/common.sh"

step "Start an empty session; Remmina stays out of autostart"
kwriteconfig6 --file ksmserverrc --group General --key loginMode emptySession
kwriteconfig6 --file "$HOME/.config/remmina/remmina.pref" --group remmina_pref --key disable_tray_icon true
rm -f "$HOME/.config/autostart/remmina-applet.desktop"

step "Color scheme"
plasma-apply-colorscheme BreezeDark || true

step "24h clock for the session and the greeter"
LOCALERC='[Formats]
LANG=en_US.UTF-8
LC_TIME=en_GB.UTF-8'
if [[ -f "$HOME/.config/plasma-localerc" ]]; then
    sed -i 's/^LC_TIME=.*/LC_TIME=en_GB.UTF-8/' "$HOME/.config/plasma-localerc"
else
    echo "$LOCALERC" > "$HOME/.config/plasma-localerc"
fi
sudo install -d -o plasmalogin -g plasmalogin /var/lib/plasmalogin/.config
echo "$LOCALERC" | sudo tee /var/lib/plasmalogin/.config/plasma-localerc >/dev/null
sudo chown plasmalogin:plasmalogin /var/lib/plasmalogin/.config/plasma-localerc
sudo install -Dm644 "$REPO_DIR/user/Pictures/daniel-leone-v7daTKlZzaw-unsplash.jpg" \
    /var/lib/plasmalogin/wallpapers/daniel-leone-v7daTKlZzaw-unsplash.jpg

if [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
    step "Display: 2880x1800@120, scale 2"
    "$HOME/.local/bin/zenbook-display.sh" || true
fi
