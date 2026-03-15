import QtQuick
import Chi

Item {
    id: root

    required property var player
    property bool paused: !player.playing
    property bool controlsVisible: true

    function show() {
        controlsVisible = true
        if (!paused) hideTimer.restart()
    }

    function hide() {
        if (paused) return
        if (barHover.hovered) { hideTimer.restart(); return }
        controlsVisible = false
    }

    Timer { id: hideTimer; interval: 3000; onTriggered: root.hide() }

    onPausedChanged: {
        if (paused) { hideTimer.stop(); controlsVisible = true }
        else hideTimer.restart()
    }

    signal toggleFullscreen()
    signal openTrackPanel()

    function formatTime(secs) {
        if (isNaN(secs) || secs < 0) return "0:00"
        var h = Math.floor(secs / 3600)
        var m = Math.floor((secs % 3600) / 60)
        var s = Math.floor(secs % 60)
        if (h > 0) return h + ":" + (m<10?"0":"") + m + ":" + (s<10?"0":"") + s
        return m + ":" + (s<10?"0":"") + s
    }

    component PlayerButton: Item {
        property string icon: ""; property int iconSize: 24
        signal clicked()
        width: iconSize + 16; height: iconSize + 16
        Rectangle {
            anchors.fill: parent; radius: width / 2
            color: btnMa.pressed ? Qt.rgba(1,1,1,0.15) : btnMa.containsMouse ? Qt.rgba(1,1,1,0.08) : "transparent"
            Behavior on color { ColorAnimation { duration: 100 } }
        }
        Text { anchors.centerIn: parent; text: parent.icon; font.family: ChiTheme.iconFamily; font.pixelSize: parent.iconSize; color: Qt.rgba(1,1,1,0.9) }
        MouseArea { id: btnMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
    }

    Rectangle {
        id: bar
        anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 16
        height: 96; radius: 16; color: Qt.rgba(0, 0, 0, 0.85)
        opacity: root.controlsVisible ? 1 : 0; visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: root.controlsVisible ? 200 : 400; easing.type: Easing.OutCubic } }
        transform: Translate { y: root.controlsVisible ? 0 : 20; Behavior on y { NumberAnimation { duration: root.controlsVisible ? 200 : 400; easing.type: Easing.OutCubic } } }

        HoverHandler { id: barHover }
        MouseArea { anchors.fill: parent; hoverEnabled: true; onPositionChanged: root.show() }

        // Title row — chapter name
        Text {
            anchors.top: parent.top; anchors.topMargin: 4; anchors.horizontalCenter: parent.horizontalCenter
            visible: text !== ""
            text: root.player.currentChapterTitle || ""
            font.family: "Roboto"; font.pixelSize: 11
            color: Qt.rgba(1, 1, 1, 0.6)
        }

        Item {
            id: seekRow
            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
            anchors.topMargin: 14; anchors.leftMargin: 16; anchors.rightMargin: 16; height: 24

            Text { id: currentTimeLabel; anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; text: root.formatTime(root.player.position); font.family: "Roboto"; font.pixelSize: 12; color: Qt.rgba(1,1,1,0.9); width: 52 }
            Text { id: durationLabel; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: root.formatTime(root.player.duration); font.family: "Roboto"; font.pixelSize: 12; color: Qt.rgba(1,1,1,0.7); horizontalAlignment: Text.AlignRight; width: 52 }

            Item {
                id: seekBar
                anchors.left: currentTimeLabel.right; anchors.right: durationLabel.left
                anchors.leftMargin: 8; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; height: 24

                property bool seeking: false; property real seekValue: 0
                property real progress: root.player.duration > 0 ? root.player.position / root.player.duration : 0
                property real displayProgress: seeking ? seekValue : progress
                property bool hovered: seekMouse.containsMouse || seeking

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter; width: parent.width
                    height: seekBar.hovered ? 8 : 4; radius: height / 2
                    color: Qt.rgba(1,1,1,0.15)
                    Behavior on height { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Rectangle { width: Math.max(0, parent.width * seekBar.displayProgress); height: parent.height; radius: parent.radius; color: ChiTheme.colors.primary }
                }

                // Chapter markers
                Repeater {
                    model: root.player.chapters
                    Rectangle {
                        visible: root.player.duration > 0
                        x: (modelData.time / root.player.duration) * seekBar.width - 1
                        anchors.verticalCenter: parent.verticalCenter
                        width: 2; height: seekBar.hovered ? 8 : 4; radius: 1
                        color: Qt.rgba(1, 1, 1, 0.8)
                        Behavior on height { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    }
                }

                Rectangle {
                    visible: seekBar.hovered
                    x: seekBar.width * seekBar.displayProgress - width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16; height: 16; radius: 8; color: ChiTheme.colors.primary
                    scale: seekMouse.pressed ? 1.3 : 1.0
                    Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
                }

                MouseArea {
                    id: seekMouse; anchors.fill: parent; hoverEnabled: true
                    onPressed: function(mouse) { seekBar.seeking = true; seekBar.seekValue = clampSeek(mouse.x) }
                    onPositionChanged: function(mouse) { root.show(); if (pressed) { seekBar.seekValue = clampSeek(mouse.x); root.player.seek(seekBar.seekValue * root.player.duration) } }
                    onReleased: { root.player.seek(seekBar.seekValue * root.player.duration); seekBar.seeking = false }
                    function clampSeek(mx) { return Math.max(0, Math.min(1, mx / seekBar.width)) }
                }
            }
        }

        Item {
            anchors.top: seekRow.bottom; anchors.topMargin: 4
            anchors.left: parent.left; anchors.right: parent.right
            anchors.leftMargin: 8; anchors.rightMargin: 8; height: 40

            Row {
                anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; spacing: 0
                PlayerButton { icon: "replay_10"; onClicked: root.player.seekRelative(-10) }
                PlayerButton { icon: root.paused ? "play_arrow" : "pause"; iconSize: 32; onClicked: root.player.togglePlayPause() }
                PlayerButton { icon: "forward_10"; onClicked: root.player.seekRelative(10) }
            }

            Rectangle {
                anchors.centerIn: parent; visible: Math.abs(root.player.speed - 1.0) > 0.01
                width: speedLabel.implicitWidth + 16; height: 28; radius: 14; color: Qt.rgba(1,1,1,0.1)
                Text { id: speedLabel; anchors.centerIn: parent; text: root.player.speed.toFixed(2) + "\u00d7"; font.family: "Roboto"; font.pixelSize: 13; font.weight: Font.Medium; color: Qt.rgba(1,1,1,0.9) }
            }

            Row {
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 0

                PlayerButton {
                    icon: root.player.muted || root.player.volume === 0 ? "volume_off" : root.player.volume <= 50 ? "volume_down" : "volume_up"
                    onClicked: root.player.toggleMute()
                }
                Item {
                    width: 100; height: 40; anchors.verticalCenter: parent.verticalCenter
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: Qt.rgba(1,1,1,0.2)
                        Rectangle { width: parent.width * (root.player.volume / 100); height: parent.height; radius: parent.radius; color: root.player.muted ? Qt.rgba(1,1,1,0.4) : ChiTheme.colors.primary }
                    }
                    Rectangle { x: parent.width * (root.player.volume / 100) - 6; anchors.verticalCenter: parent.verticalCenter; width: 12; height: 12; radius: 6; color: "#FFF"; visible: volMouse.containsMouse || volMouse.pressed }
                    MouseArea {
                        id: volMouse; anchors.fill: parent; hoverEnabled: true
                        onPressed: function(mouse) { root.player.setVolume(mouse.x / width * 100) }
                        onPositionChanged: function(mouse) { root.show(); if (pressed) root.player.setVolume(mouse.x / width * 100) }
                    }
                }
                PlayerButton { icon: "subtitles"; onClicked: root.openTrackPanel() }
                PlayerButton { icon: "fullscreen"; onClicked: root.toggleFullscreen() }
            }
        }
    }
}
