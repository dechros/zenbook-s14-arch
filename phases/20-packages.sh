#!/bin/bash
# Packages from packages/*.list.
source "$(dirname "$0")/../lib/common.sh"

step "Repository packages"
mapfile -t pkgs < <(read_list packages/pacman.list | tr ' ' '\n')
pacman_install "${pkgs[@]}"

if ! command -v yay &>/dev/null; then
    step "yay"
    TMP=$(mktemp -d)
    git clone https://aur.archlinux.org/yay-bin.git "$TMP/yay"
    (cd "$TMP/yay" && makepkg -si --noconfirm)
    rm -rf "$TMP"
fi

step "AUR packages"
mapfile -t pkgs < <(read_list packages/aur.list | tr ' ' '\n')
aur_install "${pkgs[@]}"
