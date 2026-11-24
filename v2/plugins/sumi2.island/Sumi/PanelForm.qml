import QtQuick
import "Motion.js" as Motion
import "."

// The menu's clock opened into the control-centre card. It is drawn at its
// authored size and centred by MenuForm, so the island's own springs do the
// resizing: the card is revealed by the growing shape, not swapped in after
// it. Every reading comes from SystemState or the notification service — the
// only two sources the island has — so nothing here is a decorative number.
Item {
  id: panel

    property var island: null
    property var system: null
    property date now: new Date()
    property color accent: "#9be9d3"

    signal dismiss()

    readonly property int designWidth: 438
    readonly property int designHeight: 535
    readonly property int pad: 15
    readonly property int gap: 11
    readonly property int headerHeight: 43
    readonly property int rowHeight: 59
    readonly property int lastRowHeight: 198

    readonly property color ink: "#d5d6ea"
    readonly property color inkQuiet: "#70717c"
    readonly property color card: "#0e0e10"
    readonly property color well: "#26272e"
    readonly property color track: "#1c1c1c"

    readonly property bool dnd: !!(island && island.notifications && island.notifications.doNotDisturb)
    readonly property bool wifiOn: !!system && system.wifiOn
    readonly property bool bluetoothOn: !!system && system.bluetoothOn
    readonly property bool nightOn: !!system && system.warmth < 6500
    readonly property string ssid: system && system.wifiConnected ? String(system.ssid || "") : ""

    readonly property string lastNotification: {
        var notes = island && island.notifications
        var rows = notes && typeof notes.recentForPanel === "function" ? notes.recentForPanel(1) : []
        if (!rows || !rows.length || !rows[0].ts) return ""
        return Qt.formatTime(new Date(Number(rows[0].ts) * 1000), "HH:mm")
    }

    // A click in the header or in a gap closes the card. The tiles and the
    // sliders are later siblings, so their own MouseAreas win over this one.
    MouseArea {
        anchors.fill: parent
        onClicked: panel.dismiss()
    }

    Text {
        id: headerTime

        x: 22
        y: 14
        text: Qt.formatTime(panel.now, "HH:mm")
        color: panel.ink
        font.family: Motion.fontUi
        font.pixelSize: 15
        font.weight: Font.DemiBold
        renderType: Text.NativeRendering
    }

    Row {
        anchors.right: parent.right
        anchors.rightMargin: 24
        anchors.top: headerTime.top
        anchors.topMargin: 2
        spacing: 7

        Text {
            visible: !!panel.system && panel.system.hasBattery
            text: panel.system && panel.system.pluggedIn ? "Plugged in" : "On battery"
            color: panel.inkQuiet
            font.family: Motion.fontUi
            font.pixelSize: 12
            renderType: Text.NativeRendering
        }

        Text {
            visible: !!panel.system && panel.system.hasBattery
            text: panel.system ? Math.round(panel.system.batteryLevel * 100) + "%" : ""
            color: panel.ink
            font.family: Motion.fontUi
            font.pixelSize: 12
            font.weight: Font.DemiBold
            renderType: Text.NativeRendering
        }

        Text {
            visible: !!panel.system && panel.system.hasBattery
            text: Motion.glyph.battery
            color: panel.ink
            font.family: Motion.fontIcon
            font.pixelSize: 14
            renderType: Text.NativeRendering
        }
    }

    // Four pills in a two-column grid: state and its detail, never a bare
    // icon. The well carries the state colour so the text stays legible.
    Grid {
        id: tiles

        x: panel.pad
        y: panel.headerHeight
        columns: 2
        rows: 2
        columnSpacing: panel.gap
        rowSpacing: panel.gap

        Repeater {
            model: 4

            Item {
                id: tile

                readonly property int tileWidth: (panel.width - panel.pad * 2 - panel.gap) / 2
                width: tileWidth
                height: panel.rowHeight

                readonly property bool on: index === 0 ? panel.wifiOn
                    : index === 1 ? !panel.dnd
                    : index === 2 ? panel.bluetoothOn
                    : panel.nightOn
                readonly property string glyph: index === 0 ? Motion.glyph.wifi
                    : index === 2 ? Motion.glyph.bluetooth
                    : Motion.glyph.moon
                readonly property string title: index === 0 ? "Wi-Fi"
                    : index === 1 ? "Focus"
                    : index === 2 ? "Bluetooth"
                    : "Night Light"
                readonly property string detail: index === 0
                    ? (panel.wifiOn ? (panel.ssid || "Not connected") : "Off")
                    : index === 1 ? (panel.dnd ? "Do Not Disturb" : "Off")
                    : index === 2 ? (panel.bluetoothOn ? (panel.system && panel.system.bluetoothDevice ? panel.system.bluetoothDevice : "On") : "Off")
                    : (panel.nightOn ? "On" : "Off")

                Rectangle {
                    anchors.fill: parent
                    color: panel.card
                    radius: parent.height / 2
                }

                Rectangle {
                    id: well
                    x: 10
                    y: 10
                    width: 38
                    height: 38
                    radius: 19
                    color: tile.on ? panel.accent : panel.well

                    Text {
                        anchors.centerIn: parent
                        text: index === 1 ? "−" : tile.glyph
                        color: index === 1 ? panel.ink : (tile.on ? panel.card : panel.ink)
                        font.family: index === 1 ? Motion.fontUi : Motion.fontIcon
                        font.pixelSize: index === 1 ? 18 : 16
                        renderType: Text.NativeRendering
                    }
                }

                Text {
                    x: 61
                    y: 13
                    text: parent.title
                    color: panel.ink
                    font.family: Motion.fontUi
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    renderType: Text.NativeRendering
                }

                Text {
                    x: 61
                    y: 31
                    text: parent.detail
                    color: panel.inkQuiet
                    font.family: Motion.fontUi
                    font.pixelSize: 11
                    renderType: Text.NativeRendering
                    elide: Text.ElideRight
                    width: parent.tileWidth - 61 - 12
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (index === 0 && panel.system) panel.system.setWifi(!panel.wifiOn)
                        else if (index === 1 && panel.island && panel.island.notifications)
                            panel.island.notifications.setDoNotDisturb(!panel.dnd)
                        else if (index === 2 && panel.system) panel.system.setBluetooth(!panel.bluetoothOn)
                        else if (index === 3 && panel.system) panel.system.setWarmth(panel.nightOn ? 6500 : 4500)
                    }
                }
            }
        }
    }

    // The two sliders share one rhythm with the tiles above: label, then a
    // filled track, with the control's own glyph riding at the track's start.
    Column {
        id: sliders

        x: panel.pad
        y: panel.headerHeight + 2 * (panel.rowHeight + panel.gap)
        spacing: panel.gap

        Repeater {
            model: 2

            Item {
                readonly property bool display: index === 0
                readonly property real fraction: display
                    ? (panel.system ? panel.system.brightness : 0.5)
                    : (panel.system ? panel.system.volume : 0)
                readonly property bool muted: display ? false : !!(panel.system && panel.system.muted)
                width: panel.width - panel.pad * 2
                height: panel.rowHeight

                Rectangle {
                    anchors.fill: parent
                    color: panel.card
                    radius: parent.height / 2
                }

                Text {
                    x: 16
                    y: 6
                    text: parent.display ? "Display" : "Sound"
                    color: panel.ink
                    font.family: Motion.fontUi
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    renderType: Text.NativeRendering
                }

                Item {
                    anchors.right: parent.right
                    anchors.rightMargin: 9
                    anchors.verticalCenter: parent.top
                    anchors.verticalCenterOffset: 12
                    width: 22
                    height: 22

                    Rectangle {
                        anchors.fill: parent
                        color: "#1c1d21"
                        radius: 11
                    }

                    Text {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -1
                        text: "›"
                        color: panel.inkQuiet
                        font.family: Motion.fontUi
                        font.pixelSize: 14
                        renderType: Text.NativeRendering
                    }
                }

                Rectangle {
                    id: track
                    x: 10
                    y: 30
                    width: parent.width - 20
                    height: 19
                    radius: 9.5
                    color: panel.track
                }

                Rectangle {
                    x: track.x
                    y: track.y
                    width: Math.max(track.height, track.width * parent.fraction)
                    height: track.height
                    radius: track.radius
                    color: parent.muted
                        ? Qt.rgba(panel.accent.r * 0.38, panel.accent.g * 0.36, panel.accent.b * 0.38, 1)
                        : panel.accent
                }

                Text {
                    x: 16
                    y: 32
                    text: parent.display ? Motion.glyph.sun
                        : (parent.muted ? Motion.glyph.volumeMute : Motion.glyph.volume)
                    color: panel.card
                    font.family: Motion.fontIcon
                    font.pixelSize: 12
                    renderType: Text.NativeRendering
                }

                MouseArea {
                    anchors.fill: track
                    onClicked: {
                        var value = mouseX / track.width
                        if (parent.display && panel.system) panel.system.setBrightness(value)
                        else if (panel.system) panel.system.setVolume(value)
                    }
                }
            }
        }
    }

    Rectangle {
        id: notifications
        x: panel.pad
        y: panel.headerHeight + 4 * (panel.rowHeight + panel.gap)
        width: panel.width - panel.pad * 2
        height: panel.lastRowHeight
        color: panel.card
        radius: 22

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 59
            width: 40
            height: 40
            radius: 20
            color: panel.well

            Text {
                anchors.centerIn: parent
                text: Motion.glyph.bell
                color: panel.ink
                font.family: Motion.fontIcon
                font.pixelSize: 16
                renderType: Text.NativeRendering
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 107
            text: "All caught up"
            color: panel.ink
            font.family: Motion.fontUi
            font.pixelSize: 14
            font.weight: Font.DemiBold
            renderType: Text.NativeRendering
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 125
            visible: panel.lastNotification !== ""
            text: "Nothing new since " + panel.lastNotification
            color: panel.inkQuiet
            font.family: Motion.fontUi
            font.pixelSize: 11
            renderType: Text.NativeRendering
        }
    }
}
