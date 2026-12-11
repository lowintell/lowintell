pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import qs.config

// Session lock state + password check through PAM (/etc/pam.d/login).
Singleton {
    id: root

    property bool locked: false
    property bool busy: false
    property string message: ""
    property string pending: ""

    function lock() {
        if (!Settings.modules.lockscreen) return;
        UiState.close();
        message = "";
        locked = true;
    }
    function tryUnlock(password) {
        if (busy || password === "") return;
        pending = password;
        busy = true;
        message = "";
        pam.start();
    }

    PamContext {
        id: pam
        config: "login"
        onPamMessage: {
            if (responseRequired) {
                respond(root.pending);
                root.pending = "";
            } else if (messageIsError) {
                root.message = message;
            }
        }
        onCompleted: result => {
            root.busy = false;
            root.pending = "";
            if (result === PamResult.Success) {
                root.locked = false;
                root.message = "";
            } else {
                root.message = result === PamResult.MaxTries ? "Too many attempts" : "Wrong password";
            }
        }
        onError: err => {
            root.busy = false;
            root.pending = "";
            root.message = "Authentication error: " + PamError.toString(err);
        }
    }

    // hypridle and SUPER+L call: qs ipc call lock lock
    // Disabled together with the lockscreen module, so hypridle falls back to swaylock.
    IpcHandler {
        target: "lock"
        enabled: Settings.modules.lockscreen
        function lock(): void { root.lock(); }
        function isLocked(): bool { return root.locked; }
    }
}
