#!/bin/sh
# Usage: reload-apps.sh [kitty] [btop] [nvim] [hypr <lua expression>]
# Tells running programs to pick up freshly written colours.
while [ $# -gt 0 ]; do
    case $1 in
        kitty)
            # SIGUSR1 makes every kitty window re-read kitty.conf (and its includes)
            pkill -USR1 -x kitty 2>/dev/null ;;
        btop)
            # SIGUSR2 makes btop (1.4+) re-read btop.conf and its theme
            pkill -USR2 -x btop 2>/dev/null ;;
        nvim)
            # re-run the DuskCoast colorscheme in every running Neovim
            for s in "${XDG_RUNTIME_DIR:-/tmp}"/nvim.*; do
                [ -S "$s" ] && timeout 2 nvim --server "$s" --remote-expr 'execute("silent! DuskCoast")' >/dev/null 2>&1
            done ;;
        hypr)
            shift
            hyprctl eval "$1" >/dev/null ;;
    esac
    shift
done
exit 0
