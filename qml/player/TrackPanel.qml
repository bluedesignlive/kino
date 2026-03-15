import QtQuick
import Chi

Item {
    id: root

    required property var player
    property bool shown: false
    signal closed()
    visible: shown

    Rectangle {
        id: panel
        anchors.bottom: parent.bottom; anchors.right: parent.right
        anchors.bottomMargin: 128; anchors.rightMargin: 16
        width: 300
        height: Math.min(contentCol.implicitHeight + 32, root.height * 0.7)
        radius: 16
        color: ChiTheme.colors.surfaceContainer
        border.width: 1; border.color: ChiTheme.colors.outlineVariant
        opacity: root.shown ? 1 : 0; scale: root.shown ? 1 : 0.95
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        Flickable {
            anchors.fill: parent; anchors.margins: 16
            contentHeight: contentCol.implicitHeight; clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: contentCol; width: parent.width; spacing: 2

                // Header
                Item {
                    width: parent.width; height: 36
                    Text {
                        anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                        text: "Audio & Subtitles"
                        font.family: "Roboto"; font.pixelSize: 16; font.weight: Font.Medium
                        color: ChiTheme.colors.onSurface
                    }
                    Item {
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        width: 32; height: 32
                        Rectangle { anchors.fill: parent; radius: 16; color: closeMa.containsMouse ? Qt.rgba(1,1,1,0.08) : "transparent" }
                        Text { anchors.centerIn: parent; text: "close"; font.family: ChiTheme.iconFamily; font.pixelSize: 20; color: ChiTheme.colors.onSurfaceVariant }
                        MouseArea { id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.shown = false; root.closed() } }
                    }
                }

                // Audio section
                Item {
                    width: parent.width; height: 28
                    Text { anchors.left: parent.left; anchors.bottom: parent.bottom; text: "Audio"; font.family: "Roboto"; font.pixelSize: 11; font.weight: Font.DemiBold; color: ChiTheme.colors.onSurfaceVariant; font.capitalization: Font.AllUppercase; font.letterSpacing: 0.8 }
                }

                Repeater {
                    model: root.player.audioTracks
                    delegate: Item {
                        width: contentCol.width; height: 44
                        property bool isCurrent: modelData.id === root.player.currentAudioTrack
                        Rectangle {
                            anchors.fill: parent; radius: 8
                            color: isCurrent ? Qt.rgba(ChiTheme.colors.primary.r, ChiTheme.colors.primary.g, ChiTheme.colors.primary.b, 0.12) : aMa.containsMouse ? Qt.rgba(1,1,1,0.05) : "transparent"
                            Behavior on color { ColorAnimation { duration: 100 } }
                        }
                        // Radio icon
                        Text {
                            id: aRadio; anchors.left: parent.left; anchors.leftMargin: 8; anchors.verticalCenter: parent.verticalCenter
                            text: isCurrent ? "radio_button_checked" : "radio_button_unchecked"
                            font.family: ChiTheme.iconFamily; font.pixelSize: 18
                            color: isCurrent ? ChiTheme.colors.primary : ChiTheme.colors.onSurfaceVariant
                        }
                        // Info column — left side, elides
                        Column {
                            anchors.left: aRadio.right; anchors.leftMargin: 10
                            anchors.right: aInfoText.left; anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter; spacing: 1
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: modelData.displayName || "Track"
                                font.family: "Roboto"; font.pixelSize: 13; font.weight: Font.Medium
                                color: ChiTheme.colors.onSurface
                            }
                        }
                        // Codec + channels — right side, never elides
                        Text {
                            id: aInfoText; anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                            text: modelData.displayInfo || ""
                            font.family: "Roboto"; font.pixelSize: 11
                            color: ChiTheme.colors.onSurfaceVariant
                        }
                        MouseArea { id: aMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.player.setCurrentAudioTrack(modelData.id) }
                    }
                }

                Text {
                    visible: root.player.audioTracks.length === 0
                    text: "No audio tracks"; font.family: "Roboto"; font.pixelSize: 13; color: ChiTheme.colors.onSurfaceVariant; leftPadding: 8; topPadding: 4; bottomPadding: 4
                }

                Rectangle { width: parent.width; height: 1; color: ChiTheme.colors.outlineVariant }

                // Subtitle section
                Item {
                    width: parent.width; height: 28
                    Text { anchors.left: parent.left; anchors.bottom: parent.bottom; text: "Subtitles"; font.family: "Roboto"; font.pixelSize: 11; font.weight: Font.DemiBold; color: ChiTheme.colors.onSurfaceVariant; font.capitalization: Font.AllUppercase; font.letterSpacing: 0.8 }
                }

                Repeater {
                    model: root.player.subtitleTracks
                    delegate: Item {
                        width: contentCol.width; height: 44
                        property bool isCurrent: modelData.id === root.player.currentSubtitleTrack
                        Rectangle {
                            anchors.fill: parent; radius: 8
                            color: isCurrent ? Qt.rgba(ChiTheme.colors.primary.r, ChiTheme.colors.primary.g, ChiTheme.colors.primary.b, 0.12) : sMa.containsMouse ? Qt.rgba(1,1,1,0.05) : "transparent"
                            Behavior on color { ColorAnimation { duration: 100 } }
                        }
                        Text {
                            id: sRadio; anchors.left: parent.left; anchors.leftMargin: 8; anchors.verticalCenter: parent.verticalCenter
                            text: isCurrent ? "radio_button_checked" : "radio_button_unchecked"
                            font.family: ChiTheme.iconFamily; font.pixelSize: 18
                            color: isCurrent ? ChiTheme.colors.primary : ChiTheme.colors.onSurfaceVariant
                        }
                        Column {
                            anchors.left: sRadio.right; anchors.leftMargin: 10
                            anchors.right: sInfoText.left; anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter; spacing: 1
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: modelData.displayName || "Track"
                                font.family: "Roboto"; font.pixelSize: 13; font.weight: Font.Medium
                                color: ChiTheme.colors.onSurface
                            }
                        }
                        Text {
                            id: sInfoText; anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                            text: modelData.displayInfo || ""
                            font.family: "Roboto"; font.pixelSize: 11
                            color: ChiTheme.colors.onSurfaceVariant
                        }
                        MouseArea { id: sMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.player.setCurrentSubtitleTrack(modelData.id) }
                    }
                }

                // None
                Item {
                    width: contentCol.width; height: 44
                    property bool isCurrent: root.player.currentSubtitleTrack === 0
                    Rectangle {
                        anchors.fill: parent; radius: 8
                        color: isCurrent ? Qt.rgba(ChiTheme.colors.primary.r, ChiTheme.colors.primary.g, ChiTheme.colors.primary.b, 0.12) : noneMa.containsMouse ? Qt.rgba(1,1,1,0.05) : "transparent"
                        Behavior on color { ColorAnimation { duration: 100 } }
                    }
                    Text {
                        id: nRadio; anchors.left: parent.left; anchors.leftMargin: 8; anchors.verticalCenter: parent.verticalCenter
                        text: parent.isCurrent ? "radio_button_checked" : "radio_button_unchecked"
                        font.family: ChiTheme.iconFamily; font.pixelSize: 18
                        color: parent.isCurrent ? ChiTheme.colors.primary : ChiTheme.colors.onSurfaceVariant
                    }
                    Text { anchors.left: nRadio.right; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: "None"; font.family: "Roboto"; font.pixelSize: 13; font.weight: Font.Medium; color: ChiTheme.colors.onSurface }
                    MouseArea { id: noneMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.player.setCurrentSubtitleTrack(0) }
                }
            }
        }
    }

    MouseArea { anchors.fill: parent; visible: root.shown; z: -1; onClicked: { root.shown = false; root.closed() } }
}
