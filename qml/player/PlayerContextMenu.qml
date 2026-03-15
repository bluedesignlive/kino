import QtQuick
import Chi

ContextMenu {
    id: root

    required property var player
    property bool isFullscreen: false

    signal requestFullscreen()
    signal requestOpenFile()

    MenuItem {
        leadingIcon: root.player.playing ? "pause" : "play_arrow"
        text: root.player.playing ? "Pause" : "Play"
        trailingText: "Space"
        onClicked: root.player.togglePlayPause()
    }

    MenuDivider {}

    MenuItem {
        leadingIcon: root.isFullscreen ? "fullscreen_exit" : "fullscreen"
        text: root.isFullscreen ? "Exit Fullscreen" : "Fullscreen"
        trailingText: "F"
        onClicked: root.requestFullscreen()
    }

    MenuDivider {}

    MenuItem { leadingIcon: "speed"; text: "Speed: " + root.player.speed.toFixed(2) + "\u00d7"; enabled: false }
    MenuItem { leadingIcon: "remove"; text: "Slower"; trailingText: "["; onClicked: root.player.changeSpeed(-0.25) }
    MenuItem { leadingIcon: "add"; text: "Faster"; trailingText: "]"; onClicked: root.player.changeSpeed(0.25) }
    MenuItem { leadingIcon: "replay"; text: "Reset Speed"; trailingText: "Bksp"; onClicked: root.player.setSpeed(1.0) }

    MenuDivider {}

    MenuItem { leadingIcon: "folder_open"; text: "Open File"; trailingText: "Ctrl+O"; onClicked: root.requestOpenFile() }
}
