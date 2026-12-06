#!/bin/bash
set -e

echo "=== Python tools (pipx) ==="
for p in bloodhound btlejack dirsearch dnsrecon fierce impacket mitm6 volatility3 \
    git+https://github.com/laramies/theHarvester.git; do
    pipx install "$p" || true
done

echo "=== Ruby tools (gem) ==="
sudo pacman -S --needed --noconfirm ruby
gem install --user-install evil-winrm wpscan
sudo ln -sf "$HOME/.local/share/gem/ruby/$(ruby -e 'print RbConfig::CONFIG["ruby_version"]')/bin/wpscan" /usr/local/bin/wpscan

echo "=== Claude Code and opencode ==="
command -v claude >/dev/null || curl -fsSL https://claude.ai/install.sh | bash
[ -x "$HOME/.opencode/bin/opencode" ] || curl -fsSL https://opencode.ai/install | bash

echo "=== VS Code extensions ==="
for e in \
    anthropic.claude-code christian-kohler.path-intellisense \
    cschlosser.doxdocgen dan-c-underwood.arm \
    davidanson.vscode-markdownlint dbaeumer.vscode-eslint \
    dsznajder.es7-react-js-snippets ecmel.vscode-html-css \
    editorconfig.editorconfig eirikpre.systemverilog hbohlin.vhdl-ls \
    kylemicallefbonnici.dts-lsp marus25.cortex-debug \
    mcu-debug.debug-tracker-vscode mcu-debug.memory-view \
    mcu-debug.peripheral-viewer mcu-debug.rtos-views mhutchie.git-graph \
    ms-python.debugpy ms-python.python ms-python.vscode-pylance \
    ms-python.vscode-python-envs ms-vscode.cmake-tools \
    ms-vscode.cpp-devtools ms-vscode.cpptools \
    ms-vscode.cpptools-extension-pack ms-vscode.cpptools-themes \
    ms-vscode.hexeditor ms-vscode.makefile-tools ms-vscode.powershell \
    mshr-h.veriloghdl platformio.platformio-ide puorc.awesome-vhdl \
    rashwell.tcl redhat.vscode-xml redhat.vscode-yaml sleutho.tcl \
    sst-dev.opencode teros-technology.teroshdl theqtcompany.qt \
    theqtcompany.qt-core theqtcompany.qt-cpp theqtcompany.qt-cpp-pack \
    theqtcompany.qt-qml theqtcompany.qt-ui tomoki1207.pdf twxs.cmake \
    usernamehw.errorlens wix.vscode-import-cost \
    xabikos.javascriptsnippets yzhang.markdown-all-in-one \
    zixuanwang.linkerscript
do
    code --install-extension "$e" --force >/dev/null
done
