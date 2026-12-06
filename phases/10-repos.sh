#!/bin/bash
# CachyOS x86-64-v3 repositories, multilib and mirror ranking.
source "$(dirname "$0")/../lib/common.sh"

step "CachyOS repositories"
if ! pacman -Q cachyos-keyring &>/dev/null; then
    TMP=$(mktemp -d)
    curl -fo "$TMP/cachyos-repo.tar.xz" https://mirror.cachyos.org/cachyos-repo.tar.xz
    tar xf "$TMP/cachyos-repo.tar.xz" -C "$TMP"
    (cd "$TMP/cachyos-repo" && sudo ./cachyos-repo.sh)
    rm -rf "$TMP"
fi

step "x86_64_v3 architecture and repositories"
grep -q 'x86_64_v3' /etc/pacman.conf ||
    sudo sed -i 's/^Architecture = auto$/Architecture = auto x86_64_v3/' /etc/pacman.conf
# cachyos-repo.sh only adds the v3 repositories when the keyring is missing.
before='^\[core\]'
grep -q '^\[cachyos\]' /etc/pacman.conf && before='^\[cachyos\]'
for repo in cachyos-v3 cachyos-core-v3 cachyos-extra-v3; do
    grep -q "^\[$repo\]" /etc/pacman.conf && continue
    sudo sed -i "/$before/i [$repo]\nInclude = /etc/pacman.d/cachyos-v3-mirrorlist\n" /etc/pacman.conf
done

step "multilib repository"
grep -q '^\[multilib\]' /etc/pacman.conf ||
    sudo sed -i '/^#\[multilib\]/,/^#Include.*mirrorlist/ s/^#//' /etc/pacman.conf

step "Mirror ranking and system upgrade"
command -v cachyos-rate-mirrors &>/dev/null || pacman_install cachyos-rate-mirrors
sudo cachyos-rate-mirrors
sudo pacman -Syu --noconfirm

# -Syu keeps same-version generic builds; reinstall them from the v3 repositories.
step "Switching installed packages to x86_64_v3 builds"
v3=$(for r in cachyos-v3 cachyos-core-v3 cachyos-extra-v3; do pacman -Slq "$r"; done 2>/dev/null | sort -u)
mapfile -t generic < <(comm -12 <(pacman -Qqn | sort) <(echo "$v3") | while read -r p; do
    [[ "$(pacman -Qi "$p" | awk -F': ' '/^Architecture/{print $2}')" == x86_64 ]] && echo "$p"
done)
[[ ${#generic[@]} -eq 0 ]] || sudo pacman -S --noconfirm "${generic[@]}"
