#!/bin/bash
# ISH sensor hub firmware for the UX5406SA; linux-firmware does not ship ASUS's build.
source "$(dirname "$0")/../lib/common.sh"

FW=/lib/firmware/intel/ish/ish_lnlm_ef534c00_fb3b8d86.bin
[[ -f "$FW" ]] && exit 0
step "ISH firmware"
TMP=$(mktemp -d)
git clone --depth=1 https://github.com/dantmnf/zenbook-s14-linux.git "$TMP"
sudo install -Dm644 "$TMP/firmware/intel/ish/$(basename "$FW")" "$FW"
rm -rf "$TMP"
