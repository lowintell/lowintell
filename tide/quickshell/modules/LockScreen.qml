import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services

// Real session lock (ext-session-lock). Used for SUPER+L and for hypridle.
// If the shell crashes while locked, the screen stays locked (that's the point);
// see scripts/lock-rescue.sh for how to get back in.
WlSessionLock {
    locked: LockService.locked
    LockSurface {}
}
