#!/bin/bash
# CABAL Online (EU) under Wine. The launcher's info host
# c1eu.info01.playthisgame.com no longer resolves, so it is mapped to 127.0.0.1
# where cabal-patch-proxy.service forwards to the live CDN.
source "$(dirname "$0")/../lib/common.sh"
PREFIX="$HOME/Games/cabal-online"
GAMEDIR="$PREFIX/drive_c/Program Files (x86)/CABAL Online (EU)"

step "Wine, winetricks and the 32-bit runtime"
pacman_install wine winetricks wine-mono wine-gecko \
    lib32-gnutls lib32-alsa-lib lib32-alsa-plugins lib32-libpulse \
    lib32-mpg123 lib32-giflib lib32-libjpeg-turbo lib32-openal lib32-libxcomposite

step "Redirect the dead info host to the local patch proxy"
ensure_line /etc/hosts 'c1eu\.info01\.playthisgame\.com' '127.0.0.1 c1eu.info01.playthisgame.com'
sudo systemctl enable --now cabal-patch-proxy.service

step "win64 prefix (wine 11 new WoW64 has no win32 prefix)"
if [[ ! -d "$PREFIX" ]]; then
    WINEPREFIX="$PREFIX" WINEARCH=win64 WINEDLLOVERRIDES="mscoree,mshtml=" wineboot -u
fi

step "Fonts and native d3dx9/d3dcompiler"
WINEPREFIX="$PREFIX" WINEARCH=win64 WINEDLLOVERRIDES="mscoree,mshtml=" \
    winetricks -q corefonts tahoma d3dx9 d3dcompiler_43 d3dcompiler_47

cat <<EOF

=== 5. MANUAL steps (cannot be automated) ===
  a) Register / log in at cabaleu.playthisgame.com and download the client
     installer (11132014_EU_Setup.exe, ~2GB).
  b) Install:
     WINEPREFIX="$PREFIX" WINEARCH=win64 wine ~/Downloads/11132014_EU_Setup.exe
  c) Start the launcher; thanks to the proxy it patches (v677 -> current,
     downloads ~11GB), "Update Complete" -> START -> log in with your
     PlayThisGame account.
  Menu entry (hi-def logo): user/.local/share/applications/cabal-online-eu.desktop
  Launcher: ~/.local/bin/cabal-online-eu.sh  (proxy service runs in the background)

Note: the 11GB game data is not tracked in the repo; it downloads via the
launcher patch.
EOF
