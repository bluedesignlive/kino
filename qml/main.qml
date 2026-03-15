import QtQuick
import QtQuick.Window
import QtQuick.Dialogs
import Chi
import Kino 1.0
import "player"

ChiApplicationWindow {
    id: window

    property bool hasFile: false
    property bool loading: false
    property string fileName: ""
    property string filePath: ""
    property bool isFullscreen: visibility === Window.FullScreen
    property bool showWelcome: typeof cliFiles === "undefined" || cliFiles.length === 0

    title: hasFile ? "Kino \u2014 " + (mpv.mediaTitle || fileName) : "Kino"
    width: 1280; height: 720; minimumWidth: 640; minimumHeight: 400
    showMenu: false; showTitle: true; centerTitle: true; toolbarHeight: 40
    toolbarVisible: !isFullscreen

    function toggleFullscreen() { if (isFullscreen) showNormal(); else showFullScreen() }
    function openFileDialog() { fileDialog.open() }

    function openFile(path) {
        if (filePath !== "" && hasFile)
            WatchHistory.savePosition(filePath, mpv.position, mpv.duration)
        filePath = path
        fileName = path.split("/").pop()
        loading = true
        mpv.loadFile(path)
    }

    function formatTime(secs) {
        if (isNaN(secs) || secs < 0) return "0:00"
        var h = Math.floor(secs / 3600); var m = Math.floor((secs % 3600) / 60); var s = Math.floor(secs % 60)
        if (h > 0) return h + ":" + (m<10?"0":"") + m + ":" + (s<10?"0":"") + s
        return m + ":" + (s<10?"0":"") + s
    }

    property string pendingCliFile: ""

    Component.onCompleted: {
        if (typeof cliFiles !== "undefined" && cliFiles.length > 0)
            pendingCliFile = cliFiles[0]
    }

    Connections {
        target: mpv
        function onRenderReady() {
            if (window.pendingCliFile !== "") {
                window.openFile(window.pendingCliFile)
                window.pendingCliFile = ""
            }
        }
    }

    Component.onDestruction: {
        if (filePath !== "" && hasFile)
            WatchHistory.savePosition(filePath, mpv.position, mpv.duration)
    }

    Timer {
        running: window.hasFile && mpv.playing; interval: 5000; repeat: true
        onTriggered: { if (window.filePath !== "") WatchHistory.savePosition(window.filePath, mpv.position, mpv.duration) }
    }

    Connections {
        target: mpv
        function onFileLoaded() {
            window.hasFile = true
            window.loading = false
            // Resume — seek after file is loaded (render context is ready by now)
            if (window.filePath !== "") {
                var state = WatchHistory.getState(window.filePath)
                if (state.position !== undefined && state.position > 5)
                    mpv.seek(state.position)
            }
        }
        function onFileEnded() {
            window.loading = false
            if (window.filePath !== "")
                WatchHistory.savePosition(window.filePath, mpv.position, mpv.duration)
            window.hasFile = false
            window.showWelcome = true
        }
    }

    FileDialog {
        id: fileDialog; title: "Open Video"
        nameFilters: [
            "Video files (*.mkv *.mp4 *.avi *.mov *.webm *.flv *.ts *.m2ts *.ogv *.wmv *.mpg *.mpeg *.3gp *.m4v)",
            "Audio files (*.mp3 *.flac *.ogg *.opus *.wav *.m4a *.wma *.aac)",
            "All files (*)"
        ]
        onAccepted: { var p = selectedFile.toString(); if (p.startsWith("file:///")) p = p.substring(7); window.openFile(decodeURIComponent(p)) }
    }

    Rectangle {
        anchors.fill: parent; color: "#000000"
        MpvObject { id: mpv; anchors.fill: parent }
    }

    // Welcome
    Item {
        anchors.fill: parent; visible: !window.hasFile && !window.loading && window.showWelcome
        Rectangle { anchors.fill: parent; color: "#000000" }
        Column {
            anchors.centerIn: parent; spacing: 12
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "play_circle"; font.family: ChiTheme.iconFamily; font.pixelSize: 64; color: ChiTheme.colors.primary }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Drop a file to play"; font.family: "Roboto"; font.pixelSize: 20; font.weight: Font.Medium; color: "#FFFFFF" }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter; spacing: 4
                Text { text: "or press"; font.family: "Roboto"; font.pixelSize: 14; color: Qt.rgba(1,1,1,0.6); anchors.verticalCenter: parent.verticalCenter }
                Kbd { keys: ["Ctrl", "O"] }
                Text { text: "to browse"; font.family: "Roboto"; font.pixelSize: 14; color: Qt.rgba(1,1,1,0.6); anchors.verticalCenter: parent.verticalCenter }
            }
        }
        MouseArea { anchors.fill: parent; onDoubleClicked: window.openFileDialog() }
    }

    // Player layer
    Item {
        anchors.fill: parent; visible: window.hasFile

        MouseArea {
            id: videoArea; anchors.fill: parent; hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: cursorHidden ? Qt.BlankCursor : Qt.ArrowCursor
            property bool cursorHidden: false

            Timer {
                id: cursorTimer; interval: 3000
                onTriggered: { if (!controls.paused && !controls.controlsVisible) videoArea.cursorHidden = true }
            }

            onPositionChanged: { cursorHidden = false; controls.show(); if (!controls.paused) cursorTimer.restart() }
            onClicked: function(mouse) {
                cursorHidden = false
                if (mouse.button === Qt.RightButton) contextMenu.popup(mouse.x, mouse.y)
                else clickTimer.start()
            }
            onDoubleClicked: function(mouse) { if (mouse.button === Qt.LeftButton) { clickTimer.stop(); window.toggleFullscreen() } }
            onWheel: function(wheel) {
                var delta = wheel.angleDelta.y > 0 ? 2 : -2
                mpv.setVolume(mpv.volume + delta)
                osd.showVolume(Math.max(0, Math.min(100, mpv.volume + delta)), mpv.muted)
                controls.show()
            }
        }

        Timer { id: clickTimer; interval: 200; onTriggered: { mpv.togglePlayPause(); osd.show(mpv.playing ? "pause" : "play_arrow", mpv.playing ? "Pause" : "Play", "") } }

        ControlsOverlay {
            id: controls; anchors.fill: parent; player: mpv
            onToggleFullscreen: window.toggleFullscreen()
            onOpenTrackPanel: trackPanel.shown = !trackPanel.shown
        }

        OSD { id: osd; anchors.fill: parent }

        TrackPanel {
            id: trackPanel; anchors.fill: parent; player: mpv
            onClosed: controls.show()
        }
    }

    PlayerContextMenu {
        id: contextMenu; player: mpv; isFullscreen: window.isFullscreen
        onRequestFullscreen: window.toggleFullscreen()
        onRequestOpenFile: window.openFileDialog()
    }

    DropArea {
        anchors.fill: parent
        onDropped: function(drop) {
            if (drop.hasUrls && drop.urls.length > 0) {
                var p = drop.urls[0].toString()
                if (p.startsWith("file:///")) p = p.substring(7)
                window.openFile(decodeURIComponent(p))
            }
        }
    }

    // ── Shortcuts ──────────────────────────────────────
    Shortcut { sequence: "Space"; onActivated: { mpv.togglePlayPause(); osd.show(mpv.playing ? "pause" : "play_arrow", mpv.playing ? "Pause" : "Play", "") } }
    Shortcut { sequence: "K"; onActivated: { mpv.togglePlayPause(); osd.show(mpv.playing ? "pause" : "play_arrow", mpv.playing ? "Pause" : "Play", "") } }
    Shortcut { sequence: "Left"; onActivated: { mpv.seekRelative(-5); osd.show("replay_5", "\u22125s", formatTime(mpv.position)) } }
    Shortcut { sequence: "Right"; onActivated: { mpv.seekRelative(5); osd.show("forward_5", "+5s", formatTime(mpv.position)) } }
    Shortcut { sequence: "J"; onActivated: { mpv.seekRelative(-10); osd.show("replay_10", "\u221210s", formatTime(mpv.position)) } }
    Shortcut { sequence: "L"; onActivated: { mpv.seekRelative(10); osd.show("forward_10", "+10s", formatTime(mpv.position)) } }
    Shortcut { sequence: "Shift+Left"; onActivated: { mpv.seekRelative(-1); osd.show("replay", "\u22121s", formatTime(mpv.position)) } }
    Shortcut { sequence: "Shift+Right"; onActivated: { mpv.seekRelative(1); osd.show("forward", "+1s", formatTime(mpv.position)) } }
    Shortcut { sequence: "."; onActivated: { mpv.frameStepForward(); osd.show("skip_next", "Frame \u25b6", "") } }
    Shortcut { sequence: ","; onActivated: { mpv.frameStepBackward(); osd.show("skip_previous", "\u25c0 Frame", "") } }
    Shortcut { sequence: "]"; onActivated: { mpv.changeSpeed(0.25); osd.show("speed", (mpv.speed + 0.25).toFixed(2) + "\u00d7", "") } }
    Shortcut { sequence: "["; onActivated: { mpv.changeSpeed(-0.25); osd.show("speed", Math.max(0.25, mpv.speed - 0.25).toFixed(2) + "\u00d7", "") } }
    Shortcut { sequence: "Backspace"; onActivated: { mpv.setSpeed(1.0); osd.show("speed", "1.00\u00d7", "") } }
    Shortcut { sequence: "Up"; onActivated: { mpv.setVolume(mpv.volume + 5); osd.showVolume(Math.min(100, mpv.volume + 5), mpv.muted) } }
    Shortcut { sequence: "Down"; onActivated: { mpv.setVolume(mpv.volume - 5); osd.showVolume(Math.max(0, mpv.volume - 5), mpv.muted) } }
    Shortcut { sequence: "M"; onActivated: { mpv.toggleMute(); osd.showVolume(mpv.volume, !mpv.muted) } }
    Shortcut { sequence: "V"; onActivated: { mpv.cycleSubtitleTrack(); osd.show("subtitles", "Subtitle", "") } }
    Shortcut { sequence: "Shift+V"; onActivated: { mpv.toggleSubtitleVisibility(); osd.show(mpv.subtitleVisible ? "subtitles_off" : "subtitles", mpv.subtitleVisible ? "Subs Off" : "Subs On", "") } }
    Shortcut { sequence: "A"; onActivated: { mpv.cycleAudioTrack(); osd.show("audiotrack", "Audio", "") } }
    Shortcut { sequence: "Z"; onActivated: { mpv.adjustSubtitleDelay(100); osd.show("subtitles", "Sub Delay", "+" + Math.round(mpv.subtitleDelay * 1000 + 100) + "ms") } }
    Shortcut { sequence: "Shift+Z"; onActivated: { mpv.adjustSubtitleDelay(-100); osd.show("subtitles", "Sub Delay", Math.round(mpv.subtitleDelay * 1000 - 100) + "ms") } }
    Shortcut { sequence: "C"; onActivated: { mpv.nextChapter(); osd.show("bookmark", "Chapter", mpv.currentChapterTitle || "Next") } }
    Shortcut { sequence: "Shift+C"; onActivated: { mpv.previousChapter(); osd.show("bookmark", "Chapter", mpv.currentChapterTitle || "Previous") } }
    Shortcut { sequence: "F"; onActivated: window.toggleFullscreen() }
    Shortcut { sequence: "Return"; onActivated: window.toggleFullscreen() }
    Shortcut { sequence: "Escape"; onActivated: { if (trackPanel.shown) trackPanel.shown = false; else if (isFullscreen) showNormal() } }
    Shortcut { sequence: "Ctrl+O"; onActivated: window.openFileDialog() }
    Shortcut { sequence: "Q"; onActivated: Qt.quit() }
    Shortcut { sequence: "Ctrl+Q"; onActivated: Qt.quit() }
}
