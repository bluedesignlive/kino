import QtQuick
import Chi

Item {
    id: root

    function show(icon, text, subtext) {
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
        volBar.value = vol / 100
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

        width: osdRow.implicitWidth + 32
        height: osdCol.implicitHeight + 24
        radius: 12
        color: Qt.rgba(0, 0, 0, 0.75)
        opacity: 0; scale: 0.95
        visible: opacity > 0

        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        Column {
            id: osdCol
            anchors.centerIn: parent; spacing: 4

            Row {
                id: osdRow; spacing: 10; anchors.horizontalCenter: parent.horizontalCenter
                Text { id: osdIcon; font.family: ChiTheme.iconFamily; font.pixelSize: 22; color: "#FFFFFF"; anchors.verticalCenter: parent.verticalCenter }
                Text { id: osdText; font.family: "Roboto"; font.pixelSize: 15; font.weight: Font.Medium; color: "#FFFFFF"; anchors.verticalCenter: parent.verticalCenter }
            }

            Text { id: osdSub; font.family: "Roboto"; font.pixelSize: 12; color: Qt.rgba(1,1,1,0.7); anchors.horizontalCenter: parent.horizontalCenter; visible: false }

            // Volume bar
            Item {
                id: volBar; visible: false; width: 160; height: 4; anchors.horizontalCenter: parent.horizontalCenter
                property real value: 0
                Rectangle { anchors.fill: parent; radius: 2; color: Qt.rgba(1,1,1,0.2) }
                Rectangle { width: parent.width * volBar.value; height: parent.height; radius: 2; color: ChiTheme.colors.primary }
            }
        }
    }
}
