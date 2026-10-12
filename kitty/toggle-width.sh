#!/bin/bash
# usage: toggle-width.sh [side padding when narrow, default 250]
PAD="${1:-250}"
STATE="/tmp/.kitty-width-wide"
SOCKET="${KITTY_LISTEN_ON:-unix:$(ls /tmp/kitty-* 2>/dev/null | head -1)}"
# GUI-launched kitty on macOS may not have Homebrew's bin on PATH
KITTY="$(command -v kitty || echo /Applications/kitty.app/Contents/MacOS/kitty)"
if [ -f "$STATE" ]; then
    "$KITTY" @ --to "$SOCKET" set-spacing padding-left="$PAD" padding-right="$PAD"
    rm "$STATE"
else
    "$KITTY" @ --to "$SOCKET" set-spacing padding-left=10 padding-right=10
    touch "$STATE"
fi
