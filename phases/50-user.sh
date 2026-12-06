#!/bin/bash
# user/ mirrors $HOME: dotfiles, user units, shell and per-user tools.
source "$(dirname "$0")/../lib/common.sh"

step "oh-my-zsh"
[[ -d "$HOME/.oh-my-zsh" ]] ||
    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended --keep-zshrc

step "User files"
copy_tree "$REPO_DIR/user" "$HOME"
chmod 700 "$HOME/.ssh"
chmod 600 "$HOME/.ssh/config"

# Konsole reads its own kdeglobals (18 wheel lines) from ~/.config/konsole-scroll; other apps scroll 1 line.
step "Konsole launcher"
sed -E "s#^Exec=konsole#Exec=env XDG_CONFIG_DIRS=$HOME/.config/konsole-scroll:$HOME/.config:/etc/xdg konsole#" \
    /usr/share/applications/org.kde.konsole.desktop > "$HOME/.local/share/applications/org.kde.konsole.desktop"
update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true

step "User units"
systemctl --user daemon-reload
mapfile -t units < <(read_list packages/user-units.list)
systemctl --user enable "${units[@]}"

step "Default shell"
sudo chsh -s /usr/bin/zsh "$USER"

step "pipx tools"
for p in $(read_list packages/pipx.list); do pipx install "$p" || true; done

step "Ruby gems"
gem install --user-install $(read_list packages/gem.list)
sudo ln -sf "$HOME/.local/share/gem/ruby/$(ruby -e 'print RbConfig::CONFIG["ruby_version"]')/bin/wpscan" /usr/local/bin/wpscan

step "Claude Code and opencode"
command -v claude >/dev/null || curl -fsSL https://claude.ai/install.sh | bash
[[ -x "$HOME/.opencode/bin/opencode" ]] || curl -fsSL https://opencode.ai/install | bash

step "VS Code extensions"
for e in $(read_list packages/vscode.list); do code --install-extension "$e" --force >/dev/null; done
