#!/bin/bash
# system/ mirrors /: files, kernel command line, UKIs, locale, firewall and units.
source "$(dirname "$0")/../lib/common.sh"

step "System files"
for dir in "$REPO_DIR"/system/*/; do
    name=$(basename "$dir")
    [[ "$name" == boot && ! -d /boot/loader ]] && continue
    copy_tree "$dir" "/$name"
done
sudo install -m 755 "$REPO_DIR"/hotkey-handler/{hotkey-handler.py,launch-ai-terminal.sh,toggle-ai-terminal.sh} /usr/local/bin/
sudo install -m 644 "$REPO_DIR/hotkey-handler/hotkey-handler.service" /etc/systemd/system/

step "Kernel command line"
# UKIs embed /etc/kernel/cmdline; seed it from the running boot on a fresh install.
[[ -f /etc/kernel/cmdline ]] ||
    sed -E 's/(^| )(BOOT_IMAGE|initrd)=[^ ]*//g; s/^ +//' /proc/cmdline | sudo tee /etc/kernel/cmdline >/dev/null
cmdline_set fbcon=font:TER16x32
swap=$(swapon --show=NAME --noheadings | head -1)
if [[ -n "$swap" ]]; then
    cmdline_set "resume=UUID=$(sudo blkid -s UUID -o value "$swap")"
else
    echo "No swap device; hibernation stays off."
fi

step "UKIs"
sudo mkinitcpio -P

step "Environment and locale"
ensure_line /etc/environment '^ELECTRON_OZONE_PLATFORM_HINT=' 'ELECTRON_OZONE_PLATFORM_HINT=auto'
ensure_line /etc/environment '^SHELL=' 'SHELL=/usr/bin/zsh'
sudo sed -i -E 's/^#((en_GB|en_US|tr_TR)\.UTF-8 UTF-8)/\1/' /etc/locale.gen
sudo locale-gen

step "Groups"
sudo usermod -aG render,uucp "$USER"

step "Firewall"
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow 1714:1764/tcp comment 'KDE Connect'
sudo ufw allow 1714:1764/udp comment 'KDE Connect'
sudo ufw logging low
sudo ufw --force enable

step "System units"
sudo systemctl daemon-reload
sudo udevadm control --reload-rules
sudo udevadm trigger
# Plasma Login is the display manager; drop any other one the installer enabled.
sudo systemctl disable sddm.service 2>/dev/null || true
mapfile -t units < <(read_list packages/units.list | tr ' ' '\n')
enable_units -f $(printf '%s\n' "${units[@]}" | grep -v '^mask:')
mask_units $(printf '%s\n' "${units[@]}" | sed -n 's/^mask://p')
sudo systemctl restart zapret.service hotkey-handler.service
