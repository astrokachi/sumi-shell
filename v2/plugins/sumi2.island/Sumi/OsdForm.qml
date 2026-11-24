import QtQuick
import qs.Commons
import qs.Commons as Commons
import "Motion.js" as Motion
import "."

// The on-screen display, as a shape: the capsule widens for a moment to say
// what just changed, then hands itself back to whatever it was showing. It
// rides on top of the other forms rather than replacing them, so turning the
// volume up while the control centre is open doesn't close the control centre.
//
// One line, read left to right: glyph, track, readout. A progress OSD leaves
// the message out — the number on the right is the message — because two
// pieces of text on a 45px capsule crowd each other. A message OSD has no
// number to make room for, so the words take the row instead.
Item {
  id: form

    required property var island
    property bool shown: false

    readonly property color ink: Qt.rgba(1, 1, 1, 0.78)
    readonly property color dim: Qt.rgba(1, 1, 1, 0.39)
    readonly property color accent: Commons.Color.accent

    readonly property string glyph: {
        var icon = String(island.osdIcon || "").toLowerCase()
        if (icon.indexOf("bright") >= 0) return Motion.glyph.sun
        if (icon.indexOf("mic") >= 0) return Motion.glyph.volume
        if (icon.indexOf("volume") >= 0 || icon.indexOf("audio") >= 0) return Motion.glyph.volume
        if (icon.indexOf("wifi") >= 0 || icon.indexOf("network") >= 0) return Motion.glyph.wifi
        if (icon.indexOf("bluetooth") >= 0) return Motion.glyph.bluetooth
        if (icon.indexOf("battery") >= 0) return Motion.glyph.battery
        if (icon.indexOf("night") >= 0) return Motion.glyph.moon
        return Motion.glyph.gear
    }

    readonly property bool hasProgress: island.osdValue >= 0
    readonly property real level: Math.max(0, Math.min(1, island.osdValue / 100))

    // The shell sends the formatted number in `progressText`; the raw value is
    // only a fallback for callers that leave it out.
    readonly property string readout: form.hasProgress
        ? String(form.island.osdText || (Math.round(form.island.osdValue) + "%"))
        : ""
    readonly property string message: form.hasProgress ? "" : String(form.island.osdMessage || "")

    // The column is sized from the sun rather than from the widest glyph: the
    // sun fills its em exactly, so the track lands where the eye expects it,
    // and a wider speaker or wifi arc gets to overhang the gap a little rather
    // than shoving the whole row sideways.
    TextMetrics {
        id: sunInk
        font.family: Motion.fontIcon
        font.pixelSize: Motion.osdGlyphSize
        text: Motion.glyph.sun
    }

    readonly property real iconColumn: Math.ceil(sunInk.tightBoundingRect.width)

    // Measured from the longest percentage rather than the current one, so the
    // bar keeps its length as the number goes from 9% to 100%.
    TextMetrics {
        id: readoutMetrics
        font.family: Motion.fontUi
        font.pixelSize: Motion.osdValueSize
        text: "100%"
    }

    Item {
        id: iconColumnItem

        x: Motion.osdPad
        anchors.verticalCenter: parent.verticalCenter
        width: form.iconColumn
        height: Motion.osdGlyphSize

        Text {
            id: glyph

            anchors.centerIn: parent
            text: form.glyph
            color: form.ink
            font.family: Motion.fontIcon
            font.pixelSize: Motion.osdGlyphSize
            renderType: Text.NativeRendering
        }
    }

    Rectangle {
        id: track

        visible: form.hasProgress
        anchors.left: iconColumnItem.right
        anchors.leftMargin: Motion.osdIconGap
        anchors.right: readout.left
        anchors.rightMargin: Motion.osdReadoutGap
        anchors.verticalCenter: parent.verticalCenter
        height: Motion.osdTrackHeight
        radius: height / 2
        color: Qt.rgba(1, 1, 1, 0.09)

        // Accent to the level, no thumb: a dot on the end of the fill turns a
        // one-line answer into a control the user thinks they can drag.
        Rectangle {
            width: track.width * form.level
            height: parent.height
            radius: parent.height / 2
            color: form.accent

            Behavior on width {
                NumberAnimation { duration: Motion.fadeIn; easing.type: Easing.OutCubic }
            }
        }
    }

    Text {
        id: readout

        visible: form.hasProgress
        anchors.right: parent.right
        anchors.rightMargin: Motion.osdPad
        anchors.verticalCenter: parent.verticalCenter
        width: readoutMetrics.advanceWidth
        horizontalAlignment: Text.AlignRight
        text: form.readout
        color: form.dim
        font.family: Motion.fontUi
        font.pixelSize: Motion.osdValueSize
        renderType: Text.NativeRendering
    }

    Text {
        id: message

        visible: !form.hasProgress
        anchors.left: iconColumnItem.right
        anchors.leftMargin: Motion.osdIconGap
        anchors.right: parent.right
        anchors.rightMargin: Motion.osdPad
        anchors.verticalCenter: parent.verticalCenter
        text: form.message || " "
        color: form.ink
        font.family: Motion.fontUi
        font.pixelSize: Motion.osdMessageSize
        font.weight: Font.Medium
        elide: Text.ElideRight
        renderType: Text.NativeRendering
    }
}
