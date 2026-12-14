# Tide

My Quickshell shell for Hyprland (0.57, Lua config) on Gentoo. Colours follow the wallpaper.

![Tide: dashboard (SUPER+D) open from the top, with kitty and fastfetch](preview.png)

| Folder | Goes in |
|---|---|
| `quickshell/` | `~/.config/quickshell` (run with `qs`) |
| `hypr/` | `~/.config/hypr` (`hyprland.lua` loads `tide.lua`) |
| `btop/` | `~/.config/btop` |
| `rofi/` | `~/.config/rofi` (optional: Tide has its own launcher and clipboard now) |
| `starship.toml` | `~/.config/starship.toml` |
| `vencord/` | `~/.config/Vencord/themes` |

Also in the shell: an equalizer for Firefox's audio only (button in the media panel), a Portage build monitor on the dashboard, and a Firefox-only audio visualizer.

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
| SUPER+R | App launcher (search, maths, shut down, icon themes) |
| SUPER+V | Clipboard history (with pins) |
| SUPER+L | Lock |
