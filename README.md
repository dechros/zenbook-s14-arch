# zenbook-s14-arch

Post-install configuration for ASUS Zenbook S14 (UX5406SA) on CachyOS (Arch Linux) with KDE Plasma Wayland.

## Hardware

- CPU: Intel Core Ultra 7 258V (Lunar Lake)
- GPU: Intel Arc Graphics 140V (xe driver)
- Display: 2880x1800 OLED 120Hz
- Audio: CS35L56 / CS42L43 / DMIC via SoundWire
- WiFi/BT: Intel BE201 Wi-Fi 7
- NPU: Intel VPU

## What it configures

- ISH firmware from [dantmnf/zenbook-s14-linux](https://github.com/dantmnf/zenbook-s14-linux) for sensor hub and Fn keys
- `wireless-regdb` so Wi-Fi 7 6 GHz band is usable
- KDE Plasma tray, display, Bluetooth, GTK theme and Window Title applet
- Konsole profile with MesloLGS Nerd Font 10pt and a dark colorscheme
- Scroll speed: Konsole scrolls 18 lines per mouse notch through its own `kdeglobals` (`~/.config/konsole-scroll`, loaded via `XDG_CONFIG_DIRS` in its launcher), other Qt apps 1 line; Mouse and touchpad settings live in `user/.config/kcminputrc`: flat acceleration, G305 pointer speed 0.6 and scroll factor 1 (below 1 drops every other notch in TUI apps), touchpad pointer speed 0.5, scroll factor 0.08 and natural scrolling. The AI terminal starts Claude Code with `CLAUDE_CODE_SCROLL_SPEED=5`
- Zsh, oh-my-zsh and Powerlevel10k; PATH includes language toolchain bins
- pipx, gem, Claude Code, opencode and VS Code extensions (`scripts/16-user-tools.sh`)
- No keyring anywhere: KWallet disabled, `kwalletd6` and the kwallet Secret portal blocked from D-Bus activation, the portal Secret interface set to `none`; Chrome and Electron use `--password-store=basic`, and Chrome's secret-portal key provider is disabled so the sync passphrase survives restarts
- Chrome flags for Wayland
- Electron Wayland hint and system default shell via `/etc/environment`
- Locale: English UI with Turkish currency, number and measurement formats; the Plasma session overrides the time format to `en_GB`
- Keyboard backlight level saved before suspend and restored after resume
- USB HID autosuspend disabled
- `fwupd` with its refresh timer for LVFS firmware updates, Intel GPU/NPU userspace (VPL, Level Zero, NPU driver, media tools) and `asusctl`
- `zapret` DPI bypass with forced Cloudflare DNS, hibernate resume setup and the console font kernel parameter
- Lock screen unlock after resume: the i8042 keyboard port is rescanned, which recreates the internal keyboard. The hotkey handler survives this: it releases held keys, re-grabs the new keyboard (waiting up to 10 s) and forwards no key presses for 1.5 s, so no stray key reaches the lock screen. The `kde` PAM service skips faillock so the greeter's premature authentication request on resume cannot lock the account
- KDE BreezeDark color scheme, 2880x1800 @120 Hz with 200% scale
- Hotkey handler service (see `hotkey-handler/`):
  - Camera key toggles USB bind with GPIO LED and an OSD
  - Copilot key (F23) launches, focuses, minimizes or restores the AI terminal window in Konsole
  - Meta+P (Fn+F7) opens the KScreen display configuration OSD and auto-hides after 3 seconds
  - Meta+. (Fn+F8) opens the Plasma emoji selector
  - Meta+F opens KRunner
  - Meta+P, Meta+. and Meta+F are consumed so they do not leak to focused apps

## Layout

```
install.sh              main entry, runs scripts/* in order
scripts/                install phases (firmware, CachyOS, packages, tools, user tools, system, hotkey, zapret, user, env, display, graphics, hibernate, optional Cabal Online)
hotkey-handler/         source for the hotkey systemd service
system/                 files copied to /
user/                   files copied to $HOME
```

## Install

```bash
git clone https://github.com/dechros/zenbook-s14-arch.git
cd zenbook-s14-arch
./install.sh
```

Reboot when finished.
