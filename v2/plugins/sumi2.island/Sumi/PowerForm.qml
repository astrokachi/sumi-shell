import QtQuick
import qs.Commons
import "Motion.js" as Motion
import "."

// The power menu, as a shape: five doors, no confirmation. The capsule grows
// sideways into a row of cells, each one a single press.
Item {
  id: form

  required property var island
  property bool shown: false

  readonly property color ink: "#ffffff"
  readonly property real pad: 18
  readonly property real cellWidth: (width - pad * 2 - 4 * 10) / 5

  component Door: Rectangle {
    id: door

    property string glyph: ""
    property string label: ""
    property string command: ""

    radius: 12
    color: hover.hovered ? Motion.raised : Motion.raisedQuiet
    Behavior on color { ColorAnimation { duration: Motion.fadeIn } }

    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.top: parent.top
      anchors.topMargin: 22
      text: door.glyph
      color: Qt.rgba(1, 1, 1, hover.hovered ? 0.92 : 0.62)
      font.family: Motion.fontIcon
      font.pixelSize: 20
      renderType: Text.NativeRendering
    }

    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      anchors.bottomMargin: 20
      text: door.label
      color: form.ink
      font.family: Motion.fontUi
      font.pixelSize: 12
      font.weight: Font.Medium
      renderType: Text.NativeRendering
    }

    HoverHandler { id: hover }

    MouseArea {
      anchors.fill: parent
      onClicked: {
        form.island.home()
        if (door.command) Util.execDetached(door.command)
      }
    }
  }

  Row {
    anchors.fill: parent
    anchors.margins: form.pad
    spacing: 10

    Door { width: form.cellWidth; height: parent.height; glyph: Motion.glyph.lock; label: "Lock"; command: "omarchy-system-lock" }
    Door { width: form.cellWidth; height: parent.height; glyph: Motion.glyph.moon; label: "Sleep"; command: "systemctl suspend" }
    Door { width: form.cellWidth; height: parent.height; glyph: Motion.glyph.signout; label: "Log out"; command: "uwsm stop" }
    Door { width: form.cellWidth; height: parent.height; glyph: Motion.glyph.refresh; label: "Restart"; command: "systemctl reboot" }
    Door { width: form.cellWidth; height: parent.height; glyph: Motion.glyph.power; label: "Shut down"; command: "systemctl poweroff" }
  }
}
