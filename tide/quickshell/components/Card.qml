import QtQuick
import qs.config

// Slightly raised surface inside a panel.
Rectangle {
    radius: Theme.radius - 4
    color: Theme.card
    border.width: 1
    border.color: Theme.alpha(Theme.border, 0.5)
}
