#!/bin/bash
# Entry point: runs every phase in phases/ in order.
source "$(dirname "$0")/lib/common.sh"

[[ $EUID -ne 0 ]] || { echo "Run as a normal user, not root."; exit 1; }

for phase in "$REPO_DIR"/phases/*.sh; do
    printf '\n### %s ###\n' "$(basename "$phase")"
    bash "$phase"
done

step "Done. Reboot to finish."
