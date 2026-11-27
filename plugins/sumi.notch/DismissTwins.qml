import QtQuick
import Quickshell
import Quickshell.Wayland

// A menu's surface only spans its own screen, and the compositor hit-tests
// pointer input per output, so its click-outside area never sees a click on
// another monitor; meanwhile its exclusive keyboard grab leaves the rest of
// the desktop unusable until it closes. While `active`, every other output
// gets a transparent twin whose only job is to catch that press and emit
// `dismissed`. Twins take no keyboard focus, so the cursor merely crossing
// onto their output does not steal focus from the menu.
Item {
  id: twins

  property bool active: false
  // The menu's own screen; it gets no twin.
  property var ownScreen: null
  property string namespace: "sumi-dismiss"

  signal dismissed()

  Variants {
    model: twins.active ? Quickshell.screens : []

    delegate: Component {
      PanelWindow {
        required property var modelData

        screen: modelData
        // Compare by output name: the menu's screen must be known before any
        // twin maps, or a twin would cover the menu itself.
        visible: twins.active && !!twins.ownScreen && modelData.name !== twins.ownScreen.name
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore

        WlrLayershell.namespace: twins.namespace
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        anchors { top: true; bottom: true; left: true; right: true }

        MouseArea {
          anchors.fill: parent
          acceptedButtons: Qt.AllButtons
          onPressed: twins.dismissed()
        }
      }
    }
  }
}
