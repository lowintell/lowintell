#!/bin/sh
# Usage: firefox-art.sh ART_URL OUT_DIR
# Firefox publishes album art over MPRIS as a file:// URL pointing into its own
# artwork cache (~/.config/mozilla/firefox/firefox-mpris/<id>.png). The file can be
# announced a moment before Firefox finishes writing it, and Firefox reuses
# names, so: wait until it has data, then copy it under a name made from its
# mtime, size and path. A new name per image means Qt never shows a stale picture.
# No network, no yt-dlp.
url=$1 out=$2
case $url in
    file://*) src=${url#file://} ;;
    *) exit 0 ;;
esac
i=0
while [ ! -s "$src" ] && [ $i -lt 12 ]; do sleep 0.25; i=$((i + 1)); done
[ -s "$src" ] || exit 0
mkdir -p "$out"
dst="$out/art-$(stat -c %Y-%s "$src")-$(printf '%s' "$src" | md5sum | cut -c1-12).png"
[ -s "$dst" ] || cp -f "$src" "$dst" || exit 0
# keep only the 6 newest copies
ls -1t "$out"/art-* 2>/dev/null | tail -n +7 | while IFS= read -r old; do rm -f "$old"; done
echo "$dst"
