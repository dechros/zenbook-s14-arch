#!/bin/bash
set -e
REPO_DIR="${REPO_DIR:-$(cd "$(dirname "$0")/.." && pwd)}"

echo "=== Copying system files ==="
sudo cp -r "$REPO_DIR/system/etc/"* /etc/
if [[ -d "$REPO_DIR/system/usr" ]]; then
    sudo cp -r "$REPO_DIR/system/usr/"* /usr/
fi
if [[ -d "$REPO_DIR/system/boot" && -d /boot/loader ]]; then
    sudo cp -r "$REPO_DIR/system/boot/"* /boot/
fi

echo "=== Building UKIs ==="
sudo mkinitcpio -P

echo "=== Enabling system services ==="
sudo systemctl daemon-reload
sudo udevadm control --reload-rules
sudo udevadm trigger
sudo systemctl enable --now cachyos-rate-mirrors.timer || true

sudo systemctl enable --now fwupd-refresh.timer || true
sudo systemctl enable systemd-boot-update.service || true

# Plasma Login is the display manager; drop any other one the installer enabled.
sudo systemctl disable sddm.service 2>/dev/null || true
sudo systemctl enable -f plasmalogin.service

echo "=== Firewall ==="
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow 1714:1764/tcp comment 'KDE Connect'
sudo ufw allow 1714:1764/udp comment 'KDE Connect'
sudo ufw logging low
sudo ufw --force enable
sudo systemctl enable ufw.service

# iwd is the Wi-Fi backend; masked wpa_supplicant cannot race it for the device.
sudo systemctl enable iwd.service || true
sudo systemctl enable NetworkManager.service NetworkManager-dispatcher.service \
    NetworkManager-wait-online.service bluetooth.service fstrim.timer \
    cups.service cups.socket cups.path systemd-timesyncd.service || true
sudo systemctl mask ModemManager.service dbus-fi.w1.wpa_supplicant1.service || true
sudo systemctl mask wpa_supplicant.service || true

# NvPCR units fail every boot (TPM NV space is full) and nothing uses them.
sudo systemctl mask systemd-pcrlogin@.service || true
sudo systemctl mask systemd-pcrproduct.service || true
sudo systemctl mask systemd-tpm2-setup-early.service || true
