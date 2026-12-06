#!/bin/bash
set -e

echo "=== Kernel parameters for the console font and the Xe display ==="
CMDLINE=$(cat /etc/kernel/cmdline)
NEW="$CMDLINE"
for p in fbcon=font:TER16x32 xe.enable_display=1 'xe.force_probe=*'; do
    [[ " $NEW " == *" $p "* ]] || NEW="$NEW $p"
done
if [[ "$NEW" != "$CMDLINE" ]]; then
    echo "$NEW" | sudo tee /etc/kernel/cmdline >/dev/null
    sudo mkinitcpio -P
fi

sudo usermod -aG render,video "$USER"
