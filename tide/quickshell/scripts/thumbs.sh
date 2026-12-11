#!/bin/sh
# Usage: thumbs.sh WALLPAPER_DIR THUMB_DIR
# Prints "image<TAB>thumbnail" for every image. Thumbnails (360px wide JPEGs)
# are made once with ffmpeg and reused until the image changes, so opening
# the picker doesn't decode 30 full-size wallpapers every time.
dir=$1 out=$2
mkdir -p "$out"
find "$dir" -maxdepth 1 -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' -o -iname '*.gif' \) | sort |
while IFS= read -r img; do
    thumb="$out/$(printf '%s' "$img" | md5sum | cut -c1-16).jpg"
    if [ ! -s "$thumb" ] || [ "$img" -nt "$thumb" ]; then
        nice -n 15 ffmpeg -loglevel error -y -i "$img" -frames:v 1 -vf "scale=360:-2" -q:v 4 "$thumb" </dev/null || thumb=$img
    fi
    printf '%s\t%s\n' "$img" "$thumb"
done
