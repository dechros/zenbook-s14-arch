# Shared helpers sourced by install.sh and every phase.

set -euo pipefail

REPO_DIR="${REPO_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export REPO_DIR

step() { printf '\n=== %s ===\n' "$*"; }

# Prints the entries of a list file, without comments and blank lines.
read_list() { sed -E 's/#.*//; s/[[:space:]]+$//; /^$/d' "$REPO_DIR/$1"; }

pacman_install() { sudo pacman -S --needed --noconfirm "$@"; }

aur_install() { yay -S --needed --noconfirm --answerclean None --answerdiff None "$@"; }

# Copies a tree onto a destination, keeping modes; sudo when the target is not $HOME.
copy_tree() {
    local src="$1" dst="$2"
    if [[ "$dst" == "$HOME"* ]]; then
        cp -rT "$src" "$dst"
    else
        sudo cp -rT "$src" "$dst"
    fi
}

# Appends a line to a file unless a line matching the regex already exists.
ensure_line() {
    local file="$1" regex="$2" line="$3"
    sudo grep -qE "$regex" "$file" 2>/dev/null || echo "$line" | sudo tee -a "$file" >/dev/null
}

# Sets key=value in /etc/kernel/cmdline, replacing any earlier value of the key.
cmdline_set() {
    local key="${1%%=*}" cur
    cur=$(sed -E "s/(^| )$key=[^ ]*//g; s/^ +//" /etc/kernel/cmdline)
    echo "$cur $1" | sudo tee /etc/kernel/cmdline >/dev/null
}

enable_units() { [[ $# -eq 0 ]] || sudo systemctl enable "$@"; }
mask_units() { [[ $# -eq 0 ]] || sudo systemctl mask "$@"; }
