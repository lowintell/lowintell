#!/bin/sh
# EMERGENCY UNLOCK: use only if the shell crashed while the screen was locked.
#
#   1. Press Ctrl+Alt+F2 (or F3...) to get a text console, and log in as yourself.
#   2. Run:  sh ~/.config/quickshell/scripts/lock-rescue.sh
#   3. Press Ctrl+Alt+F1 (or whichever F-key your Hyprland session is on; try F7 too)
#      and unlock normally with your password.
#
# How it works: Hyprland keeps the screen locked when a locker dies (safe by design).
# Your hyprland.lua sets misc.allow_session_lock_restore = true, so a NEW locker is
# allowed to take over. This script asks Hyprland to start the shell again (with
# Hyprland's own environment), then tells it to lock, which brings up a working
# password prompt.
uid=$(id -u)
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$uid}"
sig=$(ls -t "$XDG_RUNTIME_DIR/hypr" 2>/dev/null | head -n1)
if [ -z "$sig" ]; then
    echo "No running Hyprland found for this user." >&2
    exit 1
fi
export HYPRLAND_INSTANCE_SIGNATURE=$sig

hyprctl eval 'hl.config({ misc = { allow_session_lock_restore = true } })' >/dev/null
pkill -x qs 2>/dev/null
pkill -x quickshell 2>/dev/null
sleep 1
hyprctl dispatch 'hl.dsp.exec_cmd("qs")' >/dev/null
echo "Restarting the shell..."
i=0
until qs ipc call lock lock 2>/dev/null; do
    i=$((i + 1))
    if [ $i -ge 20 ]; then
        echo "The shell didn't come back. Last resort (closes all your windows):" >&2
        echo "  hyprctl dispatch 'hl.dsp.exit()'" >&2
        exit 1
    fi
    sleep 0.5
done
echo "Done. Switch back to your session (Ctrl+Alt+F1, or F7) and unlock with your password."
