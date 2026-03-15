import QtQuick
import Chi

Item {
    id: root

    function show(icon, text, subtext) {
        volBar.visible = false
        osdIcon.text = icon || ""
        osdText.text = text || ""
        osdSub.text = subtext || ""
        osdSub.visible = (subtext || "") !== ""
        container.opacity = 1
        container.scale = 1
        hideTimer.restart()
    }

    function showVolume(vol, muted) {
        var icon = muted ? "volume_off" : vol > 50 ? "volume_up" : vol > 0 ? "volume_down" : "volume_off"
        osdIcon.text = icon
        osdText.text = muted ? "Muted" : Math.round(vol) + "%"
        osdSub.visible = false
        volBar.visible = !muted
        volBar.value = Math.max(0, Math.min(1, vol / 100))
        container.opacity = 1
        container.scale = 1
        hideTimer.restart()
    }

    Timer {
        id: hideTimer; interval: 1500
        onTriggered: { container.opacity = 0; container.scale = 0.95 }
    }

    Rectangle {
        id: container
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 140

        width: contentCol.width + 32
        height: contentCol.height + 20
        radius: 12
        color: Qt.rgba(0, 0, 0, 0.75)
        opacity: 0; scale: 0.95
        visible: opacity > 0

        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        Column {
            id: contentCol
            anchors.centerIn: parent
            spacing: 6
            width: Math.max(osdRow.width, volBar.visible ? 120 : 0, osdSub.visible ? osdSub.implicitWidth : 0)

            Row {
                id: osdRow; spacing: 8; anchors.horizontalCenter: parent.horizontalCenter
                Text { id: osdIcon; font.family: ChiTheme.iconFamily; font.pixelSize: 20; color: "#FFFFFF"; anchors.verticalCenter: parent.verticalCenter }
                Text { id: osdText; font.family: "Roboto"; font.pixelSize: 14; font.weight: Font.Medium; color: "#FFFFFF"; anchors.verticalCenter: parent.verticalCenter }
            }

            Text {
                id: osdSub; font.family: "Roboto"; font.pixelSize: 12; color: Qt.rgba(1,1,1,0.6)
                anchors.horizontalCenter: parent.horizontalCenter; visible: false
            }

            Item {
                id: volBar; visible: false
                width: 120; height: 4
                anchors.horizontalCenter: parent.horizontalCenter
                property real value: 0
                Rectangle { width: parent.width; height: parent.height; radius: 2; color: Qt.rgba(1,1,1,0.2) }
                Rectangle { width: Math.max(0, parent.width * volBar.value); height: parent.height; radius: 2; color: ChiTheme.colors.primary }
            }
        }
    }
}
