//@ pragma UseQApplication
// Tide: a modular Quickshell shell for Hyprland.
//   config/     settings (settings.json), theme, shared UI state
//   services/   data sources: media, notifications, audio, network, wallpaper, theme export, lock
//   components/ reusable widgets
//   modules/    things on screen; each can be switched off in Settings → Modules
//   scripts/    small helpers (thumbnails, Firefox album art, colour export, lock rescue)
import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.modules
import qs.modules.bar
import qs.modules.settings

ShellRoot {
    // Singletons start lazily; touch the ones that must run from the start.
    Component.onCompleted: [Paths.cache, ThemeService.status, WallpaperService.current, NotifService.count, LockService.locked, BuildService.enabled, EqService.enabled]

    LazyLoader { active: Settings.modules.bar; Bar {} }
    LazyLoader { active: Settings.modules.media; MediaPanel {} }
    LazyLoader { active: Settings.modules.media; EqPanel {} }
    LazyLoader { active: Settings.modules.clipboard; ClipboardPanel {} }
    LazyLoader { active: Settings.modules.launcher; LauncherPanel {} }
    LazyLoader { active: Settings.modules.quickSettings; QuickSettings {} }
    LazyLoader { active: Settings.modules.notifications; NotificationCenter {} }
    LazyLoader { active: Settings.modules.notifications; NotificationPopups {} }
    LazyLoader { active: Settings.modules.osd; Osd {} }
    LazyLoader { active: Settings.modules.dashboard; Dashboard {} }
    LazyLoader { active: Settings.modules.lockscreen; LockScreen {} }
    LazyLoader { active: UiState.settingsOpen; SettingsWindow {} }
}
