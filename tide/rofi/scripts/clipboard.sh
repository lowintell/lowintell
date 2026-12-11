#!/bin/sh
# Clipboard history picker: cliphist + rofi (colours come from Tide via config.rasi).
#   Enter        copy the entry (then paste with Ctrl+V)
#   Alt+D        delete the highlighted entry (e.g. a password)
#   Alt+Shift+D  clear the whole history
#   Escape       close; your current clipboard is left alone
# Images show as thumbnails (newest 40, cached in ~/.cache/cliphist-thumbs); older ones as "Image WxH".

thumbs="${XDG_CACHE_HOME:-$HOME/.cache}/cliphist-thumbs"
mkdir -p "$thumbs"
tab=$(printf '\t')

lines() {
    list=$(cliphist list)
    # thumbnails for the newest 40 images that don't have one yet (only new images cost time)
    printf '%s\n' "$list" | awk -F '\t' '$2 ~ /^\[\[ binary data/ { print $1; if (++n == 40) exit }' |
    while read -r id; do
        t="$thumbs/$id.png"
        [ -s "$t" ] && continue
        printf '%s\t\n' "$id" | cliphist decode 2>/dev/null |
            ffmpeg -loglevel quiet -y -f image2pipe -i - -vf "scale='min(256,iw)':-2" "$t" 2>/dev/null
    done
    # one awk pass formats everything; images get their thumbnail as a rofi icon
    have=$(ls "$thumbs" 2>/dev/null | tr '\n' ' ')
    printf '%s\n' "$list" | awk -F '\t' -v dir="$thumbs" -v have=" $have" '
        $2 ~ /^\[\[ binary data/ {
            size = ""
            if (match($2, /[0-9]+x[0-9]+/)) { size = substr($2, RSTART, RLENGTH); sub("x", "×", size) }
            if (index(have, " " $1 ".png ")) printf "%s\tImage %s\0icon\037%s/%s.png\n", $1, size, dir, $1
            else printf "%s\t󰋩  Image %s\n", $1, size
            next
        }
        { print }'
}

while :; do
    sel=$(lines | rofi -dmenu -i -p "Clipboard" -show-icons \
        -display-columns 2 -display-column-separator "$tab" \
        -kb-custom-1 "Alt+d" -kb-custom-2 "Alt+Shift+d" \
        -mesg "Enter copy  ·  Alt+D delete  ·  Alt+Shift+D clear all")
    code=$?
    case $code in
        0)  [ -n "$sel" ] && printf '%s\n' "$sel" | cliphist decode | wl-copy
            break ;;
        10) [ -n "$sel" ] && printf '%s\n' "$sel" | cliphist delete
            rm -f "$thumbs/${sel%%"$tab"*}.png"
            continue ;;                       # reopen the list after deleting
        11) cliphist wipe; rm -f "$thumbs"/*.png
            break ;;
        *)  break ;;                          # Escape: do nothing
    esac
done

# drop thumbnails of entries that no longer exist
ids=$(cliphist list | cut -f1)
for f in "$thumbs"/*.png; do
    [ -e "$f" ] || continue
    n=$(basename "$f" .png)
    printf '%s\n' "$ids" | grep -qx "$n" || rm -f "$f"
done
