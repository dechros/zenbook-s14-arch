#!/bin/bash
set -e

echo "=== Kernel parameter for the console font ==="
CMDLINE=$(cat /etc/kernel/cmdline)
NEW="$CMDLINE"
for p in fbcon=font:TER16x32; do
    [[ " $NEW " == *" $p "* ]] || NEW="$NEW $p"
done
if [[ "$NEW" != "$CMDLINE" ]]; then
    echo "$NEW" | sudo tee /etc/kernel/cmdline >/dev/null
    sudo mkinitcpio -P
fi

sudo usermod -aG render,uucp "$USER"
