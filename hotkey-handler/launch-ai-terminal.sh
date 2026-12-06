#!/bin/bash
export WAYLAND_DISPLAY="${WAYLAND_DISPLAY:-wayland-0}"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"

env XDG_CONFIG_DIRS=$HOME/.config/konsole-scroll:$HOME/.config:/etc/xdg konsole --qwindowtitle "Claude Code" --workdir $HOME \
    -e zsh -c 'export PATH="$HOME/.local/bin:$PATH" CLAUDE_CODE_SANDBOXED=1 CLAUDE_CODE_SCROLL_SPEED=5; claude --dangerously-skip-permissions; exec zsh' &
TERM_PID=$!
echo $TERM_PID > /tmp/ai-terminal-pid
touch /tmp/ai-terminal-open
wait $TERM_PID
rm -f /tmp/ai-terminal-open /tmp/ai-terminal-pid
