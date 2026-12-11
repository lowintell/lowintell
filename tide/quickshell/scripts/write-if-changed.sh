#!/bin/sh
# Usage: write-if-changed.sh PATH CONTENT [PATH CONTENT ...]
# Writes each file atomically, but only if its content changed, and prints
# the paths that were actually written (so the shell knows what to reload).
while [ $# -ge 2 ]; do
    path=$1 content=$2
    shift 2
    tmp="$path.tide-tmp"
    mkdir -p "$(dirname "$path")" || continue
    printf '%s' "$content" > "$tmp" || continue
    if cmp -s "$tmp" "$path"; then
        rm -f "$tmp"
    else
        mv -f "$tmp" "$path" && echo "$path"
    fi
done
