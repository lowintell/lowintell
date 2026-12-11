# Tide

My Quickshell shell for Hyprland (0.57, Lua config) on Gentoo. Colours follow the wallpaper.

![Tide: dashboard (SUPER+D) open from the top, with kitty and fastfetch](preview.png)

| Folder | Goes in |
|---|---|
| `quickshell/` | `~/.config/quickshell` (run with `qs`) |
| `hypr/` | `~/.config/hypr` (`hyprland.lua` loads `tide.lua`) |
| `btop/` | `~/.config/btop` |
| `rofi/` | `~/.config/rofi` (`scripts/clipboard.sh` is the SUPER+V clipboard picker) |
| `starship.toml` | `~/.config/starship.toml` |
| `vencord/` | `~/.config/Vencord/themes` |

The colour blocks in btop, starship, the Vencord theme and `hypr/tide-colors.lua` are rewritten by the shell whenever the wallpaper changes.

## Keys

| Keys | Action |
|---|---|
| SUPER+D | Dashboard |
| SUPER+A | Quick settings |
| SUPER+N | Notifications |
| SUPER+M | Media player |
| SUPER+W | Wallpaper settings |
| SUPER+SHIFT+W | Random wallpaper |
| SUPER+comma | Settings |
| SUPER+V | Clipboard history |
| SUPER+L | Lock |
